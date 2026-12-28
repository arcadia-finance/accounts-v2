/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { IAssetModule } from "../../../src/interfaces/IAssetModule.sol";
import { IChainLinkData } from "../../../src/interfaces/IChainLinkData.sol";
import { ICreditor } from "../../../src/interfaces/ICreditor.sol";
import { Registry_Symbolic_Test } from "./Registry.symbolic.t.sol";
import { RegistryErrors } from "../../../src/libraries/Errors.sol";
import { RegistryL2 } from "../../../src/registries/RegistryL2.sol";
import { RegistryL2Extension } from "../../utils/extensions/RegistryL2Extension.sol";
import { stdError } from "../../../lib/forge-std/src/StdError.sol";

/**
 * @notice Symbolic tests for the contract "RegistryL2".
 */
contract RegistryL2_Symbolic_Test is Registry_Symbolic_Test {
    /* //////////////////////////////////////////////////////////////
                                CONSTANTS
    ////////////////////////////////////////////////////////////// */

    address internal constant NEW_SEQUENCER_UPTIME_ORACLE = address(0x5E92);
    address internal constant SEQUENCER_UPTIME_ORACLE = address(0x5E9);
    uint256 internal constant SEQUENCER_UPTIME_ORACLE_SLOT = 3;

    /* //////////////////////////////////////////////////////////////
                                  SETUP
    ////////////////////////////////////////////////////////////// */

    function setUp() public override {
        Registry_Symbolic_Test.setUp();
        vm.mockCall(
            SEQUENCER_UPTIME_ORACLE,
            abi.encodeCall(IChainLinkData.latestRoundData, ()),
            abi.encode(uint80(0), int256(1), uint256(0), uint256(0), uint80(0))
        );
        registry = address(new RegistryL2Extension(address(this), FACTORY, SEQUENCER_UPTIME_ORACLE));
    }

    /* //////////////////////////////////////////////////////////////
                              HELPER FUNCTIONS
    ////////////////////////////////////////////////////////////// */

    function mappingsSlot() internal pure override returns (uint256) {
        return 4;
    }

    function maxRecursiveCallsOffset() internal pure override returns (uint256) {
        return 192;
    }

    function pricingCalls(address numeraire, address creditor, address asset, uint256 assetId, uint256 amount)
        internal
        pure
        returns (bytes[5] memory calls_)
    {
        // Stages a call of every function that prices the assets of an account.
        address[] memory assets = new address[](1);
        uint256[] memory assetIds = new uint256[](1);
        uint256[] memory amounts = new uint256[](1);
        (assets[0], assetIds[0], amounts[0]) = (asset, assetId, amount);
        bytes memory arguments = abi.encode(numeraire, creditor, assets, assetIds, amounts);
        calls_[0] = abi.encodeCall(RegistryL2.getValuesInUsd, (creditor, assets, assetIds, amounts));
        calls_[1] = bytes.concat(RegistryL2.getValuesInNumeraire.selector, arguments);
        calls_[2] = bytes.concat(RegistryL2.getTotalValue.selector, arguments);
        calls_[3] = bytes.concat(RegistryL2.getCollateralValue.selector, arguments);
        calls_[4] = bytes.concat(RegistryL2.getLiquidationValue.selector, arguments);
    }

    function setAnsweringModule(address asset, address numeraire) internal {
        // Stages an asset and a numeraire with an asset module that returns a value for every call.
        vm.mockCall(assetModules[0], abi.encodeWithSelector(IAssetModule.getValue.selector), abi.encode(1e18, 1, 1));
        bytes32 information = bytes32(uint256(uint160(assetModules[0])) << 96);
        vm.store(registry, assetInformationSlot(asset), information);
        vm.store(registry, assetInformationSlot(numeraire), information);
    }

    function setSequencerAnswer(address oracle, SequencerAnswer memory answer) internal {
        // Stages the answer of a sequencer uptime oracle.
        bytes memory call_ = abi.encodeCall(IChainLinkData.latestRoundData, ());
        if (answer.reverts) {
            vm.mockCallRevert(oracle, call_, abi.encode(answer.answer));
        } else {
            vm.mockCall(
                oracle,
                call_,
                abi.encode(answer.roundId, answer.answer, answer.startedAt, answer.updatedAt, answer.roundId)
            );
        }
    }

    function setSequencerUp(SequencerAnswer memory answer, address creditor) internal override {
        uint256 gracePeriod = (uint256(vm.load(registry, riskParamsSlot(creditor))) >> 128) % 2 ** 64;
        vm.assume(
            answer.reverts
                || (answer.answer != 1
                    && answer.startedAt <= answer.timestamp
                    && answer.timestamp - answer.startedAt >= gracePeriod)
        );
        vm.warp(answer.timestamp);
        setSequencerAnswer(SEQUENCER_UPTIME_ORACLE, answer);
    }

    /* //////////////////////////////////////////////////////////////
                                  TESTS
    ////////////////////////////////////////////////////////////// */

    function prove_constructor_PassesForASequencerUptimeOracleThatAnswers(
        address owner,
        address factory,
        SequencerAnswer memory answer
    ) public {
        // Given: Any owner and factory, and any answer of the sequencer uptime oracle.
        vm.warp(answer.timestamp);
        setSequencerAnswer(NEW_SEQUENCER_UPTIME_ORACLE, answer);

        // When: Deploying the registry.
        try new RegistryL2Extension(owner, factory, NEW_SEQUENCER_UPTIME_ORACLE) returns (
            RegistryL2Extension deployed
        ) {
            // Then: It has them, for an oracle that answers.
            assertFalse(answer.reverts);
            assertTrue(answer.answer == 1 || answer.startedAt <= answer.timestamp);
            assertEq(deployed.owner(), owner);
            assertEq(deployed.FACTORY(), factory);
            assertEq(deployed.getSequencerUptimeOracle(), NEW_SEQUENCER_UPTIME_ORACLE);
        } catch (bytes memory reason) {
            // And: It reverts for an oracle that reverts, and panics for a start in the future.
            if (answer.reverts) {
                assertEq(reason, abi.encodeWithSelector(RegistryErrors.OracleReverting.selector));
            } else {
                assertTrue(answer.answer != 1 && answer.startedAt > answer.timestamp);
                assertEq(reason, stdError.arithmeticError);
            }
        }
    }

    function prove_isSequencerDown_IsTrueAtAnswerOneAndWithinTheGracePeriod(
        SequencerAnswer memory answer,
        address creditor,
        uint256 riskParamsWord
    ) public {
        // Given: Any answer of the sequencer uptime oracle, and any grace period of the creditor.
        vm.store(registry, riskParamsSlot(creditor), bytes32(riskParamsWord));
        vm.warp(answer.timestamp);
        setSequencerAnswer(SEQUENCER_UPTIME_ORACLE, answer);

        // When: Checking if the sequencer is down.
        (bool success, bytes memory result) =
            registry.staticcall(abi.encodeCall(RegistryL2Extension.isSequencerDown, (creditor)));

        // Then: It panics for a start in the future, unless the answer is one.
        if (!answer.reverts && answer.answer != 1 && answer.startedAt > answer.timestamp) {
            assertFalse(success);
            assertEq(result, stdError.arithmeticError);
            return;
        }

        // And: Else it is down at answer one and within the grace period, and up without answer.
        assertTrue(success);
        (bool answers, bool sequencerDown) = abi.decode(result, (bool, bool));
        assertEq(answers, !answer.reverts);
        assertEq(
            sequencerDown,
            !answer.reverts
                && (answer.answer == 1 || answer.timestamp - answer.startedAt < (riskParamsWord >> 128) % 2 ** 64)
        );
    }

    function prove_setSequencerUptimeOracle_ReplacesOnlyAnOracleThatRevertsByOneThatAnswers(
        address caller,
        address owner,
        SequencerAnswer memory oldAnswer,
        SequencerAnswer memory newAnswer,
        bytes32 otherSlot,
        bytes32 otherWord
    ) public {
        // Given: Any owner, and any answers of the current and the new sequencer uptime oracle.
        vm.assume(otherSlot != bytes32(SEQUENCER_UPTIME_ORACLE_SLOT));
        vm.store(registry, otherSlot, otherWord);
        vm.store(registry, 0, toWord(owner));
        otherWord = vm.load(registry, otherSlot);
        vm.warp(oldAnswer.timestamp);
        setSequencerAnswer(SEQUENCER_UPTIME_ORACLE, oldAnswer);
        setSequencerAnswer(NEW_SEQUENCER_UPTIME_ORACLE, newAnswer);

        // When: The caller sets the new oracle.
        vm.prank(caller);
        (bool success, bytes memory result) =
            registry.call(abi.encodeCall(RegistryL2.setSequencerUptimeOracle, (NEW_SEQUENCER_UPTIME_ORACLE)));

        // Then: It reverts at its first failing check.
        if (caller != owner) {
            assertFalse(success);
            assertEq(result, toError("UNAUTHORIZED"));
        } else if (!oldAnswer.reverts) {
            assertFalse(success);
            bool panics = oldAnswer.answer != 1 && oldAnswer.startedAt > oldAnswer.timestamp;
            if (panics) assertEq(result, stdError.arithmeticError);
            else assertEq(result, abi.encodeWithSelector(RegistryErrors.OracleNotReverting.selector));
        } else if (newAnswer.reverts) {
            assertFalse(success);
            assertEq(result, abi.encodeWithSelector(RegistryErrors.OracleReverting.selector));
        } else if (newAnswer.answer != 1 && newAnswer.startedAt > oldAnswer.timestamp) {
            assertFalse(success);
            assertEq(result, stdError.arithmeticError);
        } else {
            assertTrue(success);
        }

        // And: Else only the oracle is replaced.
        assertEq(
            RegistryL2Extension(registry).getSequencerUptimeOracle(),
            success ? NEW_SEQUENCER_UPTIME_ORACLE : SEQUENCER_UPTIME_ORACLE
        );
        assertEq(vm.load(registry, otherSlot), otherWord);
    }

    function prove_riskParams_setRiskParameters_StoreAndReadTheParametersOfTheRiskManager(
        address caller,
        address riskManager,
        uint128 minUsdValue,
        uint64 gracePeriod,
        uint64 maxRecursiveCalls,
        uint256 oldWord,
        bytes32 otherSlot,
        bytes32 otherWord
    ) public {
        // Given: Any risk manager and any risk parameters of the creditor.
        bytes32 slot = riskParamsSlot(CREDITOR);
        vm.assume(otherSlot != slot);
        vm.store(registry, otherSlot, otherWord);
        vm.store(registry, slot, bytes32(oldWord));
        vm.mockCall(CREDITOR, abi.encodeCall(ICreditor.riskManager, ()), abi.encode(riskManager));

        // When: The caller sets the risk parameters.
        vm.prank(caller);
        (bool success, bytes memory result) = registry.call(
            abi.encodeCall(RegistryL2.setRiskParameters, (CREDITOR, minUsdValue, gracePeriod, maxRecursiveCalls))
        );

        // Then: Only the risk manager can.
        assertEq(success, caller == riskManager);
        if (!success) assertEq(result, abi.encodeWithSelector(RegistryErrors.Unauthorized.selector));

        // And: Each parameter is read back, and no other slot changes.
        (uint256 storedMinUsdValue, uint256 storedGracePeriod, uint256 storedMaxRecursiveCalls) =
            RegistryL2(registry).riskParams(CREDITOR);
        assertEq(storedMinUsdValue, success ? minUsdValue : oldWord % 2 ** 128);
        assertEq(storedGracePeriod, success ? gracePeriod : (oldWord >> 128) % 2 ** 64);
        assertEq(storedMaxRecursiveCalls, success ? maxRecursiveCalls : oldWord >> 192);
        assertEq(vm.load(registry, otherSlot), otherWord);
    }

    function prove_getValuesInUsd_getValuesInNumeraire_getTotalValue_getCollateralValue_getLiquidationValue_RevertWhileTheSequencerIsDown(
        SequencerAnswer memory answer,
        address numeraire,
        address creditor,
        uint256 riskParamsWord,
        address asset,
        uint256 assetId,
        uint256 amount
    ) public {
        // Given: A sequencer that is down, or up within the grace period of the creditor.
        uint256 gracePeriod = (riskParamsWord >> 128) % 2 ** 64;
        vm.assume(!answer.reverts);
        vm.assume(
            answer.answer == 1
                || (answer.startedAt <= answer.timestamp && answer.timestamp - answer.startedAt < gracePeriod)
        );
        vm.store(registry, riskParamsSlot(creditor), bytes32(riskParamsWord));
        vm.warp(answer.timestamp);
        setSequencerAnswer(SEQUENCER_UPTIME_ORACLE, answer);

        // And: An asset and a numeraire with an asset module that answers.
        setAnsweringModule(asset, numeraire);

        // When: Getting any value of an asset.
        bytes[5] memory calls_ = pricingCalls(numeraire, creditor, asset, assetId, amount);
        for (uint256 i; i < calls_.length; ++i) {
            (bool success, bytes memory result) = registry.staticcall(calls_[i]);

            // Then: It reverts.
            assertFalse(success);
            assertEq(result, abi.encodeWithSelector(RegistryErrors.SequencerDown.selector));
        }
    }

    function prove_getValuesInUsd_getValuesInNumeraire_getTotalValue_getCollateralValue_getLiquidationValue_PanicForAStartInTheFuture(
        SequencerAnswer memory answer,
        address numeraire,
        address creditor,
        address asset,
        uint256 assetId,
        uint256 amount
    ) public {
        // Given: A sequencer that is up since a time in the future.
        vm.assume(!answer.reverts && answer.answer != 1 && answer.startedAt > answer.timestamp);
        vm.warp(answer.timestamp);
        setSequencerAnswer(SEQUENCER_UPTIME_ORACLE, answer);

        // And: An asset and a numeraire with an asset module that answers.
        setAnsweringModule(asset, numeraire);

        // When: Getting any value of an asset.
        bytes[5] memory calls_ = pricingCalls(numeraire, creditor, asset, assetId, amount);
        for (uint256 i; i < calls_.length; ++i) {
            (bool success, bytes memory result) = registry.staticcall(calls_[i]);

            // Then: It panics.
            assertFalse(success);
            assertEq(result, stdError.arithmeticError);
        }
    }
}
