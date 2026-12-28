/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { AnswersMock } from "./AnswersMock.sol";
import { AssetModuleCallsMock } from "./AssetModuleCallsMock.sol";
import { AssetValueAndRiskFactors } from "../../../src/libraries/AssetValuationLib.sol";
import { CallsMock } from "./CallsMock.sol";
import { GuardianErrors, RegistryErrors } from "../../../src/libraries/Errors.sol";
import { IAssetModule } from "../../../src/interfaces/IAssetModule.sol";
import { ICreditor } from "../../../src/interfaces/ICreditor.sol";
import { IDerivedAM } from "../../../src/interfaces/IDerivedAM.sol";
import { IFactory } from "../../../src/interfaces/IFactory.sol";
import { IPrimaryAM } from "../../../src/interfaces/IPrimaryAM.sol";
import { OracleAnswerMock } from "./OracleAnswerMock.sol";
import { RegistryL1 } from "../../../src/registries/RegistryL1.sol";
import { stdError } from "../../../lib/forge-std/src/StdError.sol";
import { Symbolic_Test } from "../Symbolic.t.sol";

/**
 * @notice Common logic and symbolic tests of the functions "RegistryL1" and "RegistryL2" share.
 */
// forge-lint: disable-next-item(unsafe-typecast)
abstract contract Registry_Symbolic_Test is Symbolic_Test {
    /* //////////////////////////////////////////////////////////////
                                CONSTANTS
    ////////////////////////////////////////////////////////////// */

    address internal constant CREDITOR = address(0xC4ED);
    address internal constant FACTORY = address(0xFAC);
    uint256 internal constant GUARDIAN_SLOT = 1;
    address internal constant NUMERAIRE = address(0xE4C);
    uint256 internal constant ORACLE_COUNTER_SLOT = 2;

    /* //////////////////////////////////////////////////////////////
                                 STRUCTS
    ////////////////////////////////////////////////////////////// */

    struct AssetList {
        uint256 length;
        address[3] assets;
        uint256[3] assetIds;
        uint256[3] amounts;
        uint96[3] assetTypes;
        bool[3] known;
    }

    struct OracleList {
        uint256 length;
        uint80[3] oracleIds;
        uint256[3] directions;
        bool[3] known;
        OracleAnswerMock.Answer[3] answers;
        uint256 rest;
    }

    struct SequencerAnswer {
        int256 answer;
        uint256 startedAt;
        uint80 roundId;
        uint256 updatedAt;
        uint256 timestamp;
        bool reverts;
    }

    /* //////////////////////////////////////////////////////////////
                             TEST CONTRACTS
    ////////////////////////////////////////////////////////////// */

    AnswersMock[4] internal answeringModules;
    address[3] internal assetModules;
    CallsMock internal calls;
    OracleAnswerMock[3] internal oracleModules;
    address internal registry;

    /* //////////////////////////////////////////////////////////////
                                  SETUP
    ////////////////////////////////////////////////////////////// */

    function setUp() public virtual {
        calls = new CallsMock();
        for (uint256 i; i < 3; ++i) {
            assetModules[i] = address(new AssetModuleCallsMock(address(calls)));
            oracleModules[i] = new OracleAnswerMock();
        }
        for (uint256 i; i < 4; ++i) {
            answeringModules[i] = new AnswersMock();
        }
    }

    /* //////////////////////////////////////////////////////////////
                              HELPER FUNCTIONS
    ////////////////////////////////////////////////////////////// */

    function mappingsSlot() internal pure virtual returns (uint256);

    function maxRecursiveCallsOffset() internal pure virtual returns (uint256);

    function setSequencerUp(SequencerAnswer memory answer, address creditor) internal virtual;

    function inRegistrySlot(address asset) internal pure returns (bytes32 slot) {
        slot = keccak256(abi.encode(asset, mappingsSlot()));
    }

    function isAssetModuleSlot(address assetModule) internal pure returns (bytes32 slot) {
        slot = keccak256(abi.encode(assetModule, mappingsSlot() + 1));
    }

    function isOracleModuleSlot(address oracleModule) internal pure returns (bytes32 slot) {
        slot = keccak256(abi.encode(oracleModule, mappingsSlot() + 2));
    }

    function oracleModuleSlot(uint256 oracleId) internal pure returns (bytes32 slot) {
        slot = keccak256(abi.encode(oracleId, mappingsSlot() + 3));
    }

    function assetInformationSlot(address asset) internal pure returns (bytes32 slot) {
        slot = keccak256(abi.encode(asset, mappingsSlot() + 4));
    }

    function riskParamsSlot(address creditor) internal pure returns (bytes32 slot) {
        slot = keccak256(abi.encode(creditor, mappingsSlot() + 5));
    }

    function setAssets(AssetList memory list, bool answering)
        internal
        returns (address[] memory assets, uint256[] memory assetIds, uint256[] memory amounts, address[] memory modules)
    {
        // Stages up to three assets, each with any type and with an asset module or none.
        vm.assume(list.length <= 3);
        uint256 length;
        while (length < list.length) ++length;
        assets = new address[](length);
        assetIds = new uint256[](length);
        amounts = new uint256[](length);
        modules = new address[](length);
        for (uint256 i; i < length; ++i) {
            (assets[i], assetIds[i], amounts[i]) = (list.assets[i], list.assetIds[i], list.amounts[i]);
            uint256 assetModule =
                list.known[i] ? uint256(uint160(answering ? address(answeringModules[i]) : assetModules[i])) : 0;
            vm.store(registry, assetInformationSlot(assets[i]), bytes32(assetModule << 96 | list.assetTypes[i]));
        }
        for (uint256 i; i < length; ++i) {
            uint256 information = uint256(vm.load(registry, assetInformationSlot(assets[i])));
            (modules[i], list.assetTypes[i]) = (address(uint160(information >> 96)), uint96(information));
        }
    }

    function setOracles(OracleList memory list) internal returns (uint256 length, bytes32 oracleSequence) {
        // Stages a sequence of up to three oracles, each with any answer of its module or none.
        vm.assume(list.length <= 3);
        while (length < list.length) ++length;
        uint256 sequence = length | list.rest << (2 + 81 * length);
        for (uint256 i; i < length; ++i) {
            vm.assume(list.directions[i] <= 1);
            sequence |= (uint256(list.oracleIds[i]) << 1 | list.directions[i]) << (2 + 81 * i);
            for (uint256 j; j < i; ++j) {
                if (list.oracleIds[j] == list.oracleIds[i]) {
                    (list.known[j], list.answers[j]) = (list.known[i], list.answers[i]);
                }
            }
            bytes32 slot = oracleModuleSlot(list.oracleIds[i]);
            if (list.known[i]) vm.store(registry, slot, toWord(address(oracleModules[i])));
            else vm.store(registry, slot, 0);
            oracleModules[i].setAnswer(list.oracleIds[i], list.answers[i]);
        }
        oracleSequence = bytes32(sequence);
    }

    function hasRepeatedOracle(OracleList memory list) internal pure returns (bool repeated) {
        repeated = list.oracleIds[0] == list.oracleIds[1] || list.oracleIds[0] == list.oracleIds[2]
            || list.oracleIds[1] == list.oracleIds[2];
    }

    function setValueAnswers(
        address creditor,
        address[] memory assets,
        uint256[] memory assetIds,
        uint256[] memory amounts,
        address[] memory modules,
        AnswersMock.Answer[3] memory answers
    ) internal {
        // Stages the value of each asset, the same for the same asset, id and amount.
        for (uint256 i; i < assets.length; ++i) {
            if (modules[i] == address(0)) continue;
            bytes memory call_ = abi.encodeCall(IAssetModule.getValue, (creditor, assets[i], assetIds[i], amounts[i]));
            AnswersMock(modules[i]).setAnswer(call_, answers[i]);
        }
        for (uint256 i; i < assets.length; ++i) {
            if (modules[i] == address(0)) continue;
            bytes memory call_ = abi.encodeCall(IAssetModule.getValue, (creditor, assets[i], assetIds[i], amounts[i]));
            answers[i] = AnswersMock(modules[i]).getAnswer(call_);
        }
    }

    function setValues(
        uint256 length_,
        AssetValueAndRiskFactors[3] memory answers,
        bool inUsd,
        bool known,
        AnswersMock.Answer memory answer
    ) internal returns (address numeraire, address[] memory assets, AssetValueAndRiskFactors[] memory values) {
        // Stages up to three assets with any values, and a numeraire with a module or none.
        vm.assume(length_ <= 3);
        uint256 length;
        while (length < length_) ++length;
        assets = new address[](length);
        values = new AssetValueAndRiskFactors[](length);
        for (uint256 i; i < length; ++i) {
            (assets[i], values[i]) = (address(uint160(0xA55E70 + i)), answers[i]);
            answeringModules[i].setAnswer(
                abi.encodeCall(IAssetModule.getValue, (CREDITOR, assets[i], 0, 0)),
                AnswersMock.Answer({
                    word0: answers[i].assetValue,
                    word1: answers[i].collateralFactor,
                    word2: answers[i].liquidationFactor,
                    reverts: false
                })
            );
            vm.store(
                registry, assetInformationSlot(assets[i]), bytes32(uint256(uint160(address(answeringModules[i]))) << 96)
            );
        }
        if (!inUsd) numeraire = NUMERAIRE;
        answeringModules[3].setAnswer(abi.encodeCall(IAssetModule.getValue, (address(0), NUMERAIRE, 0, 1e18)), answer);
        if (known) {
            vm.store(
                registry, assetInformationSlot(NUMERAIRE), bytes32(uint256(uint160(address(answeringModules[3]))) << 96)
            );
        }
        SequencerAnswer memory sequencerAnswer;
        sequencerAnswer.timestamp = block.timestamp;
        setSequencerUp(sequencerAnswer, CREDITOR);
    }

    function assertOracleSequence(OracleList memory list) internal {
        // Given: Any sequence of up to three known oracles, any status and any assets of each.
        vm.assume(list.known[0] && list.known[1] && list.known[2]);
        (uint256 length, bytes32 oracleSequence) = setOracles(list);

        // When: Checking the sequence.
        (bool success, bytes memory result) =
            registry.staticcall(abi.encodeCall(RegistryL1.checkOracleSequence, (oracleSequence)));

        // Then: It reverts for an empty sequence.
        if (length == 0) {
            assertFalse(success);
            assertEq(result, abi.encodeWithSelector(RegistryErrors.Min1Oracle.selector));
            return;
        }

        // And: It stops at the first oracle that reverts, is inactive or breaks the chain.
        bytes16 lastAsset;
        for (uint256 i; i < length; ++i) {
            if (list.answers[i].reverts) {
                assertFalse(success);
                assertEq(keccak256(result), keccak256(abi.encode(list.answers[i].rate)));
                return;
            }
            bytes16 firstAsset = list.directions[i] == 1 ? list.answers[i].baseAsset : list.answers[i].quoteAsset;
            if (!list.answers[i].active || (i != 0 && firstAsset != lastAsset)) {
                assertTrue(success);
                assertFalse(abi.decode(result, (bool)));
                return;
            }
            lastAsset = list.directions[i] == 1 ? list.answers[i].quoteAsset : list.answers[i].baseAsset;
        }

        // And: Else it is true when the last asset is USD.
        assertTrue(success);
        assertEq(abi.decode(result, (bool)), lastAsset == bytes16("USD"));
    }

    function assertValueInNumeraire(
        bool success,
        bytes memory result,
        uint256 value,
        bool inUsd,
        bool known,
        AnswersMock.Answer memory answer
    ) internal pure {
        if (!inUsd) {
            if (!known || answer.reverts) {
                assertFalse(success);
                if (!known) assertEq(result, "");
                else assertEq(keccak256(result), keccak256(abi.encode(answer.word0, answer.word1, answer.word2)));
                return;
            }
            (uint256 high, uint256 low) = fullMul(value, 1e18);
            if (high != 0 || answer.word0 == 0) {
                assertFalse(success);
                assertEq(result, "");
                return;
            }
            value = low / answer.word0;
        }
        assertTrue(success);
        assertEq(abi.decode(result, (uint256)), value);
    }

    function assertRateInUsd(OracleList memory list) internal {
        // Given: Any sequence of up to three known oracles that answer with any rate.
        vm.assume(list.known[0] && list.known[1] && list.known[2]);
        vm.assume(!list.answers[0].reverts && !list.answers[1].reverts && !list.answers[2].reverts);
        (uint256 length, bytes32 oracleSequence) = setOracles(list);

        // When: Getting the rate of the sequence.
        (bool success, bytes memory result) =
            registry.staticcall(abi.encodeCall(RegistryL1.getRateInUsd, (oracleSequence)));

        // Then: It reverts at the first oracle whose rate gives no result.
        uint256 rate = 1e18;
        for (uint256 i; i < length; ++i) {
            (uint256 high, uint256 low) = fullMul(rate, list.directions[i] == 1 ? list.answers[i].rate : 1e18);
            uint256 denominator = list.directions[i] == 1 ? 1e18 : list.answers[i].rate;
            if (high != 0 || denominator == 0) {
                assertFalse(success);
                assertEq(result, "");
                return;
            }
            rate = low / denominator;
        }

        // And: Else it is one, times the rate of each oracle or divided by it, rounded down.
        assertTrue(success);
        assertEq(abi.decode(result, (uint256)), rate);
    }

    /* //////////////////////////////////////////////////////////////
                                  TESTS
    ////////////////////////////////////////////////////////////// */

    function prove_addAssetModule_AddsANewModuleOnceForTheOwner(
        address caller,
        address owner,
        address module,
        bool added,
        bytes32 otherSlot,
        bytes32 otherWord
    ) public {
        // Given: Any owner, and any flag of the module.
        bytes32 slot = isAssetModuleSlot(module);
        vm.assume(otherSlot != slot);
        vm.store(registry, otherSlot, otherWord);
        vm.store(registry, slot, toWord(added));
        vm.store(registry, 0, toWord(owner));
        otherWord = vm.load(registry, otherSlot);

        // When: The caller adds an asset module.
        vm.prank(caller);
        (bool success, bytes memory result) = registry.call(abi.encodeCall(RegistryL1.addAssetModule, (module)));

        // Then: It reverts at its first failing check.
        assertEq(success, caller == owner && !added);
        if (caller != owner) assertEq(result, toError("UNAUTHORIZED"));
        else if (!success) assertEq(result, abi.encodeWithSelector(RegistryErrors.AssetModNotUnique.selector));

        // And: Else only its flag is set.
        assertEq(uint256(vm.load(registry, slot)), success || added ? 1 : 0);
        assertEq(vm.load(registry, otherSlot), otherWord);
    }

    function prove_addOracleModule_AddsANewModuleOnceForTheOwner(
        address caller,
        address owner,
        address module,
        bool added,
        bytes32 otherSlot,
        bytes32 otherWord
    ) public {
        // Given: Any owner, and any flag of the module.
        bytes32 slot = isOracleModuleSlot(module);
        vm.assume(otherSlot != slot);
        vm.store(registry, otherSlot, otherWord);
        vm.store(registry, slot, toWord(added));
        vm.store(registry, 0, toWord(owner));
        otherWord = vm.load(registry, otherSlot);

        // When: The caller adds an oracle module.
        vm.prank(caller);
        (bool success, bytes memory result) = registry.call(abi.encodeCall(RegistryL1.addOracleModule, (module)));

        // Then: It reverts at its first failing check.
        assertEq(success, caller == owner && !added);
        if (caller != owner) assertEq(result, toError("UNAUTHORIZED"));
        else if (!success) assertEq(result, abi.encodeWithSelector(RegistryErrors.OracleModNotUnique.selector));

        // And: Else only its flag is set.
        assertEq(uint256(vm.load(registry, slot)), success || added ? 1 : 0);
        assertEq(vm.load(registry, otherSlot), otherWord);
    }

    function prove_addAsset_AddsANewAssetOnceForItsAssetModule(
        address caller,
        uint256 isAssetModuleWord,
        address asset,
        uint96 assetType,
        bool added,
        bytes32 information,
        bytes32 otherSlot,
        bytes32 otherWord
    ) public {
        // Given: Any flags of the caller and the asset.
        vm.assume(otherSlot != inRegistrySlot(asset) && otherSlot != assetInformationSlot(asset));
        vm.store(registry, otherSlot, otherWord);
        vm.store(registry, isAssetModuleSlot(caller), bytes32(isAssetModuleWord));
        vm.store(registry, inRegistrySlot(asset), toWord(added));
        vm.store(registry, assetInformationSlot(asset), information);
        otherWord = vm.load(registry, otherSlot);

        // When: The caller adds the asset.
        vm.prank(caller);
        (bool success, bytes memory result) = registry.call(abi.encodeCall(RegistryL1.addAsset, (assetType, asset)));

        // Then: It reverts at its first failing check.
        if (isAssetModuleWord % 256 == 0) {
            assertFalse(success);
            assertEq(result, abi.encodeWithSelector(RegistryErrors.OnlyAssetModule.selector));
        } else if (assetType == 0) {
            assertFalse(success);
            assertEq(result, abi.encodeWithSelector(RegistryErrors.InvalidAssetType.selector));
        } else if (added) {
            assertFalse(success);
            assertEq(result, abi.encodeWithSelector(RegistryErrors.AssetAlreadyInRegistry.selector));
        } else {
            assertTrue(success);
        }

        // And: Else only its flag, its type and its module are set.
        assertEq(uint256(vm.load(registry, inRegistrySlot(asset))), success || added ? 1 : 0);
        assertEq(
            vm.load(registry, assetInformationSlot(asset)),
            success ? bytes32(uint256(uint160(caller)) << 96 | assetType) : information
        );
        assertEq(vm.load(registry, otherSlot), otherWord);
    }

    function prove_addOracle_GivesTheNextIdToItsOracleModule(
        address caller,
        uint256 isOracleModuleWord,
        uint256 oracleCounter,
        address oracleModule,
        bytes32 otherSlot,
        bytes32 otherWord
    ) public {
        // Given: Any flag of the caller and any number of oracles.
        bytes32 slot = oracleModuleSlot(oracleCounter);
        vm.assume(otherSlot != slot && otherSlot != bytes32(ORACLE_COUNTER_SLOT));
        vm.store(registry, otherSlot, otherWord);
        vm.store(registry, isOracleModuleSlot(caller), bytes32(isOracleModuleWord));
        vm.store(registry, bytes32(ORACLE_COUNTER_SLOT), bytes32(oracleCounter));
        vm.store(registry, slot, toWord(oracleModule));
        otherWord = vm.load(registry, otherSlot);

        // When: The caller adds an oracle.
        vm.prank(caller);
        (bool success, bytes memory result) = registry.call(abi.encodeCall(RegistryL1.addOracle, ()));

        // Then: Only an oracle module can.
        assertEq(success, isOracleModuleWord % 256 != 0);
        if (success) assertEq(abi.decode(result, (uint256)), oracleCounter);
        else assertEq(result, abi.encodeWithSelector(RegistryErrors.OnlyOracleModule.selector));

        // And: The id belongs to the caller, and the next id is one higher.
        unchecked {
            assertEq(
                uint256(vm.load(registry, bytes32(ORACLE_COUNTER_SLOT))), success ? oracleCounter + 1 : oracleCounter
            );
        }
        assertEq(vm.load(registry, slot), toWord(success ? caller : oracleModule));
        assertEq(vm.load(registry, otherSlot), otherWord);
    }

    function prove_inRegistry_isAssetModule_isOracleModule_oracleToOracleModule_assetToAssetInformation_ReadTheirWords(
        address key,
        uint256 oracleId,
        uint256[5] memory words
    ) public {
        // Given: Any words in the maps.
        vm.store(registry, inRegistrySlot(key), bytes32(words[0]));
        vm.store(registry, isAssetModuleSlot(key), bytes32(words[1]));
        vm.store(registry, isOracleModuleSlot(key), bytes32(words[2]));
        vm.store(registry, oracleModuleSlot(oracleId), bytes32(words[3]));
        vm.store(registry, assetInformationSlot(key), bytes32(words[4]));

        // When: Reading them.
        (uint96 assetType, address assetModule) = RegistryL1(registry).assetToAssetInformation(key);

        // Then: Every field is its own part of its own word.
        assertEq(RegistryL1(registry).inRegistry(key), words[0] % 256 != 0);
        assertEq(RegistryL1(registry).isAssetModule(key), words[1] % 256 != 0);
        assertEq(RegistryL1(registry).isOracleModule(key), words[2] % 256 != 0);
        assertEq(RegistryL1(registry).oracleToOracleModule(oracleId), address(uint160(words[3])));
        assertEq(assetType, uint96(words[4]));
        assertEq(assetModule, address(uint160(words[4] >> 96)));
        assertEq(RegistryL1(registry).FACTORY(), FACTORY);
    }

    function prove_isAllowed_IsTheAnswerOfTheAssetModuleAndFalseForAnUnknownAsset(
        address asset,
        uint256 assetId,
        uint96 assetType,
        bool known,
        bool allowed,
        bool reverts,
        bytes32 reason
    ) public {
        // Given: An asset with any type, with an asset module or none.
        uint256 information = (known ? uint256(uint160(assetModules[0])) : 0) << 96 | assetType;
        vm.store(registry, assetInformationSlot(asset), bytes32(information));

        // And: An asset module that answers or reverts.
        if (address(uint160(information >> 96)) != address(0)) {
            bytes memory call_ = abi.encodeCall(IAssetModule.isAllowed, (asset, assetId));
            if (reverts) vm.mockCallRevert(assetModules[0], call_, abi.encode(reason));
            else vm.mockCall(assetModules[0], call_, abi.encode(allowed));
        }

        // When: Checking if it is allowed.
        (bool success, bytes memory result) =
            registry.staticcall(abi.encodeCall(RegistryL1.isAllowed, (asset, assetId)));

        // Then: It is what the asset module answers, and false without one.
        assertEq(success, !known || !reverts);
        if (success) assertEq(abi.decode(result, (bool)), known && allowed);
        else assertEq(keccak256(result), keccak256(abi.encode(reason)));
    }

    function prove_batchGetAssetTypes_ReturnsTheTypeOfEveryKnownAsset(AssetList memory list) public {
        // Given: Any list of up to three assets.
        (address[] memory assets,,,) = setAssets(list, false);

        // When: Getting their types.
        (bool success, bytes memory result) =
            registry.staticcall(abi.encodeCall(RegistryL1.batchGetAssetTypes, (assets)));

        // Then: It reverts when one has no type.
        for (uint256 i; i < assets.length; ++i) {
            if (list.assetTypes[i] == 0) {
                assertFalse(success);
                assertEq(result, abi.encodeWithSelector(RegistryErrors.UnknownAsset.selector));
                return;
            }
        }

        // And: Else it returns the stored type of each.
        assertTrue(success);
        uint256[] memory assetTypes = abi.decode(result, (uint256[]));
        assertEq(assetTypes.length, assets.length);
        for (uint256 i; i < assets.length; ++i) {
            assertEq(assetTypes[i], list.assetTypes[i]);
        }
    }

    function prove_checkOracleSequence_OfUpToTwoOracles_IsTrueForActiveOraclesInAChainThatEndsInUsd(OracleList memory list)
        public
    {
        // Given: A sequence of up to two oracles.
        vm.assume(list.length <= 2);

        // When: Checking the sequence.
        // Then: It is true for active oracles in a chain that ends in USD.
        assertOracleSequence(list);
    }

    function prove_checkOracleSequence_OfThreeDifferentOracles_IsTrueForActiveOraclesInAChainThatEndsInUsd(OracleList memory list)
        public
    {
        // Given: A sequence of three different oracles.
        vm.assume(list.length == 3 && !hasRepeatedOracle(list));

        // When: Checking the sequence.
        // Then: It is true for active oracles in a chain that ends in USD.
        assertOracleSequence(list);
    }

    function prove_checkOracleSequence_OfThreeOraclesOfWhichTwoAreTheSame_IsTrueForActiveOraclesInAChainThatEndsInUsd(OracleList memory list)
        public
    {
        // Given: A sequence of three oracles of which two are the same.
        vm.assume(list.length == 3 && hasRepeatedOracle(list));

        // When: Checking the sequence.
        // Then: It is true for active oracles in a chain that ends in USD.
        assertOracleSequence(list);
    }

    function prove_getRateInUsd_OfUpToTwoOracles_MultipliesOrDividesByTheRateOfEachOracle(OracleList memory list)
        public
    {
        // Given: A sequence of up to two oracles.
        vm.assume(list.length <= 2);

        // When: Getting its rate.
        // Then: It is one, times the rate of each oracle or divided by it.
        assertRateInUsd(list);
    }

    function prove_getRateInUsd_OfThreeDifferentOracles_MultipliesOrDividesByTheRateOfEachOracle(OracleList memory list)
        public
    {
        // Given: A sequence of three different oracles.
        vm.assume(list.length == 3 && !hasRepeatedOracle(list));

        // When: Getting its rate.
        // Then: It is one, times the rate of each oracle or divided by it.
        assertRateInUsd(list);
    }

    function prove_getRateInUsd_OfThreeOraclesOfWhichTwoAreTheSame_MultipliesOrDividesByTheRateOfEachOracle(OracleList memory list)
        public
    {
        // Given: A sequence of three oracles of which two are the same.
        vm.assume(list.length == 3 && hasRepeatedOracle(list));

        // When: Getting its rate.
        // Then: It is one, times the rate of each oracle or divided by it.
        assertRateInUsd(list);
    }

    function prove_getRateInUsd_RevertsWhenAnOracleReverts(OracleList memory list) public {
        // Given: Any sequence of up to three known oracles, of which one reverts.
        vm.assume(list.known[0] && list.known[1] && list.known[2]);
        (uint256 length, bytes32 oracleSequence) = setOracles(list);
        bool reverts;
        for (uint256 i; i < length; ++i) {
            if (list.answers[i].reverts) reverts = true;
        }
        vm.assume(reverts);

        // When: Getting the rate of the sequence.
        (bool success,) = registry.staticcall(abi.encodeCall(RegistryL1.getRateInUsd, (oracleSequence)));

        // Then: It reverts.
        assertFalse(success);
    }

    function prove_checkOracleSequence_getRateInUsd_GiveNoRateForAnUnknownOracle(OracleList memory list) public {
        // Given: Any sequence of up to three oracles, of which one has no oracle module.
        (uint256 length, bytes32 oracleSequence) = setOracles(list);
        bool unknown;
        for (uint256 i; i < length; ++i) {
            if (!list.known[i]) unknown = true;
        }
        vm.assume(unknown);

        // When: Checking the sequence and getting its rate.
        (bool checked, bytes memory result) =
            registry.staticcall(abi.encodeCall(RegistryL1.checkOracleSequence, (oracleSequence)));
        (bool success,) = registry.staticcall(abi.encodeCall(RegistryL1.getRateInUsd, (oracleSequence)));

        // Then: The sequence is false or reverts, and there is no rate.
        if (checked) assertFalse(abi.decode(result, (bool)));
        assertFalse(success);
    }

    function prove_getRiskFactors_ReturnsTheFactorsOfTheAssetModules(
        AssetList memory list,
        AnswersMock.Answer[3] memory answers,
        address creditor
    ) public {
        // Given: Any list of up to three assets, and any answers of their asset modules.
        (address[] memory assets, uint256[] memory assetIds,, address[] memory modules) = setAssets(list, true);
        for (uint256 i; i < assets.length; ++i) {
            vm.assume(answers[i].word0 <= type(uint16).max && answers[i].word1 <= type(uint16).max);
            if (modules[i] == address(0)) continue;
            AnswersMock(modules[i])
                .setAnswer(abi.encodeCall(IAssetModule.getRiskFactors, (creditor, assets[i], assetIds[i])), answers[i]);
        }

        // When: Getting their risk factors.
        (bool success, bytes memory result) =
            registry.staticcall(abi.encodeCall(RegistryL1.getRiskFactors, (creditor, assets, assetIds)));

        // Then: It reverts at the first asset without a module, or with one that reverts.
        for (uint256 i; i < assets.length; ++i) {
            if (modules[i] == address(0)) {
                assertFalse(success);
                assertEq(result, "");
                return;
            }
            answers[i] = AnswersMock(modules[i])
                .getAnswer(abi.encodeCall(IAssetModule.getRiskFactors, (creditor, assets[i], assetIds[i])));
            if (answers[i].reverts) {
                assertFalse(success);
                assertEq(keccak256(result), keccak256(abi.encode(answers[i].word0, answers[i].word1, answers[i].word2)));
                return;
            }
        }

        // And: Else it returns the factors of each.
        assertTrue(success);
        (uint16[] memory collateralFactors, uint16[] memory liquidationFactors) =
            abi.decode(result, (uint16[], uint16[]));
        assertEq(collateralFactors.length, assets.length);
        assertEq(liquidationFactors.length, assets.length);
        for (uint256 i; i < assets.length; ++i) {
            assertEq(collateralFactors[i], answers[i].word0);
            assertEq(liquidationFactors[i], answers[i].word1);
        }
    }

    function prove_setRiskParametersOfPrimaryAsset_ForwardsTheCallOfTheRiskManager(
        address caller,
        address riskManager,
        address asset,
        uint96 assetType,
        bool known,
        uint256 assetId,
        uint112 maxExposure,
        uint16[2] memory factors,
        CallsMock.Answer memory answer
    ) public {
        // Given: Any risk manager of the creditor, and an asset with an asset module or none.
        vm.mockCall(CREDITOR, abi.encodeCall(ICreditor.riskManager, ()), abi.encode(riskManager));
        uint256 assetModule = known ? uint256(uint160(assetModules[0])) : 0;
        vm.store(registry, assetInformationSlot(asset), bytes32(assetModule << 96 | assetType));
        calls.addAnswer(answer);

        // When: The caller sets the risk parameters of the asset.
        vm.prank(caller);
        (bool success, bytes memory result) = registry.call(
            abi.encodeCall(
                RegistryL1.setRiskParametersOfPrimaryAsset,
                (CREDITOR, asset, assetId, maxExposure, factors[0], factors[1])
            )
        );

        // Then: It reverts at its first failing check.
        assertEq(success, caller == riskManager && known && !answer.reverts);
        if (caller != riskManager) {
            assertEq(result, abi.encodeWithSelector(RegistryErrors.Unauthorized.selector));
        } else if (!known) {
            assertEq(result, "");
        } else if (answer.reverts) {
            assertEq(keccak256(result), keccak256(abi.encode(answer.word0, answer.word1)));
        } else {
            // And: Else the asset module of the asset gets the same parameters.
            assertEq(calls.callsLength(), 1);
            (bytes32 dataHash, address callee) = calls.calls(0);
            assertEq(callee, assetModules[0]);
            assertEq(
                dataHash,
                keccak256(
                    abi.encodeCall(
                        IPrimaryAM.setRiskParameters, (CREDITOR, asset, assetId, maxExposure, factors[0], factors[1])
                    )
                )
            );
        }
    }

    function prove_setRiskParametersOfDerivedAM_ForwardsTheCallOfTheRiskManager(
        address caller,
        address riskManager,
        uint112 maxUsdExposureProtocol,
        uint16 riskFactor,
        CallsMock.Answer memory answer
    ) public {
        // Given: Any risk manager of the creditor.
        vm.mockCall(CREDITOR, abi.encodeCall(ICreditor.riskManager, ()), abi.encode(riskManager));
        calls.addAnswer(answer);

        // When: The caller sets the risk parameters of the protocol.
        vm.prank(caller);
        (bool success, bytes memory result) = registry.call(
            abi.encodeCall(
                RegistryL1.setRiskParametersOfDerivedAM, (CREDITOR, assetModules[0], maxUsdExposureProtocol, riskFactor)
            )
        );

        // Then: It reverts at its first failing check.
        assertEq(success, caller == riskManager && !answer.reverts);
        if (caller != riskManager) {
            assertEq(result, abi.encodeWithSelector(RegistryErrors.Unauthorized.selector));
        } else if (answer.reverts) {
            assertEq(keccak256(result), keccak256(abi.encode(answer.word0, answer.word1)));
        } else {
            // And: Else the asset module gets the same parameters.
            assertEq(calls.callsLength(), 1);
            (bytes32 dataHash, address callee) = calls.calls(0);
            assertEq(callee, assetModules[0]);
            assertEq(
                dataHash,
                keccak256(abi.encodeCall(IDerivedAM.setRiskParameters, (CREDITOR, maxUsdExposureProtocol, riskFactor)))
            );
        }
    }

    function prove_batchProcessDeposit_RevertsWhenPaused(address caller, address creditor, uint256 guardianWord)
        public
    {
        // Given: Paused deposits.
        vm.assume((guardianWord >> 168) % 256 != 0);
        vm.store(registry, bytes32(GUARDIAN_SLOT), bytes32(guardianWord));

        // When: Any caller processes deposits.
        vm.prank(caller);
        (bool success, bytes memory result) = registry.call(
            abi.encodeCall(
                RegistryL1.batchProcessDeposit, (creditor, new address[](1), new uint256[](1), new uint256[](1))
            )
        );

        // Then: It reverts.
        assertFalse(success);
        assertEq(result, abi.encodeWithSelector(GuardianErrors.FunctionIsPaused.selector));
    }

    function prove_batchProcessDeposit_RevertsForACallerThatIsNoAccount(address caller, address creditor) public {
        // Given: A caller that is no account.
        vm.mockCall(FACTORY, abi.encodeCall(IFactory.isAccount, (caller)), abi.encode(false));

        // When: It processes deposits.
        vm.prank(caller);
        (bool success, bytes memory result) = registry.call(
            abi.encodeCall(
                RegistryL1.batchProcessDeposit, (creditor, new address[](1), new uint256[](1), new uint256[](1))
            )
        );

        // Then: It reverts.
        assertFalse(success);
        assertEq(result, abi.encodeWithSelector(RegistryErrors.OnlyAccount.selector));
    }

    function prove_batchProcessDeposit_RevertsWhenTheLengthsDiffer(address creditor, uint256[3] memory lengths) public {
        // Given: Lists of different lengths up to three.
        vm.assume(lengths[0] <= 3 && lengths[1] <= 3 && lengths[2] <= 3);
        vm.assume(lengths[0] != lengths[1] || lengths[0] != lengths[2]);
        uint256[3] memory length;
        for (uint256 i; i < 3; ++i) {
            while (length[i] < lengths[i]) ++length[i];
        }
        vm.mockCall(FACTORY, abi.encodeCall(IFactory.isAccount, (address(this))), abi.encode(true));

        // When: An account processes them.
        (bool success, bytes memory result) = registry.call(
            abi.encodeCall(
                RegistryL1.batchProcessDeposit,
                (creditor, new address[](length[0]), new uint256[](length[1]), new uint256[](length[2]))
            )
        );

        // Then: It reverts.
        assertFalse(success);
        assertEq(result, abi.encodeWithSelector(RegistryErrors.LengthMismatch.selector));
    }

    function prove_batchProcessWithdrawal_RevertsWhenPaused(address caller, address creditor, uint256 guardianWord)
        public
    {
        // Given: Paused withdrawals.
        vm.assume((guardianWord >> 160) % 256 != 0);
        vm.store(registry, bytes32(GUARDIAN_SLOT), bytes32(guardianWord));

        // When: Any caller processes withdrawals.
        vm.prank(caller);
        (bool success, bytes memory result) = registry.call(
            abi.encodeCall(
                RegistryL1.batchProcessWithdrawal, (creditor, new address[](1), new uint256[](1), new uint256[](1))
            )
        );

        // Then: It reverts.
        assertFalse(success);
        assertEq(result, abi.encodeWithSelector(GuardianErrors.FunctionIsPaused.selector));
    }

    function prove_batchProcessWithdrawal_RevertsForACallerThatIsNoAccount(address caller, address creditor) public {
        // Given: A caller that is no account.
        vm.mockCall(FACTORY, abi.encodeCall(IFactory.isAccount, (caller)), abi.encode(false));

        // When: It processes withdrawals.
        vm.prank(caller);
        (bool success, bytes memory result) = registry.call(
            abi.encodeCall(
                RegistryL1.batchProcessWithdrawal, (creditor, new address[](1), new uint256[](1), new uint256[](1))
            )
        );

        // Then: It reverts.
        assertFalse(success);
        assertEq(result, abi.encodeWithSelector(RegistryErrors.OnlyAccount.selector));
    }

    function prove_batchProcessWithdrawal_RevertsWhenTheLengthsDiffer(address creditor, uint256[3] memory lengths)
        public
    {
        // Given: Lists of different lengths up to three.
        vm.assume(lengths[0] <= 3 && lengths[1] <= 3 && lengths[2] <= 3);
        vm.assume(lengths[0] != lengths[1] || lengths[0] != lengths[2]);
        uint256[3] memory length;
        for (uint256 i; i < 3; ++i) {
            while (length[i] < lengths[i]) ++length[i];
        }
        vm.mockCall(FACTORY, abi.encodeCall(IFactory.isAccount, (address(this))), abi.encode(true));

        // When: An account processes them.
        (bool success, bytes memory result) = registry.call(
            abi.encodeCall(
                RegistryL1.batchProcessWithdrawal,
                (creditor, new address[](length[0]), new uint256[](length[1]), new uint256[](length[2]))
            )
        );

        // Then: It reverts.
        assertFalse(success);
        assertEq(result, abi.encodeWithSelector(RegistryErrors.LengthMismatch.selector));
    }

    function prove_batchProcessDeposit_WithACreditor_ProcessesEveryAssetWithinMaxRecursiveCalls(
        AssetList memory list,
        CallsMock.Answer[3] memory answers,
        address creditor,
        uint256 riskParamsWord,
        uint256 guardianWord
    ) public {
        // Given: Any list of up to three assets, any answers of their modules and any limit.
        vm.assume(creditor != address(0) && (guardianWord >> 168) % 256 == 0);
        (address[] memory assets, uint256[] memory assetIds, uint256[] memory amounts, address[] memory modules) =
            setAssets(list, false);
        for (uint256 i; i < assets.length; ++i) {
            assertTrue(
                modules[i] == address(0) || modules[i] == assetModules[0] || modules[i] == assetModules[1]
                    || modules[i] == assetModules[2]
            );
            calls.addAnswer(answers[i]);
        }
        vm.store(registry, bytes32(GUARDIAN_SLOT), bytes32(guardianWord));
        vm.store(registry, riskParamsSlot(creditor), bytes32(riskParamsWord));
        vm.mockCall(FACTORY, abi.encodeCall(IFactory.isAccount, (address(this))), abi.encode(true));

        // When: The account processes the deposits.
        (bool success, bytes memory result) =
            registry.call(abi.encodeCall(RegistryL1.batchProcessDeposit, (creditor, assets, assetIds, amounts)));

        // Then: It reverts at the first unknown asset, reverting module or excess of calls.
        for (uint256 i; i < assets.length; ++i) {
            if (modules[i] == address(0)) {
                assertFalse(success);
                assertEq(result, "");
                return;
            }
            if (answers[i].reverts) {
                assertFalse(success);
                assertEq(keccak256(result), keccak256(abi.encode(answers[i].word0, answers[i].word1)));
                return;
            }
            if (answers[i].word0 > (riskParamsWord >> maxRecursiveCallsOffset()) % 2 ** 64) {
                assertFalse(success);
                assertEq(result, abi.encodeWithSelector(RegistryErrors.MaxRecursiveCallsReached.selector));
                return;
            }
        }

        // And: Else the module of each asset is called once, in order.
        assertTrue(success);
        assertEq(calls.callsLength(), assets.length);
        for (uint256 i; i < assets.length; ++i) {
            (bytes32 dataHash, address callee) = calls.calls(i);
            assertEq(callee, modules[i]);
            assertEq(
                dataHash,
                keccak256(
                    abi.encodeCall(IAssetModule.processDirectDeposit, (creditor, assets[i], assetIds[i], amounts[i]))
                )
            );
        }
    }

    function prove_batchProcessDeposit_WithoutACreditor_PassesWhenEveryAssetIsAllowed(
        AssetList memory list,
        AnswersMock.Answer[3] memory answers,
        uint256 guardianWord
    ) public {
        // Given: Any list of up to three assets, and any answers of their asset modules.
        vm.assume((guardianWord >> 168) % 256 == 0);
        (address[] memory assets, uint256[] memory assetIds, uint256[] memory amounts, address[] memory modules) =
            setAssets(list, true);
        for (uint256 i; i < assets.length; ++i) {
            vm.assume(answers[i].word0 <= 1);
            if (modules[i] == address(0)) continue;
            AnswersMock(modules[i])
                .setAnswer(abi.encodeCall(IAssetModule.isAllowed, (assets[i], assetIds[i])), answers[i]);
        }
        vm.store(registry, bytes32(GUARDIAN_SLOT), bytes32(guardianWord));
        vm.mockCall(FACTORY, abi.encodeCall(IFactory.isAccount, (address(this))), abi.encode(true));

        // When: The account processes the deposits.
        (bool success, bytes memory result) =
            registry.call(abi.encodeCall(RegistryL1.batchProcessDeposit, (address(0), assets, assetIds, amounts)));

        // Then: It reverts at the first unknown asset, reverting module or not allowed asset.
        for (uint256 i; i < assets.length; ++i) {
            if (modules[i] == address(0)) {
                assertFalse(success);
                assertEq(result, "");
                return;
            }
            answers[i] =
                AnswersMock(modules[i]).getAnswer(abi.encodeCall(IAssetModule.isAllowed, (assets[i], assetIds[i])));
            if (answers[i].reverts) {
                assertFalse(success);
                assertEq(keccak256(result), keccak256(abi.encode(answers[i].word0, answers[i].word1, answers[i].word2)));
                return;
            }
            if (answers[i].word0 == 0) {
                assertFalse(success);
                assertEq(result, abi.encodeWithSelector(RegistryErrors.AssetNotAllowed.selector));
                return;
            }
        }

        // And: Else it passes.
        assertTrue(success);
    }

    function prove_batchProcessWithdrawal_WithACreditor_ProcessesEveryAssetAndReturnsItsType(
        AssetList memory list,
        CallsMock.Answer[3] memory answers,
        address creditor,
        uint256 riskParamsWord,
        uint256 guardianWord
    ) public {
        // Given: Any list of up to three assets, any answers of their modules and any limit.
        vm.assume(creditor != address(0) && (guardianWord >> 160) % 256 == 0);
        (address[] memory assets, uint256[] memory assetIds, uint256[] memory amounts, address[] memory modules) =
            setAssets(list, false);
        for (uint256 i; i < assets.length; ++i) {
            calls.addAnswer(answers[i]);
        }
        vm.store(registry, bytes32(GUARDIAN_SLOT), bytes32(guardianWord));
        vm.store(registry, riskParamsSlot(creditor), bytes32(riskParamsWord));
        vm.mockCall(FACTORY, abi.encodeCall(IFactory.isAccount, (address(this))), abi.encode(true));

        // When: The account processes the withdrawals.
        (bool success, bytes memory result) =
            registry.call(abi.encodeCall(RegistryL1.batchProcessWithdrawal, (creditor, assets, assetIds, amounts)));

        // Then: It reverts only at the first asset without a module or with one that reverts.
        for (uint256 i; i < assets.length; ++i) {
            if (modules[i] == address(0)) {
                assertFalse(success);
                assertEq(result, "");
                return;
            }
            if (answers[i].reverts) {
                assertFalse(success);
                assertEq(keccak256(result), keccak256(abi.encode(answers[i].word0, answers[i].word1)));
                return;
            }
        }

        // And: Else the module of each asset is called once, in order. It returns the types.
        assertTrue(success);
        uint256[] memory assetTypes = abi.decode(result, (uint256[]));
        assertEq(assetTypes.length, assets.length);
        assertEq(calls.callsLength(), assets.length);
        for (uint256 i; i < assets.length; ++i) {
            assertEq(assetTypes[i], list.assetTypes[i]);
            (bytes32 dataHash, address callee) = calls.calls(i);
            assertEq(callee, modules[i]);
            assertEq(
                dataHash,
                keccak256(
                    abi.encodeCall(IAssetModule.processDirectWithdrawal, (creditor, assets[i], assetIds[i], amounts[i]))
                )
            );
        }
    }

    function prove_batchProcessWithdrawal_WithoutACreditor_ReturnsTheTypeOfEveryKnownAsset(
        AssetList memory list,
        uint256 guardianWord
    ) public {
        // Given: Any list of up to three assets of an account.
        vm.assume((guardianWord >> 160) % 256 == 0);
        (address[] memory assets, uint256[] memory assetIds, uint256[] memory amounts,) = setAssets(list, false);
        vm.store(registry, bytes32(GUARDIAN_SLOT), bytes32(guardianWord));
        vm.mockCall(FACTORY, abi.encodeCall(IFactory.isAccount, (address(this))), abi.encode(true));

        // When: The account processes the withdrawals.
        (bool success, bytes memory result) =
            registry.call(abi.encodeCall(RegistryL1.batchProcessWithdrawal, (address(0), assets, assetIds, amounts)));

        // Then: It reverts when one has no type.
        for (uint256 i; i < assets.length; ++i) {
            if (list.assetTypes[i] == 0) {
                assertFalse(success);
                assertEq(result, abi.encodeWithSelector(RegistryErrors.UnknownAsset.selector));
                return;
            }
        }

        // And: Else it returns the types and calls no asset module.
        assertTrue(success);
        uint256[] memory assetTypes = abi.decode(result, (uint256[]));
        assertEq(assetTypes.length, assets.length);
        for (uint256 i; i < assets.length; ++i) {
            assertEq(assetTypes[i], list.assetTypes[i]);
        }
        assertEq(calls.callsLength(), 0);
    }

    function prove_getUsdValueExposureToUnderlyingAssetAfterDeposit_ForwardsTheCallOfAnAssetModule(
        address caller,
        uint256 isAssetModuleWord,
        address creditor,
        address asset,
        uint96 assetType,
        bool known,
        uint256[2] memory idAndExposure,
        int256 deltaExposure,
        CallsMock.Answer memory answer
    ) public {
        // Given: Any flag of the caller, and an underlying asset with an asset module or none.
        vm.store(registry, isAssetModuleSlot(caller), bytes32(isAssetModuleWord));
        bytes32 slot = assetInformationSlot(asset);
        if (known) vm.store(registry, slot, bytes32(uint256(uint160(assetModules[0])) << 96 | assetType));
        else vm.store(registry, slot, 0);
        calls.addAnswer(answer);

        // When: The caller asks for the USD exposure to the underlying asset.
        vm.prank(caller);
        (bool success, bytes memory result) = registry.call(
            abi.encodeCall(
                RegistryL1.getUsdValueExposureToUnderlyingAssetAfterDeposit,
                (creditor, asset, idAndExposure[0], idAndExposure[1], deltaExposure)
            )
        );

        // Then: It reverts at its first failing check.
        assertEq(success, isAssetModuleWord % 256 != 0 && known && !answer.reverts);
        if (isAssetModuleWord % 256 == 0) {
            assertEq(result, abi.encodeWithSelector(RegistryErrors.OnlyAssetModule.selector));
        } else if (!known) {
            assertEq(result, "");
        } else if (answer.reverts) {
            assertEq(keccak256(result), keccak256(abi.encode(answer.word0, answer.word1)));
        } else {
            // And: Else the module of the asset gets the same arguments, and its answer is returned.
            assertEq(keccak256(result), keccak256(abi.encode(answer.word0, answer.word1)));
            assertEq(calls.callsLength(), 1);
            (bytes32 dataHash, address callee) = calls.calls(0);
            assertEq(callee, assetModules[0]);
            assertEq(
                dataHash,
                keccak256(
                    abi.encodeCall(
                        IAssetModule.processIndirectDeposit,
                        (creditor, asset, idAndExposure[0], idAndExposure[1], deltaExposure)
                    )
                )
            );
        }
    }

    function prove_getUsdValueExposureToUnderlyingAssetAfterWithdrawal_ForwardsTheCallOfAnAssetModule(
        address caller,
        uint256 isAssetModuleWord,
        address creditor,
        address asset,
        uint96 assetType,
        bool known,
        uint256[2] memory idAndExposure,
        int256 deltaExposure,
        CallsMock.Answer memory answer
    ) public {
        // Given: Any flag of the caller, and an underlying asset with an asset module or none.
        vm.store(registry, isAssetModuleSlot(caller), bytes32(isAssetModuleWord));
        bytes32 slot = assetInformationSlot(asset);
        if (known) vm.store(registry, slot, bytes32(uint256(uint160(assetModules[0])) << 96 | assetType));
        else vm.store(registry, slot, 0);
        calls.addAnswer(answer);

        // When: The caller asks for the USD exposure to the underlying asset.
        vm.prank(caller);
        (bool success, bytes memory result) = registry.call(
            abi.encodeCall(
                RegistryL1.getUsdValueExposureToUnderlyingAssetAfterWithdrawal,
                (creditor, asset, idAndExposure[0], idAndExposure[1], deltaExposure)
            )
        );

        // Then: It reverts at its first failing check.
        assertEq(success, isAssetModuleWord % 256 != 0 && known && !answer.reverts);
        if (isAssetModuleWord % 256 == 0) {
            assertEq(result, abi.encodeWithSelector(RegistryErrors.OnlyAssetModule.selector));
        } else if (!known) {
            assertEq(result, "");
        } else if (answer.reverts) {
            assertEq(keccak256(result), keccak256(abi.encode(answer.word0, answer.word1)));
        } else {
            // And: Else the module of the asset gets the same arguments, and its answer is returned.
            assertEq(keccak256(result), keccak256(abi.encode(answer.word0)));
            assertEq(calls.callsLength(), 1);
            (bytes32 dataHash, address callee) = calls.calls(0);
            assertEq(callee, assetModules[0]);
            assertEq(
                dataHash,
                keccak256(
                    abi.encodeCall(
                        IAssetModule.processIndirectWithdrawal,
                        (creditor, asset, idAndExposure[0], idAndExposure[1], deltaExposure)
                    )
                )
            );
        }
    }

    function prove_getValuesInUsdRecursive_ReturnsTheValuesOfTheAssetModules(
        AssetList memory list,
        AnswersMock.Answer[3] memory answers,
        address creditor
    ) public {
        // Given: Any list of up to three assets, and any answers of their asset modules.
        (address[] memory assets, uint256[] memory assetIds, uint256[] memory amounts, address[] memory modules) =
            setAssets(list, true);
        setValueAnswers(creditor, assets, assetIds, amounts, modules, answers);

        // When: Getting their values in USD.
        (bool success, bytes memory result) = registry.staticcall(
            abi.encodeCall(RegistryL1.getValuesInUsdRecursive, (creditor, assets, assetIds, amounts))
        );

        // Then: It reverts at the first asset without a module or with one that reverts.
        for (uint256 i; i < assets.length; ++i) {
            if (modules[i] == address(0)) {
                assertFalse(success);
                assertEq(result, "");
                return;
            }
            if (answers[i].reverts) {
                assertFalse(success);
                assertEq(keccak256(result), keccak256(abi.encode(answers[i].word0, answers[i].word1, answers[i].word2)));
                return;
            }
        }

        // And: Else each asset has its value and its factors.
        assertTrue(success);
        AssetValueAndRiskFactors[] memory values = abi.decode(result, (AssetValueAndRiskFactors[]));
        assertEq(values.length, assets.length);
        for (uint256 i; i < assets.length; ++i) {
            assertEq(values[i].assetValue, answers[i].word0);
            assertEq(values[i].collateralFactor, answers[i].word1);
            assertEq(values[i].liquidationFactor, answers[i].word2);
        }
    }

    function prove_getValuesInUsd_ReturnsTheValuesOfTheAssetModulesMinusMinUsdValueDownToZero(
        AssetList memory list,
        AnswersMock.Answer[3] memory answers,
        address creditor,
        uint256 riskParamsWord,
        SequencerAnswer memory sequencerAnswer
    ) public {
        // Given: Any list of up to three assets, any answers of their modules and any minimum.
        (address[] memory assets, uint256[] memory assetIds, uint256[] memory amounts, address[] memory modules) =
            setAssets(list, true);
        setValueAnswers(creditor, assets, assetIds, amounts, modules, answers);
        vm.store(registry, riskParamsSlot(creditor), bytes32(riskParamsWord));
        setSequencerUp(sequencerAnswer, creditor);

        // When: Getting their values in USD.
        (bool success, bytes memory result) =
            registry.staticcall(abi.encodeCall(RegistryL1.getValuesInUsd, (creditor, assets, assetIds, amounts)));

        // Then: It reverts at the first asset without a module or with one that reverts.
        for (uint256 i; i < assets.length; ++i) {
            if (modules[i] == address(0)) {
                assertFalse(success);
                assertEq(result, "");
                return;
            }
            if (answers[i].reverts) {
                assertFalse(success);
                assertEq(keccak256(result), keccak256(abi.encode(answers[i].word0, answers[i].word1, answers[i].word2)));
                return;
            }
        }

        // And: Else each asset has its value minus the minimum, down to zero, and its factors.
        assertTrue(success);
        AssetValueAndRiskFactors[] memory values = abi.decode(result, (AssetValueAndRiskFactors[]));
        assertEq(values.length, assets.length);
        for (uint256 i; i < assets.length; ++i) {
            uint256 minUsdValue = riskParamsWord % 2 ** 128;
            assertEq(values[i].assetValue, answers[i].word0 > minUsdValue ? answers[i].word0 - minUsdValue : 0);
            assertEq(values[i].collateralFactor, answers[i].word1);
            assertEq(values[i].liquidationFactor, answers[i].word2);
        }
    }

    function prove_getValuesInNumeraire_ConvertsEachValueInUsdAtTheRateOfTheNumeraire(
        uint256 length,
        AssetValueAndRiskFactors[3] memory answers,
        bool inUsd,
        bool known,
        AnswersMock.Answer memory answer
    ) public {
        // Given: Any list of up to three values in USD, and any answer for the numeraire.
        (address numeraire, address[] memory assets, AssetValueAndRiskFactors[] memory values) =
            setValues(length, answers, inUsd, known, answer);

        // When: Getting the values in the numeraire.
        (bool success, bytes memory result) = registry.staticcall(
            abi.encodeCall(
                RegistryL1.getValuesInNumeraire,
                (numeraire, CREDITOR, assets, new uint256[](assets.length), new uint256[](assets.length))
            )
        );

        // Then: It reverts without a rate, or when a value has no result at that rate.
        if (!inUsd) {
            if (!known || answer.reverts) {
                assertFalse(success);
                if (!known) assertEq(result, "");
                else assertEq(keccak256(result), keccak256(abi.encode(answer.word0, answer.word1, answer.word2)));
                return;
            }
            for (uint256 i; i < values.length; ++i) {
                (uint256 high, uint256 low) = fullMul(values[i].assetValue, 1e18);
                if (high != 0 || answer.word0 == 0) {
                    assertFalse(success);
                    assertEq(result, "");
                    return;
                }
                values[i].assetValue = low / answer.word0;
            }
        }

        // And: Else each is its value in USD times 1e18 over the rate, with the same factors.
        assertTrue(success);
        assertEq(keccak256(result), keccak256(abi.encode(values)));
    }

    function prove_getTotalValue_IsTheSumOfTheValuesInUsdInTheNumeraire(
        uint256 length,
        AssetValueAndRiskFactors[3] memory answers,
        bool inUsd,
        bool known,
        AnswersMock.Answer memory answer
    ) public {
        // Given: Any list of up to three values in USD, and any answer for the numeraire.
        (address numeraire, address[] memory assets, AssetValueAndRiskFactors[] memory values) =
            setValues(length, answers, inUsd, known, answer);
        uint256 sum;
        bool overflows;
        for (uint256 i; i < values.length; ++i) {
            unchecked {
                sum += values[i].assetValue;
            }
            overflows = overflows || sum < values[i].assetValue;
        }

        // When: Getting the total value in the numeraire.
        (bool success, bytes memory result) = registry.staticcall(
            abi.encodeCall(
                RegistryL1.getTotalValue,
                (numeraire, CREDITOR, assets, new uint256[](assets.length), new uint256[](assets.length))
            )
        );

        // Then: It is that sum at the rate of the numeraire, and it reverts when either has no result.
        if (overflows) {
            assertFalse(success);
            assertEq(result, stdError.arithmeticError);
        } else {
            assertValueInNumeraire(success, result, sum, inUsd, known, answer);
        }
    }

    function prove_getCollateralValue_IsTheSumOfTheValuesInUsdTimesTheirCollateralFactorsInTheNumeraire(
        uint256 length,
        AssetValueAndRiskFactors[3] memory answers,
        bool inUsd,
        bool known,
        AnswersMock.Answer memory answer
    ) public {
        // Given: Any list of up to three values in USD, and any answer for the numeraire.
        (address numeraire, address[] memory assets, AssetValueAndRiskFactors[] memory values) =
            setValues(length, answers, inUsd, known, answer);
        uint256 sum;
        bool overflows;
        for (uint256 i; i < values.length; ++i) {
            (uint256 highProduct, uint256 product) = fullMul(values[i].assetValue, values[i].collateralFactor);
            unchecked {
                sum += product;
            }
            overflows = overflows || highProduct != 0 || sum < product;
        }

        // When: Getting the collateral value in the numeraire.
        (bool success, bytes memory result) = registry.staticcall(
            abi.encodeCall(
                RegistryL1.getCollateralValue,
                (numeraire, CREDITOR, assets, new uint256[](assets.length), new uint256[](assets.length))
            )
        );

        // Then: It is that sum at the rate of the numeraire, and it reverts when either has no result.
        if (overflows) {
            assertFalse(success);
            assertEq(result, stdError.arithmeticError);
        } else {
            assertValueInNumeraire(success, result, sum / 10_000, inUsd, known, answer);
        }
    }

    function prove_getLiquidationValue_IsTheSumOfTheValuesInUsdTimesTheirLiquidationFactorsInTheNumeraire(
        uint256 length,
        AssetValueAndRiskFactors[3] memory answers,
        bool inUsd,
        bool known,
        AnswersMock.Answer memory answer
    ) public {
        // Given: Any list of up to three values in USD, and any answer for the numeraire.
        (address numeraire, address[] memory assets, AssetValueAndRiskFactors[] memory values) =
            setValues(length, answers, inUsd, known, answer);
        uint256 sum;
        bool overflows;
        for (uint256 i; i < values.length; ++i) {
            (uint256 highProduct, uint256 product) = fullMul(values[i].assetValue, values[i].liquidationFactor);
            unchecked {
                sum += product;
            }
            overflows = overflows || highProduct != 0 || sum < product;
        }

        // When: Getting the liquidation value in the numeraire.
        (bool success, bytes memory result) = registry.staticcall(
            abi.encodeCall(
                RegistryL1.getLiquidationValue,
                (numeraire, CREDITOR, assets, new uint256[](assets.length), new uint256[](assets.length))
            )
        );

        // Then: It is that sum at the rate of the numeraire, and it reverts when either has no result.
        if (overflows) {
            assertFalse(success);
            assertEq(result, stdError.arithmeticError);
        } else {
            assertValueInNumeraire(success, result, sum / 10_000, inUsd, known, answer);
        }
    }

    function prove_getValuesInNumeraire_getTotalValue_getCollateralValue_getLiquidationValue_RevertAsGetValuesInUsd(
        AssetList memory list,
        AnswersMock.Answer[3] memory answers,
        address numeraire,
        address creditor,
        uint256 riskParamsWord,
        SequencerAnswer memory sequencerAnswer
    ) public {
        // Given: Up to three assets, of which one has no module or one that reverts.
        (address[] memory assets, uint256[] memory assetIds, uint256[] memory amounts, address[] memory modules) =
            setAssets(list, true);
        setValueAnswers(creditor, assets, assetIds, amounts, modules, answers);
        bool reverts;
        for (uint256 i; i < assets.length; ++i) {
            if (modules[i] == address(0) || answers[i].reverts) reverts = true;
        }
        vm.assume(reverts);
        vm.store(registry, riskParamsSlot(creditor), bytes32(riskParamsWord));
        setSequencerUp(sequencerAnswer, creditor);
        (bool success, bytes memory reason) =
            registry.staticcall(abi.encodeCall(RegistryL1.getValuesInUsd, (creditor, assets, assetIds, amounts)));
        assertFalse(success);

        // When: Getting each value in the numeraire.
        bytes memory arguments = abi.encode(numeraire, creditor, assets, assetIds, amounts);
        bytes4[4] memory selectors = [
            RegistryL1.getValuesInNumeraire.selector,
            RegistryL1.getTotalValue.selector,
            RegistryL1.getCollateralValue.selector,
            RegistryL1.getLiquidationValue.selector
        ];
        for (uint256 i; i < selectors.length; ++i) {
            bytes memory result;
            (success, result) = registry.staticcall(bytes.concat(selectors[i], arguments));

            // Then: It reverts with the same reason.
            assertFalse(success);
            assertEq(keccak256(result), keccak256(reason));
        }
    }
}
