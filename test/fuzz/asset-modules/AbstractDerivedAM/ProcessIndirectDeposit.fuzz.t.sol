/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { AbstractDerivedAM_Fuzz_Test } from "./_AbstractDerivedAM.fuzz.t.sol";
import { AssetModule } from "../../../../src/asset-modules/abstracts/AbstractAM.sol";

/**
 * @notice Fuzz tests for the function "processIndirectDeposit" of contract "AbstractDerivedAM".
 */
// forge-lint: disable-next-item(mixed-case-variable,unsafe-typecast)
contract ProcessIndirectDeposit_AbstractDerivedAM_Fuzz_Test is AbstractDerivedAM_Fuzz_Test {
    /* ///////////////////////////////////////////////////////////////
                              SETUP
    /////////////////////////////////////////////////////////////// */

    function setUp() public override {
        AbstractDerivedAM_Fuzz_Test.setUp();
    }

    /*//////////////////////////////////////////////////////////////
                              TESTS
    //////////////////////////////////////////////////////////////*/
    function testFuzz_Revert_processIndirectDeposit_NonRegistry(
        address unprivilegedAddress_,
        address creditor,
        address asset,
        uint256 id,
        uint256 exposureUpperAssetToAsset,
        int256 deltaExposureUpperAssetToAsset
    ) public {
        vm.assume(unprivilegedAddress_ != address(registry));

        vm.startPrank(unprivilegedAddress_);
        vm.expectRevert(AssetModule.OnlyRegistry.selector);
        derivedAM.processIndirectDeposit(creditor, asset, id, exposureUpperAssetToAsset, deltaExposureUpperAssetToAsset);
        vm.stopPrank();
    }

    function testFuzz_Success_processIndirectDeposit_ZeroExposureAsset(
        DerivedAMProtocolState memory protocolState,
        DerivedAMAssetState memory assetState,
        UnderlyingAssetModuleState memory underlyingPMState,
        uint256 exposureUpperAssetToAsset,
        uint256 deltaExposureUpperAssetToAsset
    ) public {
        // Given: exposureAsset is zero Underflow on exposureAsset (test-case).
        deltaExposureUpperAssetToAsset =
            bound(deltaExposureUpperAssetToAsset, assetState.exposureAssetLast, uint256(type(int256).max));
        int256 deltaExposureUpperAssetToAsset_ = -int256(deltaExposureUpperAssetToAsset);

        // And: Deposit does not revert.
        (protocolState, assetState, underlyingPMState, exposureUpperAssetToAsset, deltaExposureUpperAssetToAsset_) =
            givenNonRevertingDeposit(
                protocolState, assetState, underlyingPMState, exposureUpperAssetToAsset, deltaExposureUpperAssetToAsset_
            );

        // And: State is persisted.
        setDerivedAMProtocolState(protocolState, assetState.creditor);
        setDerivedAMAssetState(assetState);
        setUnderlyingAssetModuleState(assetState, underlyingPMState);

        // When: "Registry" calls "processDirectDeposit".
        vm.prank(address(registry));
        (uint256 recursiveCalls, uint256 usdExposureUpperAssetToAsset) = derivedAM.processIndirectDeposit(
            assetState.creditor,
            assetState.asset,
            assetState.assetId,
            exposureUpperAssetToAsset,
            deltaExposureUpperAssetToAsset_
        );

        // Then: recursiveCalls is correct.
        assertEq(recursiveCalls, 2);

        // And: Correct "usdExposureUpperAssetToAsset" is returned.
        assertEq(usdExposureUpperAssetToAsset, 0);
    }

    function testFuzz_Success_processIndirectDeposit_ZeroUsdValueExposureAsset(
        DerivedAMProtocolState memory protocolState,
        DerivedAMAssetState memory assetState,
        UnderlyingAssetModuleState memory underlyingPMState,
        uint256 exposureUpperAssetToAsset,
        int256 deltaExposureUpperAssetToAsset
    ) public {
        // Given: "usdExposureAsset" is 0 (test-case).
        underlyingPMState.rateInUsd = 0;

        // And: Deposit does not revert.
        (protocolState, assetState, underlyingPMState, exposureUpperAssetToAsset, deltaExposureUpperAssetToAsset) =
            givenNonRevertingDeposit(
                protocolState, assetState, underlyingPMState, exposureUpperAssetToAsset, deltaExposureUpperAssetToAsset
            );

        // And: State is persisted.
        setDerivedAMProtocolState(protocolState, assetState.creditor);
        setDerivedAMAssetState(assetState);
        setUnderlyingAssetModuleState(assetState, underlyingPMState);

        // When: "Registry" calls "processIndirectDeposit".
        vm.prank(address(registry));
        (uint256 recursiveCalls, uint256 usdExposureUpperAssetToAsset) = derivedAM.processIndirectDeposit(
            assetState.creditor,
            assetState.asset,
            assetState.assetId,
            exposureUpperAssetToAsset,
            deltaExposureUpperAssetToAsset
        );

        // Then: recursiveCalls is correct.
        assertEq(recursiveCalls, 2);

        // Correct "usdExposureUpperAssetToAsset" is returned.
        assertEq(usdExposureUpperAssetToAsset, 0);
    }

    function testFuzz_Success_processIndirectDeposit_NonZeroValues(
        DerivedAMProtocolState memory protocolState,
        DerivedAMAssetState memory assetState,
        UnderlyingAssetModuleState memory underlyingPMState,
        uint256 exposureUpperAssetToAsset,
        int256 deltaExposureUpperAssetToAsset
    ) public {
        // Given: Deposit does not revert.
        (protocolState, assetState, underlyingPMState, exposureUpperAssetToAsset, deltaExposureUpperAssetToAsset) =
            givenNonRevertingDeposit(
                protocolState, assetState, underlyingPMState, exposureUpperAssetToAsset, deltaExposureUpperAssetToAsset
            );

        // And: "usdExposureToUnderlyingAsset" is not zero (test-case).
        uint256 usdValue = usdExposureToUnderlyingAsset(assetState, underlyingPMState);
        vm.assume(usdValue > 0);

        // And: exposureAsset is not zero (test-case).
        uint256 exposureAsset;
        if (deltaExposureUpperAssetToAsset > 0) {
            exposureAsset = assetState.exposureAssetLast + uint256(deltaExposureUpperAssetToAsset);
            vm.assume(exposureAsset != 0);
        } else {
            vm.assume(uint256(-deltaExposureUpperAssetToAsset) < assetState.exposureAssetLast);
            exposureAsset = uint256(assetState.exposureAssetLast) - uint256(-deltaExposureUpperAssetToAsset);
        }

        // And: State is persisted.
        setDerivedAMProtocolState(protocolState, assetState.creditor);
        setDerivedAMAssetState(assetState);
        setUnderlyingAssetModuleState(assetState, underlyingPMState);

        // When: "Registry" calls "processIndirectDeposit".
        vm.prank(address(registry));
        (uint256 recursiveCalls, uint256 usdExposureUpperAssetToAsset) = derivedAM.processIndirectDeposit(
            assetState.creditor,
            assetState.asset,
            assetState.assetId,
            exposureUpperAssetToAsset,
            deltaExposureUpperAssetToAsset
        );

        // Then: recursiveCalls is correct.
        assertEq(recursiveCalls, 2);

        // And: Correct "usdExposureUpperAssetToAsset" is returned.
        uint256 usdExposureUpperAssetToAssetExpected = usdValue * exposureUpperAssetToAsset / exposureAsset;
        assertEq(usdExposureUpperAssetToAsset, usdExposureUpperAssetToAssetExpected);
    }

    function testFuzz_Success_processIndirectDeposit_TwoUnderlyingAssets(
        address creditor,
        address asset,
        uint256 assetId,
        address[2] memory underlyingAssets,
        uint256[2] memory amounts,
        uint256[2] memory ratesInUsd,
        uint256 exposureAsset
    ) public {
        // Given: Two distinct underlying assets.
        vm.assume(underlyingAssets[0] != underlyingAssets[1]);

        // And: The USD value of both underlying assets together is below its maximum.
        for (uint256 i; i < 2; ++i) {
            amounts[i] = bound(amounts[i], 1, type(uint64).max);
            ratesInUsd[i] = bound(ratesInUsd[i], 0, uint256((type(uint112).max - 1) / 2) / amounts[i]);
        }

        // And: State is persisted.
        assetId = bound(assetId, 0, type(uint96).max);
        setTwoUnderlyingAssets(creditor, asset, assetId, underlyingAssets, amounts, ratesInUsd);

        // When: "Registry" calls "processIndirectDeposit".
        exposureAsset = bound(exposureAsset, 1, type(uint112).max);
        vm.prank(address(registry));
        (uint256 recursiveCalls, uint256 usdExposureUpperAssetToAsset) =
            derivedAM.processIndirectDeposit(creditor, asset, assetId, exposureAsset, int256(exposureAsset));

        // Then: Each underlying asset adds one call.
        assertEq(recursiveCalls, 3);

        // And: The USD exposure is the sum over both underlying assets.
        uint256 usdExposureExpected = amounts[0] * ratesInUsd[0] + amounts[1] * ratesInUsd[1];
        assertEq(usdExposureUpperAssetToAsset, usdExposureExpected);
        (, uint256 lastUsdExposureAsset) =
            derivedAM.getAssetExposureLast(creditor, derivedAM.getKeyFromAsset(asset, assetId));
        assertEq(lastUsdExposureAsset, usdExposureExpected);
    }
}
