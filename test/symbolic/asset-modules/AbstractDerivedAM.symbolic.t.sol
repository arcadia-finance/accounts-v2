/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { AssetModule } from "../../../src/asset-modules/abstracts/AbstractAM.sol";
import { AssetValueAndRiskFactors } from "../../../src/libraries/AssetValuationLib.sol";
import { DerivedAM } from "../../../src/asset-modules/abstracts/AbstractDerivedAM.sol";
import { DerivedAMHarness } from "./DerivedAMHarness.sol";
import { IRegistry } from "../../../src/asset-modules/interfaces/IRegistry.sol";
import { IUnderlyingAssets } from "./interfaces/IUnderlyingAssets.sol";
import { RegistryMock } from "./RegistryMock.sol";
import { stdError } from "../../../lib/forge-std/src/StdError.sol";
import { Symbolic_Test } from "../Symbolic.t.sol";

/**
 * @notice Symbolic tests for the abstract contract "DerivedAM".
 */
// forge-lint: disable-next-item(unsafe-typecast)
contract AbstractDerivedAM_Symbolic_Test is Symbolic_Test {
    /* //////////////////////////////////////////////////////////////
                                CONSTANTS
    ////////////////////////////////////////////////////////////// */

    uint256 internal constant LAST_EXPOSURE_ASSET_TO_UNDERLYING_ASSET_SLOT = 4;
    uint256 internal constant LAST_EXPOSURES_ASSET_SLOT = 3;
    uint256 internal constant RISK_PARAMS_SLOT = 2;
    address internal constant UNDERLYING_ASSETS = address(0xA55E7);

    /* //////////////////////////////////////////////////////////////
                                 STRUCTS
    ////////////////////////////////////////////////////////////// */

    struct ProcessState {
        uint256 exposuresWord;
        uint256 underlyingCalls;
        uint256 usdExposureAsset;
        bytes32 reason;
        bool reverts;
        address creditor;
        address asset;
        uint256 assetId;
    }

    struct Sync {
        bool passes;
        bytes32 reason;
        uint256 recursiveCalls;
        uint256 riskParamsWord;
        uint256 usdExposureAsset;
        uint256 usdExposureProtocol;
    }

    struct AssetState {
        uint256 length;
        bytes32[3] underlyingAssetKeys;
        uint256[3] amounts;
        uint256[3] lastAmounts;
        RegistryMock.Answer[3] answers;
        uint256 exposuresWord;
        uint256 riskParamsWord;
        address creditor;
        address asset;
        uint256 assetId;
    }

    /* //////////////////////////////////////////////////////////////
                             TEST CONTRACTS
    ////////////////////////////////////////////////////////////// */

    DerivedAMHarness internal assetModule;
    DerivedAMHarness internal assetModuleWithAnswers;
    RegistryMock internal registry;

    /* //////////////////////////////////////////////////////////////
                                  SETUP
    ////////////////////////////////////////////////////////////// */

    function setUp() public {
        registry = new RegistryMock();
        assetModule = new DerivedAMHarness(address(this), address(registry), 1, UNDERLYING_ASSETS, false);
        assetModuleWithAnswers = new DerivedAMHarness(address(this), address(registry), 1, UNDERLYING_ASSETS, true);
    }

    /* //////////////////////////////////////////////////////////////
                              HELPER FUNCTIONS
    ////////////////////////////////////////////////////////////// */

    function assetKeyOf(AssetState memory state) internal pure returns (bytes32 assetKey) {
        assetKey = bytes32((state.assetId << 160) | uint160(state.asset));
    }

    function exposuresSlotOf(AssetState memory state) internal pure returns (bytes32 slot) {
        slot = keccak256(
            abi.encode(assetKeyOf(state), keccak256(abi.encode(state.creditor, LAST_EXPOSURES_ASSET_SLOT)))
        );
    }

    function riskParamsSlotOf(AssetState memory state) internal pure returns (bytes32 slot) {
        slot = keccak256(abi.encode(state.creditor, RISK_PARAMS_SLOT));
    }

    function underlyingSlotOf(AssetState memory state, uint256 index) internal pure returns (bytes32 slot) {
        slot = keccak256(abi.encode(state.creditor, LAST_EXPOSURE_ASSET_TO_UNDERLYING_ASSET_SLOT));
        slot = keccak256(abi.encode(index, keccak256(abi.encode(assetKeyOf(state), slot))));
    }

    function setAssetState(AssetState memory state, uint256 exposureAsset) internal {
        // Stages any stored words, any underlying assets and any answers of the registry.
        vm.assume(state.length <= 3);
        uint256 length;
        while (length < state.length) ++length;
        state.length = length;

        bytes32[] memory underlyingAssetKeys = new bytes32[](length);
        uint256[] memory amounts = new uint256[](length);
        registry.setSlot(riskParamsSlotOf(state));
        for (uint256 i; i < length; ++i) {
            underlyingAssetKeys[i] = state.underlyingAssetKeys[i];
            amounts[i] = state.amounts[i];
            registry.addAnswer(state.answers[i]);
            vm.store(address(assetModule), underlyingSlotOf(state, i), bytes32(state.lastAmounts[i]));
        }
        vm.store(address(assetModule), exposuresSlotOf(state), bytes32(state.exposuresWord));
        vm.store(address(assetModule), riskParamsSlotOf(state), bytes32(state.riskParamsWord));

        vm.mockCall(
            UNDERLYING_ASSETS,
            abi.encodeCall(IUnderlyingAssets.getUnderlyingAssets, (assetKeyOf(state))),
            abi.encode(underlyingAssetKeys)
        );
        vm.mockCall(
            UNDERLYING_ASSETS,
            abi.encodeCall(
                IUnderlyingAssets.getUnderlyingAssetsAmounts,
                (state.creditor, assetKeyOf(state), exposureAsset, underlyingAssetKeys)
            ),
            abi.encode(amounts, new AssetValueAndRiskFactors[](0))
        );
    }

    function getExpectedSync(AssetState memory state) internal pure returns (Sync memory sync) {
        // The first failing check of the underlying assets, and the USD exposures without one.
        sync.passes = true;
        sync.riskParamsWord = state.riskParamsWord;
        unchecked {
            for (uint256 i; i < state.length && sync.passes; ++i) {
                int256 delta = int256(state.amounts[i]) - int256(state.lastAmounts[i]);
                sync.usdExposureAsset += state.answers[i].usdExposure;
                sync.recursiveCalls += state.answers[i].recursiveCalls;
                sync.riskParamsWord = uint256(state.answers[i].word);
                if (int256(state.lastAmounts[i]) >= 0
                        ? delta > int256(state.amounts[i])
                        : delta < int256(state.amounts[i])) {
                    (sync.passes, sync.reason) = (false, keccak256(stdError.arithmeticError));
                } else if (state.answers[i].reverts) {
                    (sync.passes, sync.reason) = (false, keccak256(abi.encode(state.answers[i].word)));
                } else if (sync.usdExposureAsset < state.answers[i].usdExposure) {
                    (sync.passes, sync.reason) = (false, keccak256(stdError.arithmeticError));
                }
            }
            sync.usdExposureProtocol = sync.riskParamsWord % 2 ** 112;
            uint256 lastUsdExposureAsset = (state.exposuresWord >> 112) % 2 ** 112;
            if (sync.usdExposureAsset >= lastUsdExposureAsset) {
                sync.usdExposureProtocol += sync.usdExposureAsset - lastUsdExposureAsset;
            } else if (sync.usdExposureProtocol > lastUsdExposureAsset - sync.usdExposureAsset) {
                sync.usdExposureProtocol -= lastUsdExposureAsset - sync.usdExposureAsset;
            } else {
                sync.usdExposureProtocol = 0;
            }
        }
    }

    function assertSync(AssetState memory state, Sync memory sync, bytes4 selector) internal view {
        assertEq(registry.callsLength(), state.length);
        for (uint256 i; i < state.length; ++i) {
            assertEq(
                registry.calls(i),
                keccak256(
                    abi.encodeWithSelector(
                        selector,
                        state.creditor,
                        address(uint160(uint256(state.underlyingAssetKeys[i]))),
                        uint256(state.underlyingAssetKeys[i]) >> 160,
                        state.amounts[i],
                        int256(state.amounts[i]) - int256(state.lastAmounts[i])
                    )
                )
            );
            assertEq(vm.load(address(assetModule), underlyingSlotOf(state, i)), bytes32(state.amounts[i]));
        }
        assertEq(
            uint256(vm.load(address(assetModule), exposuresSlotOf(state))),
            (state.exposuresWord >> 224) << 224 | (sync.usdExposureAsset % 2 ** 112) << 112
                | state.exposuresWord % 2 ** 112
        );
        assertEq(
            uint256(vm.load(address(assetModule), riskParamsSlotOf(state))),
            (sync.riskParamsWord >> 112) << 112 | sync.usdExposureProtocol
        );
    }

    /* //////////////////////////////////////////////////////////////
                                  TESTS
    ////////////////////////////////////////////////////////////// */

    function prove_processDeposit_SyncsEveryExposureAndPassesOnlyBelowMaxUsdExposureProtocol(
        AssetState memory state,
        uint256 exposureAsset
    ) public {
        // Given: Any exposures, up to three underlying assets and any answers of the registry.
        setAssetState(state, exposureAsset);

        // When: Processing a deposit.
        (bool success, bytes memory result) = address(assetModule)
            .call(abi.encodeCall(DerivedAMHarness.processDeposit, (exposureAsset, state.creditor, assetKeyOf(state))));

        // Then: It reverts at its first failing check.
        Sync memory sync = getExpectedSync(state);
        if (sync.passes && sync.usdExposureProtocol >= (sync.riskParamsWord >> 112) % 2 ** 112) {
            (sync.passes, sync.reason) =
            (false, keccak256(abi.encodeWithSelector(AssetModule.ExposureNotInLimits.selector)));
        }
        assertEq(success, sync.passes);
        if (!success) {
            assertEq(keccak256(result), sync.reason);
            return;
        }

        // And: Else it returns the calls and the USD exposure of the underlying assets.
        assertEq(keccak256(result), keccak256(abi.encode(sync.recursiveCalls, sync.usdExposureAsset)));

        // And: The registry got every new exposure and its change, in order, and only the USD exposures are written.
        assertSync(state, sync, IRegistry.getUsdValueExposureToUnderlyingAssetAfterDeposit.selector);
    }

    function prove_processWithdrawal_SyncsEveryExposureAndIsNotBlockedByMaxUsdExposureProtocol(
        AssetState memory state,
        uint256 exposureAsset
    ) public {
        // Given: Any exposures, up to three underlying assets and any answers of the registry.
        setAssetState(state, exposureAsset);

        // When: Processing a withdrawal.
        (bool success, bytes memory result) = address(assetModule)
            .call(
                abi.encodeCall(DerivedAMHarness.processWithdrawal, (state.creditor, assetKeyOf(state), exposureAsset))
            );

        // Then: It reverts at its first failing check, and none reads the maximum USD exposure.
        Sync memory sync = getExpectedSync(state);
        if (sync.passes && sync.usdExposureProtocol > type(uint112).max) {
            (sync.passes, sync.reason) = (false, keccak256(""));
        }
        assertEq(success, sync.passes);
        if (!success) {
            assertEq(keccak256(result), sync.reason);
            return;
        }

        // And: Else it returns the USD exposure of the underlying assets.
        assertEq(keccak256(result), keccak256(abi.encode(sync.usdExposureAsset)));

        // And: The registry got every new exposure and its change, in order, and only the USD exposures are written.
        assertSync(state, sync, IRegistry.getUsdValueExposureToUnderlyingAssetAfterWithdrawal.selector);
    }

    function prove_constructor_SetsTheOwnerTheRegistryAndTheAssetType(
        address owner_,
        address registry_,
        uint256 assetType_
    ) public {
        // Given: Any owner, registry and asset type.
        // When: Deploying the asset module.
        DerivedAMHarness deployed = new DerivedAMHarness(owner_, registry_, assetType_, UNDERLYING_ASSETS, false);

        // Then: It has them.
        assertEq(deployed.owner(), owner_);
        assertEq(deployed.REGISTRY(), registry_);
        assertEq(deployed.ASSET_TYPE(), assetType_);
    }

    function prove_riskParams_lastExposuresAsset_ReadThePackedWords(AssetState memory state) public {
        // Given: Any stored exposures.
        setAssetState(state, 0);

        // When: Reading them.
        (uint256 lastUsdExposureProtocol, uint256 maxUsdExposureProtocol, uint256 riskFactor) =
            assetModule.riskParams(state.creditor);
        (uint256 lastExposureAsset, uint256 lastUsdExposureAsset) =
            assetModule.lastExposuresAsset(state.creditor, assetKeyOf(state));

        // Then: Every field is its own part of the word.
        assertEq(lastUsdExposureProtocol, state.riskParamsWord % 2 ** 112);
        assertEq(maxUsdExposureProtocol, (state.riskParamsWord >> 112) % 2 ** 112);
        assertEq(riskFactor, (state.riskParamsWord >> 224) % 2 ** 16);
        assertEq(lastExposureAsset, state.exposuresWord % 2 ** 112);
        assertEq(lastUsdExposureAsset, (state.exposuresWord >> 112) % 2 ** 112);
        for (uint256 i; i < state.length; ++i) {
            assertEq(
                assetModule.lastExposureAssetToUnderlyingAsset(state.creditor, assetKeyOf(state), i),
                state.lastAmounts[i]
            );
        }
    }

    function prove_setRiskParameters_StoresAFactorOfAtMostTenThousandAndLeavesTheExposure(
        address caller,
        address creditor,
        uint112 maxUsdExposureProtocol,
        uint16 riskFactor,
        uint256 riskParamsWord,
        bytes32 otherSlot,
        bytes32 otherWord
    ) public {
        // Given: Any risk parameters.
        bytes32 slot = keccak256(abi.encode(creditor, RISK_PARAMS_SLOT));
        vm.assume(otherSlot != slot);
        vm.store(address(assetModule), otherSlot, otherWord);
        vm.store(address(assetModule), slot, bytes32(riskParamsWord));

        // When: The caller sets the risk parameters of the protocol.
        vm.prank(caller);
        (bool success, bytes memory result) = address(assetModule)
            .call(abi.encodeCall(DerivedAM.setRiskParameters, (creditor, maxUsdExposureProtocol, riskFactor)));

        // Then: It reverts at its first failing check.
        uint256 stored = riskParamsWord;
        if (caller != address(registry)) {
            assertFalse(success);
            assertEq(result, abi.encodeWithSelector(AssetModule.OnlyRegistry.selector));
        } else if (riskFactor > 10_000) {
            assertFalse(success);
            assertEq(result, abi.encodeWithSelector(DerivedAM.RiskFactorNotInLimits.selector));
        } else {
            assertTrue(success);
            stored = (riskParamsWord >> 240) << 240 | uint256(riskFactor) << 224 | uint256(maxUsdExposureProtocol)
                << 112 | riskParamsWord % 2 ** 112;
        }

        // And: The USD exposure stays the same. No other slot changes.
        assertEq(uint256(vm.load(address(assetModule), slot)), stored);
        assertEq(vm.load(address(assetModule), otherSlot), otherWord);
    }

    function prove_getRateUnderlyingAssetsToUsd_AsksTheRegistryForTheValueOfOneEther(
        AssetState memory state,
        AssetValueAndRiskFactors[3] memory rates
    ) public {
        // Given: Up to three underlying assets, and any values of the registry for 1e18 of each.
        setAssetState(state, 0);
        bytes32[] memory underlyingAssetKeys = new bytes32[](state.length);
        address[] memory underlyingAssets = new address[](state.length);
        uint256[] memory underlyingAssetIds = new uint256[](state.length);
        uint256[] memory amounts = new uint256[](state.length);
        AssetValueAndRiskFactors[] memory answer = new AssetValueAndRiskFactors[](state.length);
        for (uint256 i; i < state.length; ++i) {
            underlyingAssetKeys[i] = state.underlyingAssetKeys[i];
            underlyingAssets[i] = address(uint160(uint256(state.underlyingAssetKeys[i])));
            underlyingAssetIds[i] = uint256(state.underlyingAssetKeys[i]) >> 160;
            amounts[i] = 1e18;
            answer[i] = rates[i];
        }
        vm.mockCall(
            address(registry),
            abi.encodeCall(
                IRegistry.getValuesInUsdRecursive, (state.creditor, underlyingAssets, underlyingAssetIds, amounts)
            ),
            abi.encode(answer)
        );

        // When: Getting the rates.
        (bool success, bytes memory result) = address(assetModule)
            .staticcall(
                abi.encodeCall(DerivedAMHarness.getRateUnderlyingAssetsToUsd, (state.creditor, underlyingAssetKeys))
            );

        // Then: They are those values.
        assertTrue(success);
        assertEq(keccak256(result), keccak256(abi.encode(answer)));
    }

    function prove_getValue_PricesTheUnderlyingAmountsAtTheRatesOfTheModuleOrElseOfTheRegistry(
        AssetState memory state,
        AssetValueAndRiskFactors[3] memory rates,
        AssetValueAndRiskFactors memory value,
        uint256 amount,
        bool moduleHasRates
    ) public {
        // Given: Up to three underlying amounts, with rates of the module or of the registry.
        setAssetState(state, 0);
        bytes32[] memory underlyingAssetKeys = new bytes32[](state.length);
        uint256[] memory amounts = new uint256[](state.length);
        AssetValueAndRiskFactors[] memory answer = new AssetValueAndRiskFactors[](state.length);
        for (uint256 i; i < state.length; ++i) {
            underlyingAssetKeys[i] = state.underlyingAssetKeys[i];
            amounts[i] = state.amounts[i];
            answer[i] = rates[i];
        }
        vm.assume(amount != 0);
        bytes memory amountsCall = abi.encodeCall(
            IUnderlyingAssets.getUnderlyingAssetsAmounts,
            (state.creditor, assetKeyOf(state), amount, underlyingAssetKeys)
        );
        if (moduleHasRates) {
            vm.mockCall(UNDERLYING_ASSETS, amountsCall, abi.encode(amounts, answer));
        } else {
            vm.mockCall(UNDERLYING_ASSETS, amountsCall, abi.encode(amounts, new AssetValueAndRiskFactors[](0)));
        }
        if (!moduleHasRates || state.length == 0) {
            address[] memory underlyingAssets = new address[](state.length);
            uint256[] memory underlyingAssetIds = new uint256[](state.length);
            uint256[] memory ethers = new uint256[](state.length);
            for (uint256 i; i < state.length; ++i) {
                underlyingAssets[i] = address(uint160(uint256(state.underlyingAssetKeys[i])));
                underlyingAssetIds[i] = uint256(state.underlyingAssetKeys[i]) >> 160;
                ethers[i] = 1e18;
            }
            vm.mockCall(
                address(registry),
                abi.encodeCall(
                    IRegistry.getValuesInUsdRecursive, (state.creditor, underlyingAssets, underlyingAssetIds, ethers)
                ),
                abi.encode(answer)
            );
        }
        vm.mockCall(
            UNDERLYING_ASSETS,
            abi.encodeCall(IUnderlyingAssets.calculateValueAndRiskFactors, (state.creditor, amounts, answer)),
            abi.encode(value)
        );

        // When: Getting the value.
        (bool success, bytes memory result) = address(assetModule)
            .staticcall(abi.encodeCall(DerivedAM.getValue, (state.creditor, state.asset, state.assetId, amount)));

        // Then: It is the value and the factors the module calculates from both.
        assertTrue(success);
        assertEq(keccak256(result), keccak256(abi.encode(value)));
    }

    function prove_getAndUpdateExposureAsset_AddsTheDeltaDownToZeroAndFitsUint112(
        address creditor,
        bytes32 assetKey,
        int256 deltaAsset,
        uint256 exposuresWord,
        bytes32 otherSlot,
        bytes32 otherWord
    ) public {
        // Given: Any stored exposures.
        bytes32 slot = keccak256(abi.encode(assetKey, keccak256(abi.encode(creditor, LAST_EXPOSURES_ASSET_SLOT))));
        vm.assume(otherSlot != slot);
        vm.store(address(assetModule), otherSlot, otherWord);
        vm.store(address(assetModule), slot, bytes32(exposuresWord));

        // When: Updating the exposure to the asset.
        (bool success, bytes memory result) = address(assetModule)
            .call(abi.encodeCall(DerivedAMHarness.getAndUpdateExposureAsset, (creditor, assetKey, deltaAsset)));

        // Then: It reverts for the lowest delta and for an exposure above uint112.
        uint256 exposureAsset = exposuresWord % 2 ** 112;
        unchecked {
            uint256 decrease = 0 - uint256(deltaAsset);
            if (deltaAsset >= 0) exposureAsset += uint256(deltaAsset);
            else exposureAsset = exposureAsset > decrease ? exposureAsset - decrease : 0;
        }
        uint256 stored = exposuresWord;
        if (deltaAsset == type(int256).min) {
            assertFalse(success);
            assertEq(result, stdError.arithmeticError);
        } else if (exposureAsset > type(uint112).max) {
            assertFalse(success);
            assertEq(result, bytes(""));
        } else {
            // And: Else it returns and stores the exposure plus the delta, down to zero.
            assertTrue(success);
            assertEq(abi.decode(result, (uint256)), exposureAsset);
            stored = (exposuresWord >> 112) << 112 | exposureAsset;
        }

        // And: No other field and no other slot changes.
        assertEq(uint256(vm.load(address(assetModule), slot)), stored);
        assertEq(vm.load(address(assetModule), otherSlot), otherWord);
    }

    function prove_processDeposit_processWithdrawal_WriteNoOtherSlot(
        AssetState memory state,
        uint256 exposureAsset,
        bool isDeposit,
        bytes32 otherSlot,
        bytes32 otherWord
    ) public {
        // Given: Any word in a slot without an exposure of the asset or a risk parameter.
        setAssetState(state, exposureAsset);
        vm.assume(otherSlot != exposuresSlotOf(state) && otherSlot != riskParamsSlotOf(state));
        for (uint256 i; i < state.length; ++i) {
            vm.assume(otherSlot != underlyingSlotOf(state, i));
        }
        vm.store(address(assetModule), otherSlot, otherWord);

        // When: Processing a deposit or a withdrawal.
        bytes32 assetKey = assetKeyOf(state);
        if (isDeposit) {
            try assetModule.processDeposit(exposureAsset, state.creditor, assetKey) { } catch { }
        } else {
            try assetModule.processWithdrawal(state.creditor, assetKey, exposureAsset) { } catch { }
        }

        // Then: The slot has the same word, whether it passes or reverts.
        assertEq(vm.load(address(assetModule), otherSlot), otherWord);
    }

    function prove_processDirectDeposit_ProcessesTheExposurePlusTheAmountAndCountsOneMoreCall(
        ProcessState memory state,
        address caller,
        uint256 amount
    ) public {
        // Given: Any stored exposures, and any result of _processDeposit for the new exposure.
        bytes32 assetKey = bytes32((state.assetId << 160) | uint160(state.asset));
        bytes32 slot = keccak256(abi.encode(assetKey, keccak256(abi.encode(state.creditor, LAST_EXPOSURES_ASSET_SLOT))));
        vm.store(address(assetModuleWithAnswers), slot, bytes32(state.exposuresWord));
        uint256 exposureAsset = state.exposuresWord % 2 ** 112;
        unchecked {
            uint256 decrease = 0 - amount;
            if (int256(amount) >= 0) exposureAsset += amount;
            else exposureAsset = exposureAsset > decrease ? exposureAsset - decrease : 0;
        }
        bytes memory processCall =
            abi.encodeCall(IUnderlyingAssets.processDeposit, (exposureAsset, state.creditor, assetKey));
        if (state.reverts) vm.mockCallRevert(UNDERLYING_ASSETS, processCall, abi.encode(state.reason));
        else vm.mockCall(UNDERLYING_ASSETS, processCall, abi.encode(state.underlyingCalls, state.usdExposureAsset));

        // When: The caller processes a direct deposit.
        vm.prank(caller);
        (bool success, bytes memory result) = address(assetModuleWithAnswers)
            .call(abi.encodeCall(DerivedAM.processDirectDeposit, (state.creditor, state.asset, state.assetId, amount)));

        // Then: It reverts at its first failing check.
        uint256 stored = state.exposuresWord;
        if (caller != address(registry)) {
            assertFalse(success);
            assertEq(result, abi.encodeWithSelector(AssetModule.OnlyRegistry.selector));
        } else if (amount == 2 ** 255) {
            assertFalse(success);
            assertEq(result, stdError.arithmeticError);
        } else if (exposureAsset > type(uint112).max) {
            assertFalse(success);
            assertEq(result, bytes(""));
        } else if (state.reverts) {
            assertFalse(success);
            assertEq(keccak256(result), keccak256(abi.encode(state.reason)));
        } else {
            // And: Else it stores the new exposure and returns the calls of _processDeposit plus one.
            assertTrue(success);
            unchecked {
                assertEq(abi.decode(result, (uint256)), state.underlyingCalls + 1);
            }
            stored = (state.exposuresWord >> 112) << 112 | exposureAsset;
        }
        assertEq(uint256(vm.load(address(assetModuleWithAnswers), slot)), stored);
    }

    function prove_processIndirectDeposit_ReturnsTheShareOfTheUpperAssetInTheUsdExposure(
        ProcessState memory state,
        address caller,
        uint256 exposureUpperAssetToAsset,
        int256 deltaExposureUpperAssetToAsset
    ) public {
        // Given: Any stored exposures, and any result of _processDeposit for the new exposure.
        bytes32 slot;
        uint256 exposureAsset = state.exposuresWord % 2 ** 112;
        unchecked {
            uint256 decrease = 0 - uint256(deltaExposureUpperAssetToAsset);
            if (deltaExposureUpperAssetToAsset >= 0) exposureAsset += uint256(deltaExposureUpperAssetToAsset);
            else exposureAsset = exposureAsset > decrease ? exposureAsset - decrease : 0;
        }
        {
            bytes32 assetKey = bytes32((state.assetId << 160) | uint160(state.asset));
            slot = keccak256(abi.encode(assetKey, keccak256(abi.encode(state.creditor, LAST_EXPOSURES_ASSET_SLOT))));
            vm.store(address(assetModuleWithAnswers), slot, bytes32(state.exposuresWord));
            bytes memory processCall =
                abi.encodeCall(IUnderlyingAssets.processDeposit, (exposureAsset, state.creditor, assetKey));
            if (state.reverts) {
                vm.mockCallRevert(UNDERLYING_ASSETS, processCall, abi.encode(state.reason));
            } else {
                vm.mockCall(UNDERLYING_ASSETS, processCall, abi.encode(state.underlyingCalls, state.usdExposureAsset));
            }
        }

        // When: The caller processes an indirect deposit.
        vm.prank(caller);
        (bool success, bytes memory result) = address(assetModuleWithAnswers)
            .call(
                abi.encodeCall(
                    DerivedAM.processIndirectDeposit,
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
        (uint256 high, uint256 low) = fullMul(state.usdExposureAsset, exposureUpperAssetToAsset);
        uint256 stored = state.exposuresWord;
        if (caller != address(registry)) {
            assertFalse(success);
            assertEq(result, abi.encodeWithSelector(AssetModule.OnlyRegistry.selector));
        } else if (deltaExposureUpperAssetToAsset == type(int256).min) {
            assertFalse(success);
            assertEq(result, stdError.arithmeticError);
        } else if (exposureAsset > type(uint112).max) {
            assertFalse(success);
            assertEq(result, bytes(""));
        } else if (state.reverts) {
            assertFalse(success);
            assertEq(keccak256(result), keccak256(abi.encode(state.reason)));
        } else if (exposureAsset != 0 && high != 0) {
            assertFalse(success);
            assertEq(result, bytes(""));
        } else {
            // And: Else it stores the new exposure and returns the calls of _processDeposit plus one.
            assertTrue(success);
            (uint256 recursiveCalls, uint256 usdExposureUpperAssetToAsset) = abi.decode(result, (uint256, uint256));
            unchecked {
                assertEq(recursiveCalls, state.underlyingCalls + 1);
            }
            stored = (state.exposuresWord >> 112) << 112 | exposureAsset;

            // And: The upper asset has its share of the USD exposure, and zero without exposure.
            assertEq(usdExposureUpperAssetToAsset, exposureAsset == 0 ? 0 : low / exposureAsset);
        }
        assertEq(uint256(vm.load(address(assetModuleWithAnswers), slot)), stored);
    }

    function prove_processDirectWithdrawal_ProcessesTheExposureLessTheAmount(
        ProcessState memory state,
        address caller,
        uint256 amount
    ) public {
        // Given: Any stored exposures, and any result of _processWithdrawal for the new exposure.
        bytes32 assetKey = bytes32((state.assetId << 160) | uint160(state.asset));
        bytes32 slot = keccak256(abi.encode(assetKey, keccak256(abi.encode(state.creditor, LAST_EXPOSURES_ASSET_SLOT))));
        vm.store(address(assetModuleWithAnswers), slot, bytes32(state.exposuresWord));
        uint256 exposureAsset = state.exposuresWord % 2 ** 112;
        unchecked {
            if (int256(amount) < 0) exposureAsset += 0 - amount;
            else exposureAsset = exposureAsset > amount ? exposureAsset - amount : 0;
        }
        bytes memory processCall =
            abi.encodeCall(IUnderlyingAssets.processWithdrawal, (state.creditor, assetKey, exposureAsset));
        if (state.reverts) vm.mockCallRevert(UNDERLYING_ASSETS, processCall, abi.encode(state.reason));
        else vm.mockCall(UNDERLYING_ASSETS, processCall, abi.encode(state.usdExposureAsset));

        // When: The caller processes a direct withdrawal.
        vm.prank(caller);
        (bool success, bytes memory result) = address(assetModuleWithAnswers)
            .call(
                abi.encodeCall(DerivedAM.processDirectWithdrawal, (state.creditor, state.asset, state.assetId, amount))
            );

        // Then: It reverts at its first failing check.
        uint256 stored = state.exposuresWord;
        if (caller != address(registry)) {
            assertFalse(success);
            assertEq(result, abi.encodeWithSelector(AssetModule.OnlyRegistry.selector));
        } else if (amount == 2 ** 255) {
            assertFalse(success);
            assertEq(result, stdError.arithmeticError);
        } else if (exposureAsset > type(uint112).max) {
            assertFalse(success);
            assertEq(result, bytes(""));
        } else if (state.reverts) {
            assertFalse(success);
            assertEq(keccak256(result), keccak256(abi.encode(state.reason)));
        } else {
            // And: Else it stores the new exposure.
            assertTrue(success);
            stored = (state.exposuresWord >> 112) << 112 | exposureAsset;
        }
        assertEq(uint256(vm.load(address(assetModuleWithAnswers), slot)), stored);
    }

    function prove_processIndirectWithdrawal_ReturnsTheShareOfTheUpperAssetInTheUsdExposure(
        ProcessState memory state,
        address caller,
        uint256 exposureUpperAssetToAsset,
        int256 deltaExposureUpperAssetToAsset
    ) public {
        // Given: Any stored exposures, and any result of _processWithdrawal for the new exposure.
        bytes32 assetKey = bytes32((state.assetId << 160) | uint160(state.asset));
        bytes32 slot = keccak256(abi.encode(assetKey, keccak256(abi.encode(state.creditor, LAST_EXPOSURES_ASSET_SLOT))));
        vm.store(address(assetModuleWithAnswers), slot, bytes32(state.exposuresWord));
        uint256 exposureAsset = state.exposuresWord % 2 ** 112;
        unchecked {
            uint256 decrease = 0 - uint256(deltaExposureUpperAssetToAsset);
            if (deltaExposureUpperAssetToAsset >= 0) exposureAsset += uint256(deltaExposureUpperAssetToAsset);
            else exposureAsset = exposureAsset > decrease ? exposureAsset - decrease : 0;
        }
        bytes memory processCall =
            abi.encodeCall(IUnderlyingAssets.processWithdrawal, (state.creditor, assetKey, exposureAsset));
        if (state.reverts) vm.mockCallRevert(UNDERLYING_ASSETS, processCall, abi.encode(state.reason));
        else vm.mockCall(UNDERLYING_ASSETS, processCall, abi.encode(state.usdExposureAsset));

        // When: The caller processes an indirect withdrawal.
        vm.prank(caller);
        (bool success, bytes memory result) = address(assetModuleWithAnswers)
            .call(
                abi.encodeCall(
                    DerivedAM.processIndirectWithdrawal,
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
        (uint256 high, uint256 low) = fullMul(state.usdExposureAsset, exposureUpperAssetToAsset);
        uint256 stored = state.exposuresWord;
        if (caller != address(registry)) {
            assertFalse(success);
            assertEq(result, abi.encodeWithSelector(AssetModule.OnlyRegistry.selector));
        } else if (deltaExposureUpperAssetToAsset == type(int256).min) {
            assertFalse(success);
            assertEq(result, stdError.arithmeticError);
        } else if (exposureAsset > type(uint112).max) {
            assertFalse(success);
            assertEq(result, bytes(""));
        } else if (state.reverts) {
            assertFalse(success);
            assertEq(keccak256(result), keccak256(abi.encode(state.reason)));
        } else if (exposureAsset != 0 && high != 0) {
            assertFalse(success);
            assertEq(result, bytes(""));
        } else {
            // And: Else it stores the new exposure.
            assertTrue(success);
            stored = (state.exposuresWord >> 112) << 112 | exposureAsset;

            // And: The upper asset has its share of the USD exposure, and zero without exposure.
            assertEq(abi.decode(result, (uint256)), exposureAsset == 0 ? 0 : low / exposureAsset);
        }
        assertEq(uint256(vm.load(address(assetModuleWithAnswers), slot)), stored);
    }

    function prove_processDirectWithdrawal_OfTheWholeExposureLeavesNoExposure(AssetState memory state, uint256 amount)
        public
    {
        // Given: Any stored exposures, and no underlying amounts or USD exposure without exposure.
        for (uint256 i; i < 3; ++i) {
            state.amounts[i] = 0;
            state.answers[i].usdExposure = 0;
            state.answers[i].reverts = false;
            vm.assume(state.lastAmounts[i] < 2 ** 255);
        }
        setAssetState(state, 0);
        vm.assume(amount >= state.exposuresWord % 2 ** 112 && amount < 2 ** 255);

        // When: The registry processes a direct withdrawal of the whole exposure.
        vm.prank(address(registry));
        (bool success,) = address(assetModule)
            .call(
                abi.encodeCall(DerivedAM.processDirectWithdrawal, (state.creditor, state.asset, state.assetId, amount))
            );

        // Then: It passes, and every exposure of the asset is zero.
        assertTrue(success);
        assertEq(uint256(vm.load(address(assetModule), exposuresSlotOf(state))) % 2 ** 224, 0);
        for (uint256 i; i < state.length; ++i) {
            assertEq(vm.load(address(assetModule), underlyingSlotOf(state, i)), 0);
        }
    }
}
