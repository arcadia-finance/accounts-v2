/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { ChainlinkOM } from "../../../src/oracle-modules/ChainlinkOM.sol";
import { ChainlinkOMExtension } from "../../utils/extensions/ChainlinkOMExtension.sol";
import { IChainLinkData } from "../../../src/interfaces/IChainLinkData.sol";
import { IRegistry } from "../../../src/oracle-modules/interfaces/IRegistry.sol";
import { OracleModule } from "../../../src/oracle-modules/abstracts/AbstractOM.sol";
import { stdError } from "../../../lib/forge-std/src/StdError.sol";
import { Symbolic_Test } from "../Symbolic.t.sol";

/**
 * @notice Symbolic tests for the contract "ChainlinkOM".
 */
contract ChainlinkOM_Symbolic_Test is Symbolic_Test {
    /* //////////////////////////////////////////////////////////////
                                CONSTANTS
    ////////////////////////////////////////////////////////////// */

    uint256 internal constant ASSET_PAIR_SLOT = 1;
    uint256 internal constant IN_ORACLE_MODULE_SLOT = 2;
    address internal constant ORACLE = address(0x0C1E);
    uint256 internal constant ORACLE_INFORMATION_SLOT = 4;
    uint256 internal constant ORACLE_TO_ORACLE_ID_SLOT = 3;
    address internal constant REGISTRY = address(0x4E6);

    /* //////////////////////////////////////////////////////////////
                                 STRUCTS
    ////////////////////////////////////////////////////////////// */

    struct RoundData {
        uint80 roundId;
        uint80 answeredInRound;
        int256 answer;
        uint256 startedAt;
        uint256 updatedAt;
        uint256 timestamp;
        bool reverts;
    }

    /* //////////////////////////////////////////////////////////////
                             TEST CONTRACTS
    ////////////////////////////////////////////////////////////// */

    ChainlinkOMExtension internal chainlinkOM;

    /* //////////////////////////////////////////////////////////////
                                  SETUP
    ////////////////////////////////////////////////////////////// */

    function setUp() public virtual {
        chainlinkOM = new ChainlinkOMExtension(address(this), REGISTRY);
    }

    /* //////////////////////////////////////////////////////////////
                              HELPER FUNCTIONS
    ////////////////////////////////////////////////////////////// */

    function setOracle(uint256 oracleId, uint32 cutOffTime, uint64 unitCorrection, RoundData memory data) internal {
        // Stages an oracle with any information and any latest round.
        vm.store(
            address(chainlinkOM),
            keccak256(abi.encode(oracleId, ORACLE_INFORMATION_SLOT)),
            bytes32(uint256(uint160(ORACLE)) << 96 | uint256(unitCorrection) << 32 | cutOffTime)
        );
        vm.warp(data.timestamp);
        bytes memory call_ = abi.encodeCall(IChainLinkData.latestRoundData, ());
        if (data.reverts) {
            vm.mockCallRevert(ORACLE, call_, abi.encode(data.answer));
        } else {
            vm.mockCall(
                ORACLE,
                call_,
                abi.encode(data.roundId, data.answer, data.startedAt, data.updatedAt, data.answeredInRound)
            );
        }
    }

    /* //////////////////////////////////////////////////////////////
                                  TESTS
    ////////////////////////////////////////////////////////////// */

    function prove_constructor_SetsTheOwnerAndTheRegistry(address owner, address registry) public {
        // Given: Any owner and registry.
        // When: Deploying the oracle module.
        ChainlinkOMExtension deployed = new ChainlinkOMExtension(owner, registry);

        // Then: It has them.
        assertEq(deployed.owner(), owner);
        assertEq(deployed.REGISTRY(), registry);
    }

    function prove_assetPair_oracleToOracleId_oracleInformation_ReadTheirWords(
        address oracle,
        uint256 oracleId,
        uint256[3] memory words
    ) public {
        // Given: Any words in the maps.
        vm.store(address(chainlinkOM), keccak256(abi.encode(oracleId, ASSET_PAIR_SLOT)), bytes32(words[0]));
        vm.store(address(chainlinkOM), keccak256(abi.encode(oracle, ORACLE_TO_ORACLE_ID_SLOT)), bytes32(words[1]));
        vm.store(address(chainlinkOM), keccak256(abi.encode(oracleId, ORACLE_INFORMATION_SLOT)), bytes32(words[2]));

        // When: Reading them.
        (bytes16 baseAsset, bytes16 quoteAsset) = chainlinkOM.assetPair(oracleId);
        (uint32 cutOffTime, uint64 unitCorrection, address storedOracle) = chainlinkOM.oracleInformation(oracleId);

        // Then: Every field is its own part of its own word.
        assertEq(baseAsset, bytes16(uint128(words[0])));
        assertEq(quoteAsset, bytes16(uint128(words[0] >> 128)));
        assertEq(chainlinkOM.oracleToOracleId(oracle), words[1]);
        assertEq(cutOffTime, uint32(words[2]));
        assertEq(unitCorrection, uint64(words[2] >> 32));
        assertEq(storedOracle, address(uint160(words[2] >> 96)));
    }

    function prove_addOracle_RevertsForAStrangerAnAddedOracleOrMoreThan18Decimals(
        address caller,
        address owner,
        bytes16 baseAsset,
        bytes16 quoteAsset,
        uint32 cutOffTime,
        uint8 decimals,
        bool added
    ) public {
        // Given: Another caller than the owner, or an oracle that is added or has many decimals.
        vm.assume(caller != owner || added || decimals > 18);
        vm.store(address(chainlinkOM), 0, toWord(owner));
        vm.store(address(chainlinkOM), keccak256(abi.encode(ORACLE, IN_ORACLE_MODULE_SLOT)), toWord(added));
        vm.mockCall(ORACLE, abi.encodeCall(IChainLinkData.decimals, ()), abi.encode(decimals));

        // When: The caller adds the oracle.
        vm.prank(caller);
        (bool success, bytes memory result) = address(chainlinkOM)
            .call(abi.encodeCall(ChainlinkOM.addOracle, (ORACLE, baseAsset, quoteAsset, cutOffTime)));

        // Then: It reverts at its first failing check.
        assertFalse(success);
        if (caller != owner) assertEq(result, toError("UNAUTHORIZED"));
        else if (added) assertEq(result, abi.encodeWithSelector(OracleModule.OracleAlreadyAdded.selector));
        else assertEq(result, abi.encodeWithSelector(ChainlinkOM.Max18Decimals.selector));
    }

    function prove_addOracle_StoresANewOracleWithTheUnitCorrectionTo18Decimals(
        bytes16 baseAsset,
        bytes16 quoteAsset,
        uint32 cutOffTime,
        uint8 decimals_,
        uint256 oracleId,
        bytes32 otherSlot,
        bytes32 otherWord
    ) public {
        // Given: A new oracle of at most 18 decimals, and any id of the registry.
        vm.assume(decimals_ <= 18);
        uint256 decimals;
        while (decimals < decimals_) ++decimals;
        vm.assume(otherSlot != keccak256(abi.encode(oracleId, ASSET_PAIR_SLOT)));
        vm.assume(otherSlot != keccak256(abi.encode(ORACLE, IN_ORACLE_MODULE_SLOT)));
        vm.assume(otherSlot != keccak256(abi.encode(ORACLE, ORACLE_TO_ORACLE_ID_SLOT)));
        vm.assume(otherSlot != keccak256(abi.encode(oracleId, ORACLE_INFORMATION_SLOT)));
        vm.assume(otherSlot != 0);
        vm.store(address(chainlinkOM), otherSlot, otherWord);
        vm.mockCall(ORACLE, abi.encodeCall(IChainLinkData.decimals, ()), abi.encode(decimals));
        vm.mockCall(REGISTRY, abi.encodeCall(IRegistry.addOracle, ()), abi.encode(oracleId));

        // When: The owner adds the oracle.
        (bool success, bytes memory result) = address(chainlinkOM)
            .call(abi.encodeCall(ChainlinkOM.addOracle, (ORACLE, baseAsset, quoteAsset, cutOffTime)));

        // Then: It is stored under the id of the registry.
        assertTrue(success);
        assertEq(keccak256(result), keccak256(abi.encode(oracleId)));
        assertTrue(chainlinkOM.getInOracleModule(ORACLE));
        assertEq(chainlinkOM.oracleToOracleId(ORACLE), oracleId);
        (bytes16 storedBaseAsset, bytes16 storedQuoteAsset) = chainlinkOM.assetPair(oracleId);
        assertEq(storedBaseAsset, baseAsset);
        assertEq(storedQuoteAsset, quoteAsset);

        // And: Its unit correction raises the decimals to 18.
        (uint32 storedCutOffTime, uint64 unitCorrection, address storedOracle) = chainlinkOM.oracleInformation(oracleId);
        assertEq(storedCutOffTime, cutOffTime);
        assertEq(storedOracle, ORACLE);
        assertEq(uint256(unitCorrection) * 10 ** decimals, 1e18);

        // And: No other slot changes.
        assertEq(vm.load(address(chainlinkOM), otherSlot), otherWord);
    }

    function prove_isActive_IsTrueForAPositiveRoundWithAFreshAnswer(
        uint256 oracleId,
        uint32 cutOffTime,
        uint64 unitCorrection,
        RoundData memory data
    ) public {
        // Given: Any oracle, latest round and time.
        setOracle(oracleId, cutOffTime, unitCorrection, data);

        // When: Checking if the oracle is active.
        (bool success, bytes memory result) =
            address(chainlinkOM).staticcall(abi.encodeCall(ChainlinkOM.isActive, (oracleId)));

        // Then: It panics for a valid answer at a time before the cutoff time.
        bool valid = !data.reverts && data.roundId > 0 && data.answer >= 0;
        assertEq(success, !valid || data.timestamp >= cutOffTime);
        if (!success) {
            assertEq(result, stdError.arithmeticError);
            return;
        }

        // And: Else it is active for a valid answer that is younger than the cutoff time.
        assertEq(
            abi.decode(result, (bool)),
            valid && data.updatedAt > data.timestamp - cutOffTime && data.updatedAt <= data.timestamp
        );
    }

    function prove_getRate_IsTheAnswerTimesTheUnitCorrectionOfAnActiveOracle(
        uint256 oracleId,
        uint32 cutOffTime,
        uint64 unitCorrection,
        RoundData memory data
    ) public {
        // Given: Any oracle, latest round and time.
        setOracle(oracleId, cutOffTime, unitCorrection, data);
        bool valid = !data.reverts && data.roundId > 0 && data.answer >= 0;
        vm.assume(!valid || data.timestamp >= cutOffTime);

        // When: Getting its rate.
        (bool success, bytes memory result) =
            address(chainlinkOM).staticcall(abi.encodeCall(ChainlinkOM.getRate, (oracleId)));

        // Then: It reverts for an oracle that is not active.
        assertEq(success, valid && data.updatedAt > data.timestamp - cutOffTime && data.updatedAt <= data.timestamp);
        if (!success) {
            assertEq(result, abi.encodeWithSelector(OracleModule.InactiveOracle.selector));
            return;
        }

        // And: Else it is the product, modulo a word.
        (, uint256 storedUnitCorrection,) = chainlinkOM.oracleInformation(oracleId);
        assertEq(storedUnitCorrection, unitCorrection);
        unchecked {
            // forge-lint: disable-next-line(unsafe-typecast)
            assertEq(abi.decode(result, (uint256)), uint256(data.answer) * storedUnitCorrection);
        }
    }

    function prove_getRate_PanicsAtATimeBeforeTheCutOffTime(
        uint256 oracleId,
        uint32 cutOffTime,
        uint64 unitCorrection,
        RoundData memory data
    ) public {
        // Given: A valid answer at a time before the cutoff time.
        vm.assume(!data.reverts && data.roundId > 0 && data.answer >= 0 && data.timestamp < cutOffTime);
        setOracle(oracleId, cutOffTime, unitCorrection, data);

        // When: Getting its rate.
        (bool success, bytes memory result) =
            address(chainlinkOM).staticcall(abi.encodeCall(ChainlinkOM.getRate, (oracleId)));

        // Then: It panics.
        assertFalse(success);
        assertEq(result, stdError.arithmeticError);
    }

    function prove_isActive_getRate_RevertForAnUnknownOracle(uint256 oracleId) public {
        // Given: An id without an oracle.
        vm.store(address(chainlinkOM), keccak256(abi.encode(oracleId, ORACLE_INFORMATION_SLOT)), 0);

        // When: Checking if it is active and getting its rate.
        (bool checked, bytes memory result) =
            address(chainlinkOM).staticcall(abi.encodeCall(ChainlinkOM.isActive, (oracleId)));
        (bool success, bytes memory reason) =
            address(chainlinkOM).staticcall(abi.encodeCall(ChainlinkOM.getRate, (oracleId)));

        // Then: Both revert.
        assertFalse(checked);
        assertFalse(success);
        assertEq(result, "");
        assertEq(reason, "");
    }

    function prove_isActive_getRate_RevertForAnAnswerOfFewerThanFiveWords(
        uint256 oracleId,
        uint32 cutOffTime,
        uint64 unitCorrection,
        RoundData memory data,
        uint256[4] memory words
    ) public {
        // Given: An oracle that returns four words.
        setOracle(oracleId, cutOffTime, unitCorrection, data);
        vm.mockCall(ORACLE, abi.encodeCall(IChainLinkData.latestRoundData, ()), abi.encode(words));

        // When: Checking if it is active and getting its rate.
        (bool checked, bytes memory result) =
            address(chainlinkOM).staticcall(abi.encodeCall(ChainlinkOM.isActive, (oracleId)));
        (bool success, bytes memory reason) =
            address(chainlinkOM).staticcall(abi.encodeCall(ChainlinkOM.getRate, (oracleId)));

        // Then: Both revert.
        assertFalse(checked);
        assertFalse(success);
        assertEq(result, "");
        assertEq(reason, "");
    }
}
