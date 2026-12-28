/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { AbstractDerivedAM_Fuzz_Test } from "./_AbstractDerivedAM.fuzz.t.sol";
import { AssetModule } from "../../../../src/asset-modules/abstracts/AbstractAM.sol";

/**
 * @notice Fuzz tests for the function "processDirectDeposit" of contract "AbstractDerivedAM".
 */
// forge-lint: disable-next-item(mixed-case-variable,unsafe-typecast)
contract ProcessDirectDeposit_AbstractDerivedAM_Fuzz_Test is AbstractDerivedAM_Fuzz_Test {
    /* ///////////////////////////////////////////////////////////////
                              SETUP
    /////////////////////////////////////////////////////////////// */

    function setUp() public override {
        AbstractDerivedAM_Fuzz_Test.setUp();
    }

    /*//////////////////////////////////////////////////////////////
                              TESTS
    //////////////////////////////////////////////////////////////*/
    function testFuzz_Revert_processDirectDeposit_NonRegistry(
        address unprivilegedAddress_,
        address creditor,
        address asset,
        uint256 id,
        uint128 amount
    ) public {
        vm.assume(unprivilegedAddress_ != address(registry));

        vm.startPrank(unprivilegedAddress_);
        vm.expectRevert(AssetModule.OnlyRegistry.selector);
        derivedAM.processDirectDeposit(creditor, asset, id, amount);
        vm.stopPrank();
    }

    function testFuzz_Success_processDirectDeposit(
        DerivedAMProtocolState memory protocolState,
        DerivedAMAssetState memory assetState,
        UnderlyingAssetModuleState memory underlyingPMState,
        int256 amount
    ) public {
        // And: No overflow on negation most negative int256 (this overflows).
        amount = bound(amount, type(int256).min + 1, type(int256).max);
        amount = amount >= 0 ? amount : -amount;

        // And: Deposit does not revert.
        (protocolState, assetState, underlyingPMState,, amount) =
            givenNonRevertingDeposit(protocolState, assetState, underlyingPMState, 0, amount);
        assert(amount >= 0);

        // And: State is persisted.
        setDerivedAMProtocolState(protocolState, assetState.creditor);
        setDerivedAMAssetState(assetState);
        setUnderlyingAssetModuleState(assetState, underlyingPMState);

        // When: "Registry" calls "processDirectDeposit".
        vm.prank(address(registry));
        uint256 recursiveCalls =
            derivedAM.processDirectDeposit(assetState.creditor, assetState.asset, assetState.assetId, uint256(amount));

        assertEq(recursiveCalls, 2);
    }

    function testFuzz_Success_processDirectDeposit_DerivedUnderlyingAsset(
        DerivedAMProtocolState memory protocolState,
        DerivedAMAssetState memory assetState,
        DerivedAMProtocolState memory underlyingProtocolState,
        DerivedAMAssetState memory underlyingAssetState,
        UnderlyingAssetModuleState memory underlyingPMState,
        uint256 amount
    ) public {
        // Given: The underlying asset is a derived asset with its own underlying asset.
        vm.assume(underlyingAssetState.asset != underlyingAssetState.underlyingAsset);
        (underlyingProtocolState, underlyingAssetState, underlyingPMState,,) =
            givenNonRevertingDeposit(underlyingProtocolState, underlyingAssetState, underlyingPMState, 0, 0);

        // And: The exposure to the underlying asset covers the last exposure of the asset to it.
        assetState.assetId = bound(assetState.assetId, 0, type(uint96).max);
        assetState.exposureAssetToUnderlyingAsset =
            bound(assetState.exposureAssetToUnderlyingAsset, 1, type(uint112).max);
        underlyingAssetState.exposureAssetLast = uint112(
            bound(
                underlyingAssetState.exposureAssetLast,
                assetState.lastExposureAssetToUnderlyingAsset,
                assetState.exposureAssetToUnderlyingAsset > assetState.lastExposureAssetToUnderlyingAsset
                    ? type(uint112).max
                        - (assetState.exposureAssetToUnderlyingAsset - assetState.lastExposureAssetToUnderlyingAsset)
                    : type(uint112).max
            )
        );
        uint256 underlyingExposureExpected = underlyingAssetState.exposureAssetLast
            + assetState.exposureAssetToUnderlyingAsset - assetState.lastExposureAssetToUnderlyingAsset;

        // And: The asset has its part of the USD exposure of the underlying asset.
        uint256 usdExposureExpected = usdExposureToUnderlyingAsset(underlyingAssetState, underlyingPMState)
            * assetState.exposureAssetToUnderlyingAsset / underlyingExposureExpected;

        // And: The USD exposure to the protocol is the sum over its assets.
        assetState.lastUsdExposureAsset = uint112(bound(assetState.lastUsdExposureAsset, 0, type(uint112).max - 1));
        uint256 usdExposureOtherAssets = bound(
            protocolState.lastUsdExposureProtocol,
            0,
            type(uint112).max - 1
                - (usdExposureExpected > assetState.lastUsdExposureAsset
                        ? usdExposureExpected
                        : assetState.lastUsdExposureAsset)
        );
        protocolState.lastUsdExposureProtocol = uint112(usdExposureOtherAssets + assetState.lastUsdExposureAsset);
        protocolState.maxUsdExposureProtocol = uint112(
            bound(
                protocolState.maxUsdExposureProtocol,
                usdExposureOtherAssets + usdExposureExpected + 1,
                type(uint112).max
            )
        );

        // And: State is persisted.
        setDerivedUnderlyingAsset(assetState, underlyingProtocolState, underlyingAssetState, underlyingPMState);
        setDerivedAMAssetState(assetState);
        setDerivedAMProtocolState(protocolState, assetState.creditor);

        // When: "Registry" calls "processDirectDeposit".
        amount = bound(amount, 0, type(uint112).max - assetState.exposureAssetLast);
        {
            vm.prank(address(registry));
            uint256 recursiveCalls =
                derivedAM.processDirectDeposit(assetState.creditor, assetState.asset, assetState.assetId, amount);

            // Then: Each asset module in the chain adds one call.
            assertEq(recursiveCalls, 3);
        }

        // And: The exposure to the underlying asset is updated.
        (uint256 exposure, uint256 usdExposure) = underlyingDerivedAM.getAssetExposureLast(
            assetState.creditor,
            underlyingDerivedAM.getKeyFromAsset(underlyingAssetState.asset, underlyingAssetState.assetId)
        );
        assertEq(exposure, underlyingExposureExpected);
        assertEq(usdExposure, usdExposureToUnderlyingAsset(underlyingAssetState, underlyingPMState));

        // And: The exposure to the asset is updated.
        (exposure, usdExposure) = derivedAM.getAssetExposureLast(
            assetState.creditor, derivedAM.getKeyFromAsset(assetState.asset, assetState.assetId)
        );
        assertEq(exposure, assetState.exposureAssetLast + amount);
        assertEq(usdExposure, usdExposureExpected);

        // And: The USD exposure to the protocol is updated.
        (uint112 lastUsdExposureProtocol,,) = derivedAM.riskParams(assetState.creditor);
        assertEq(lastUsdExposureProtocol, usdExposureOtherAssets + usdExposureExpected);
    }
}
