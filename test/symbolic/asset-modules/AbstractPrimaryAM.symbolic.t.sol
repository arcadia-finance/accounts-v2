/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { AssetModule } from "../../../src/asset-modules/abstracts/AbstractAM.sol";
import { IRegistry } from "../../../src/asset-modules/interfaces/IRegistry.sol";
import { PrimaryAM } from "../../../src/asset-modules/abstracts/AbstractPrimaryAM.sol";
import { PrimaryAMMock } from "../../utils/mocks/asset-modules/PrimaryAMMock.sol";
import { stdError } from "../../../lib/forge-std/src/StdError.sol";
import { Symbolic_Test } from "../Symbolic.t.sol";

/**
 * @notice Symbolic tests for the abstract contract "PrimaryAM".
 */
// forge-lint: disable-next-item(unsafe-typecast)
contract AbstractPrimaryAM_Symbolic_Test is Symbolic_Test {
    /* //////////////////////////////////////////////////////////////
                                CONSTANTS
    ////////////////////////////////////////////////////////////// */

    uint256 internal constant ASSET_TO_INFORMATION_SLOT = 3;
    address internal constant REGISTRY = address(0x4E6);
    uint256 internal constant RISK_PARAMS_SLOT = 2;

    /* //////////////////////////////////////////////////////////////
                                 STRUCTS
    ////////////////////////////////////////////////////////////// */

    struct AssetState {
        uint256 unitWord;
        uint256 riskParamsWord;
        bytes32 otherWord;
        bytes32 otherSlot;
        bytes32 oracleSequence;
        address creditor;
        address asset;
        uint256 assetId;
    }

    struct RateAnswer {
        uint256 rate;
        bytes32 reason;
        bool reverts;
    }

    /* //////////////////////////////////////////////////////////////
                             TEST CONTRACTS
    ////////////////////////////////////////////////////////////// */

    PrimaryAMMock internal assetModule;

    /* //////////////////////////////////////////////////////////////
                                  SETUP
    ////////////////////////////////////////////////////////////// */

    function setUp() public {
        assetModule = new PrimaryAMMock(address(this), REGISTRY, 1);
    }

    /* //////////////////////////////////////////////////////////////
                              HELPER FUNCTIONS
    ////////////////////////////////////////////////////////////// */

    function setAssetState(AssetState memory state) internal returns (bytes32 riskParamsSlot, bytes32 informationSlot) {
        // Stages any words in the slots of the asset and in one other slot.
        bytes32 assetKey = bytes32((state.assetId << 160) | uint160(state.asset));
        riskParamsSlot = keccak256(abi.encode(assetKey, keccak256(abi.encode(state.creditor, RISK_PARAMS_SLOT))));
        informationSlot = keccak256(abi.encode(assetKey, ASSET_TO_INFORMATION_SLOT));
        vm.store(address(assetModule), state.otherSlot, state.otherWord);
        vm.store(address(assetModule), riskParamsSlot, bytes32(state.riskParamsWord));
        vm.store(address(assetModule), informationSlot, bytes32(state.unitWord));
        vm.store(address(assetModule), addToSlot(informationSlot, 1), state.oracleSequence);
        state.otherWord = vm.load(address(assetModule), state.otherSlot);
    }

    function setRateAnswer(bytes32 oracleSequence, RateAnswer memory answer) internal {
        // Stages the answer of the registry for the rate of the sequence.
        bytes memory call_ = abi.encodeCall(IRegistry.getRateInUsd, (oracleSequence));
        if (answer.reverts) vm.mockCallRevert(REGISTRY, call_, abi.encode(answer.reason));
        else vm.mockCall(REGISTRY, call_, abi.encode(answer.rate));
    }

    /* //////////////////////////////////////////////////////////////
                                  TESTS
    ////////////////////////////////////////////////////////////// */

    function prove_constructor_SetsTheOwnerTheRegistryAndTheAssetType(
        address owner_,
        address registry_,
        uint256 assetType_
    ) public {
        // Given: Any owner, registry and asset type.
        // When: Deploying the asset module.
        PrimaryAMMock deployed = new PrimaryAMMock(owner_, registry_, assetType_);

        // Then: It has them.
        assertEq(deployed.owner(), owner_);
        assertEq(deployed.REGISTRY(), registry_);
        assertEq(deployed.ASSET_TYPE(), assetType_);
    }

    function prove_riskParams_assetToInformation_ReadThePackedWords(AssetState memory state) public {
        // Given: Any state of an asset.
        setAssetState(state);
        bytes32 assetKey = bytes32((state.assetId << 160) | uint160(state.asset));

        // When: Reading it.
        (uint256 lastExposureAsset, uint256 maxExposure, uint256 collateralFactor, uint256 liquidationFactor) =
            assetModule.riskParams(state.creditor, assetKey);
        (uint256 assetUnit, bytes32 oracleSequence) = assetModule.assetToInformation(assetKey);

        // Then: Every field is its own part of the word.
        assertEq(lastExposureAsset, state.riskParamsWord % 2 ** 112);
        assertEq(maxExposure, (state.riskParamsWord >> 112) % 2 ** 112);
        assertEq(collateralFactor, (state.riskParamsWord >> 224) % 2 ** 16);
        assertEq(liquidationFactor, state.riskParamsWord >> 240);
        assertEq(assetUnit, state.unitWord % 2 ** 64);
        assertEq(oracleSequence, state.oracleSequence);
    }

    function prove_setOracles_ReplacesOnlyABrokenSequenceByAWorkingOne(
        AssetState memory state,
        address caller,
        address owner,
        bytes32 newOracles,
        bool oldWorks,
        bool newWorks
    ) public {
        // Given: Any owner, sequence and answers of the registry.
        (, bytes32 informationSlot) = setAssetState(state);
        vm.store(address(assetModule), 0, toWord(owner));
        state.otherWord = vm.load(address(assetModule), state.otherSlot);
        vm.assume(state.otherSlot != addToSlot(informationSlot, 1));
        if (state.oracleSequence == newOracles) oldWorks = newWorks;
        vm.mockCall(
            REGISTRY, abi.encodeCall(IRegistry.checkOracleSequence, (state.oracleSequence)), abi.encode(oldWorks)
        );
        vm.mockCall(REGISTRY, abi.encodeCall(IRegistry.checkOracleSequence, (newOracles)), abi.encode(newWorks));

        // When: The caller sets a new sequence.
        vm.prank(caller);
        (bool success, bytes memory result) =
            address(assetModule).call(abi.encodeCall(PrimaryAM.setOracles, (state.asset, state.assetId, newOracles)));

        // Then: It reverts at its first failing check.
        if (caller != owner) {
            assertFalse(success);
            assertEq(result, toError("UNAUTHORIZED"));
        } else if (oldWorks) {
            assertFalse(success);
            assertEq(result, abi.encodeWithSelector(PrimaryAM.OracleStillActive.selector));
        } else if (!newWorks) {
            assertFalse(success);
            assertEq(result, abi.encodeWithSelector(PrimaryAM.BadOracleSequence.selector));
        } else {
            assertTrue(success);
        }

        // And: Only the sequence of the asset is replaced.
        assertEq(
            vm.load(address(assetModule), addToSlot(informationSlot, 1)), success ? newOracles : state.oracleSequence
        );
        assertEq(vm.load(address(assetModule), state.otherSlot), state.otherWord);
    }

    function prove_setOracles_RevertsWhenTheRegistryCannotReadASequence(
        AssetState memory state,
        bytes32 newOracles,
        bytes32 reason,
        bool oldReverts
    ) public {
        // Given: A registry that reverts on the current sequence, or only on the new one.
        setAssetState(state);
        vm.assume(state.otherSlot != 0 && state.oracleSequence != newOracles);
        bytes memory oldCall = abi.encodeCall(IRegistry.checkOracleSequence, (state.oracleSequence));
        if (oldReverts) {
            vm.mockCallRevert(REGISTRY, oldCall, abi.encode(reason));
        } else {
            vm.mockCall(REGISTRY, oldCall, abi.encode(false));
            vm.mockCallRevert(REGISTRY, abi.encodeCall(IRegistry.checkOracleSequence, (newOracles)), abi.encode(reason));
        }

        // When: The owner sets the new sequence.
        (bool success, bytes memory result) =
            address(assetModule).call(abi.encodeCall(PrimaryAM.setOracles, (state.asset, state.assetId, newOracles)));

        // Then: It reverts with the reason of the registry.
        assertFalse(success);
        assertEq(keccak256(result), keccak256(abi.encode(reason)));
    }

    function prove_getValue_IsTheAmountTimesTheRateOverTheUnitWithTheFactorsOfTheCreditor(
        AssetState memory state,
        RateAnswer memory answer,
        uint256 amount
    ) public {
        // Given: Any state of an asset, and any answer of the registry for its sequence.
        setAssetState(state);
        setRateAnswer(state.oracleSequence, answer);
        uint256 assetUnit = state.unitWord % 2 ** 64;
        (uint256 high, uint256 low) = fullMul(amount, answer.rate);

        // When: Getting its value.
        (bool success, bytes memory result) = address(assetModule)
            .staticcall(abi.encodeCall(PrimaryAM.getValue, (state.creditor, state.asset, state.assetId, amount)));

        // Then: It reverts as the registry, for a zero unit and for a product above a word.
        assertEq(success, !answer.reverts && assetUnit != 0 && high == 0);
        if (!success) {
            assertEq(keccak256(result), answer.reverts ? keccak256(abi.encode(answer.reason)) : keccak256(""));
            return;
        }

        // And: Else it is the product over the unit, rounded down, with the stored factors.
        (uint256 valueInUsd, uint256 collateralFactor, uint256 liquidationFactor) =
            abi.decode(result, (uint256, uint256, uint256));
        assertEq(valueInUsd, low / assetUnit);
        assertEq(collateralFactor, (state.riskParamsWord >> 224) % 2 ** 16);
        assertEq(liquidationFactor, state.riskParamsWord >> 240);
    }

    function prove_getRiskFactors_ReturnsTheStoredFactors(AssetState memory state) public {
        // Given: Any state of an asset.
        setAssetState(state);

        // When: Getting its risk factors.
        (bool success, bytes memory result) = address(assetModule)
            .staticcall(abi.encodeCall(PrimaryAM.getRiskFactors, (state.creditor, state.asset, state.assetId)));

        // Then: They are the stored ones.
        assertTrue(success);
        assertEq(
            keccak256(result),
            keccak256(abi.encode((state.riskParamsWord >> 224) % 2 ** 16, state.riskParamsWord >> 240))
        );
    }

    function prove_setRiskParameters_StoresOrderedFactorsAndLeavesTheExposure(
        AssetState memory state,
        address caller,
        uint112 maxExposure,
        uint16 collateralFactor,
        uint16 liquidationFactor
    ) public {
        // Given: Any state of an asset.
        (bytes32 slot,) = setAssetState(state);
        vm.assume(state.otherSlot != slot);

        // When: The caller sets its risk parameters.
        vm.prank(caller);
        (bool success, bytes memory result) = address(assetModule)
            .call(
                abi.encodeCall(
                    PrimaryAM.setRiskParameters,
                    (state.creditor, state.asset, state.assetId, maxExposure, collateralFactor, liquidationFactor)
                )
            );

        // Then: It reverts at its first failing check.
        bytes4 expected = caller != REGISTRY
            ? AssetModule.OnlyRegistry.selector
            : collateralFactor > 10_000
                ? PrimaryAM.CollFactorNotInLimits.selector
                : liquidationFactor > 10_000
                    ? PrimaryAM.LiqFactorNotInLimits.selector
                    : collateralFactor > liquidationFactor ? PrimaryAM.CollFactorExceedsLiqFactor.selector : bytes4(0);
        assertEq(success, expected == bytes4(0));
        if (!success) assertEq(keccak256(result), keccak256(abi.encodeWithSelector(expected)));

        // And: Else the word has the new parameters and the same exposure. No other slot changes.
        uint256 stored = state.riskParamsWord % 2 ** 112 | uint256(maxExposure) << 112 | uint256(collateralFactor)
            << 224 | uint256(liquidationFactor) << 240;
        assertEq(uint256(vm.load(address(assetModule), slot)), success ? stored : state.riskParamsWord);
        assertEq(vm.load(address(assetModule), state.otherSlot), state.otherWord);
    }

    function prove_processDirectDeposit_PassesOnlyBelowMaxExposureAndAddsTheAmount(
        AssetState memory state,
        address caller,
        uint256 amount
    ) public {
        // Given: Any state of an asset.
        (bytes32 slot,) = setAssetState(state);
        vm.assume(state.otherSlot != slot);
        uint256 lastExposureAsset = state.riskParamsWord % 2 ** 112;
        uint256 maxExposure = (state.riskParamsWord >> 112) % 2 ** 112;

        // When: The caller processes a direct deposit.
        vm.prank(caller);
        (bool success, bytes memory result) = address(assetModule)
            .call(abi.encodeCall(PrimaryAM.processDirectDeposit, (state.creditor, state.asset, state.assetId, amount)));

        // Then: It reverts at its first failing check.
        uint256 stored = state.riskParamsWord;
        if (caller != REGISTRY) {
            assertFalse(success);
            assertEq(result, abi.encodeWithSelector(AssetModule.OnlyRegistry.selector));
        } else if (amount > type(uint256).max - lastExposureAsset) {
            assertFalse(success);
            assertEq(result, stdError.arithmeticError);
        } else if (lastExposureAsset + amount >= maxExposure) {
            assertFalse(success);
            assertEq(result, abi.encodeWithSelector(AssetModule.ExposureNotInLimits.selector));
        } else {
            // And: Else it counts one call, and the exposure rises by the amount.
            assertTrue(success);
            assertEq(result, abi.encode(1));
            stored = (state.riskParamsWord >> 112) << 112 | (lastExposureAsset + amount);
        }

        // And: No other field and no other slot changes.
        assertEq(uint256(vm.load(address(assetModule), slot)), stored);
        assertEq(vm.load(address(assetModule), state.otherSlot), state.otherWord);
    }

    function prove_processIndirectDeposit_PassesOnlyBelowMaxExposureAndAddsTheDelta(
        AssetState memory state,
        RateAnswer memory answer,
        address caller,
        uint256 exposureUpperAssetToAsset,
        int256 deltaExposureUpperAssetToAsset
    ) public {
        // Given: Any state of an asset, and any answer of the registry for its sequence.
        (bytes32 slot,) = setAssetState(state);
        vm.assume(state.otherSlot != slot);
        setRateAnswer(state.oracleSequence, answer);

        // When: The caller processes an indirect deposit.
        vm.prank(caller);
        (bool success, bytes memory result) = address(assetModule)
            .call(
                abi.encodeCall(
                    PrimaryAM.processIndirectDeposit,
                    (
                        state.creditor,
                        state.asset,
                        state.assetId,
                        exposureUpperAssetToAsset,
                        deltaExposureUpperAssetToAsset
                    )
                )
            );

        // Then: It reverts at its first failing check.
        uint256 exposureAsset = state.riskParamsWord % 2 ** 112;
        unchecked {
            uint256 decrease = 0 - uint256(deltaExposureUpperAssetToAsset);
            if (deltaExposureUpperAssetToAsset >= 0) exposureAsset += uint256(deltaExposureUpperAssetToAsset);
            else exposureAsset = exposureAsset > decrease ? exposureAsset - decrease : 0;
        }
        (uint256 high, uint256 low) = fullMul(exposureUpperAssetToAsset, answer.rate);
        uint256 stored = state.riskParamsWord;
        if (caller != REGISTRY) {
            assertFalse(success);
            assertEq(keccak256(result), keccak256(abi.encodeWithSelector(AssetModule.OnlyRegistry.selector)));
        } else if (exposureAsset >= (state.riskParamsWord >> 112) % 2 ** 112) {
            assertFalse(success);
            assertEq(keccak256(result), keccak256(abi.encodeWithSelector(AssetModule.ExposureNotInLimits.selector)));
        } else if (answer.reverts) {
            assertFalse(success);
            assertEq(keccak256(result), keccak256(abi.encode(answer.reason)));
        } else if (state.unitWord % 2 ** 64 == 0 || high != 0) {
            assertFalse(success);
            assertEq(keccak256(result), keccak256(bytes("")));
        } else {
            // And: Else it counts one call, returns the value and adds the delta, down to zero.
            assertTrue(success);
            assertEq(keccak256(result), keccak256(abi.encode(1, low / (state.unitWord % 2 ** 64))));
            stored = (state.riskParamsWord >> 112) << 112 | exposureAsset;
        }

        // And: No other field and no other slot changes.
        assertEq(uint256(vm.load(address(assetModule), slot)), stored);
        assertEq(vm.load(address(assetModule), state.otherSlot), state.otherWord);
    }

    function prove_processDirectWithdrawal_NeverRevertsAndSubtractsTheAmountDownToZero(
        AssetState memory state,
        address caller,
        uint256 amount
    ) public {
        // Given: Any state of an asset.
        (bytes32 slot,) = setAssetState(state);
        vm.assume(state.otherSlot != slot);
        uint256 lastExposureAsset = state.riskParamsWord % 2 ** 112;

        // When: The caller processes a direct withdrawal.
        vm.prank(caller);
        (bool success, bytes memory result) = address(assetModule)
            .call(
                abi.encodeCall(PrimaryAM.processDirectWithdrawal, (state.creditor, state.asset, state.assetId, amount))
            );

        // Then: Only the registry can call it, and it reverts for no other reason.
        assertEq(success, caller == REGISTRY);
        assertEq(result, success ? bytes("") : abi.encodeWithSelector(AssetModule.OnlyRegistry.selector));

        // And: The exposure falls by the amount, down to zero. Nothing else changes.
        uint256 stored =
            (state.riskParamsWord >> 112) << 112 | (lastExposureAsset > amount ? lastExposureAsset - amount : 0);
        assertEq(uint256(vm.load(address(assetModule), slot)), success ? stored : state.riskParamsWord);
        assertEq(vm.load(address(assetModule), state.otherSlot), state.otherWord);
    }

    function prove_processIndirectWithdrawal_IsNotBlockedByMaxExposureAndAddsTheDelta(
        AssetState memory state,
        RateAnswer memory answer,
        address caller,
        uint256 exposureUpperAssetToAsset,
        int256 deltaExposureUpperAssetToAsset
    ) public {
        // Given: Any state of an asset, and any answer of the registry for its sequence.
        (bytes32 slot,) = setAssetState(state);
        vm.assume(state.otherSlot != slot);
        setRateAnswer(state.oracleSequence, answer);

        // When: The caller processes an indirect withdrawal.
        vm.prank(caller);
        (bool success, bytes memory result) = address(assetModule)
            .call(
                abi.encodeCall(
                    PrimaryAM.processIndirectWithdrawal,
                    (
                        state.creditor,
                        state.asset,
                        state.assetId,
                        exposureUpperAssetToAsset,
                        deltaExposureUpperAssetToAsset
                    )
                )
            );

        // Then: It reverts at its first failing check, and none reads the maximum exposure.
        uint256 exposureAsset = state.riskParamsWord % 2 ** 112;
        unchecked {
            uint256 decrease = 0 - uint256(deltaExposureUpperAssetToAsset);
            if (deltaExposureUpperAssetToAsset >= 0) exposureAsset += uint256(deltaExposureUpperAssetToAsset);
            else exposureAsset = exposureAsset > decrease ? exposureAsset - decrease : 0;
        }
        (uint256 high, uint256 low) = fullMul(exposureUpperAssetToAsset, answer.rate);
        uint256 stored = state.riskParamsWord;
        if (caller != REGISTRY) {
            assertFalse(success);
            assertEq(keccak256(result), keccak256(abi.encodeWithSelector(AssetModule.OnlyRegistry.selector)));
        } else if (exposureAsset > type(uint112).max) {
            assertFalse(success);
            assertEq(keccak256(result), keccak256(abi.encodeWithSelector(AssetModule.Overflow.selector)));
        } else if (answer.reverts) {
            assertFalse(success);
            assertEq(keccak256(result), keccak256(abi.encode(answer.reason)));
        } else if (state.unitWord % 2 ** 64 == 0 || high != 0) {
            assertFalse(success);
            assertEq(keccak256(result), keccak256(bytes("")));
        } else {
            // And: Else it returns the value and moves the exposure by the delta, down to zero.
            assertTrue(success);
            assertEq(keccak256(result), keccak256(abi.encode(low / (state.unitWord % 2 ** 64))));
            stored = (state.riskParamsWord >> 112) << 112 | exposureAsset;
        }

        // And: No other field and no other slot changes.
        assertEq(uint256(vm.load(address(assetModule), slot)), stored);
        assertEq(vm.load(address(assetModule), state.otherSlot), state.otherWord);
    }
}
