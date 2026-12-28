/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { AbstractDerivedAM_Fuzz_Test } from "./_AbstractDerivedAM.fuzz.t.sol";
import { AssetValuationLib } from "../../../../src/libraries/AssetValuationLib.sol";

/**
 * @notice Fuzz tests for the function "getValue" of contract "AbstractDerivedAM".
 */
// forge-lint: disable-next-item(divide-before-multiply,mixed-case-variable,unsafe-typecast)
contract GetValue_AbstractDerivedAM_Fuzz_Test is AbstractDerivedAM_Fuzz_Test {
    /* ///////////////////////////////////////////////////////////////
                              SETUP
    /////////////////////////////////////////////////////////////// */

    function setUp() public override {
        AbstractDerivedAM_Fuzz_Test.setUp();
    }

    /*//////////////////////////////////////////////////////////////
                              TESTS
    //////////////////////////////////////////////////////////////*/
    function testFuzz_Success_getValue_WithRateUnderlyingAssetsToUsd(
        DerivedAMAssetState memory assetState,
        uint256 rateUnderlyingAssetToUsd,
        uint256 amount
    ) public {
        // Given: id's are smaller or equal to type(uint96).max.
        assetState.assetId = bound(assetState.assetId, 0, type(uint96).max);
        assetState.underlyingAssetId = bound(assetState.underlyingAssetId, 0, type(uint96).max);

        // And: valueInUsd does not overflow.
        if (assetState.exposureAssetToUnderlyingAsset > 0) {
            rateUnderlyingAssetToUsd =
                bound(rateUnderlyingAssetToUsd, 0, type(uint256).max / assetState.exposureAssetToUnderlyingAsset);
        }

        // And: State is persisted.
        setDerivedAMAssetState(assetState);
        derivedAM.setRateUnderlyingAssetToUsd(rateUnderlyingAssetToUsd);

        // When: "getValue" is called.
        (uint256 actualValueInUsd,,) =
            derivedAM.getValue(assetState.creditor, assetState.asset, assetState.assetId, amount);

        // Then: Transaction returns correct "valueInUsd".
        uint256 expectedValueInUsd = rateUnderlyingAssetToUsd * assetState.exposureAssetToUnderlyingAsset / 1e18;
        assertEq(actualValueInUsd, expectedValueInUsd);
    }

    function testFuzz_Success_getValue_WithoutRateUnderlyingAssetsToUsd(
        DerivedAMAssetState memory assetState,
        UnderlyingAssetModuleState memory underlyingPMState,
        uint256 amount
    ) public {
        // Given: id's are smaller or equal to type(uint96).max.
        assetState.assetId = bound(assetState.assetId, 0, type(uint96).max);
        assetState.underlyingAssetId = bound(assetState.underlyingAssetId, 0, type(uint96).max);

        // And: valueInUsd does not overflow.
        underlyingPMState.assetUnit = uint64(bound(underlyingPMState.assetUnit, 1, type(uint64).max));
        underlyingPMState.rateInUsd = bound(underlyingPMState.rateInUsd, 0, type(uint256).max / 1e18);
        uint256 rateUnderlyingAssetToUsd = 1e18 * underlyingPMState.rateInUsd / underlyingPMState.assetUnit;
        if (rateUnderlyingAssetToUsd > 0) {
            assetState.exposureAssetToUnderlyingAsset =
                bound(assetState.exposureAssetToUnderlyingAsset, 0, type(uint256).max / rateUnderlyingAssetToUsd);
        }

        // And: State is persisted.
        setDerivedAMAssetState(assetState);
        setUnderlyingAssetModuleState(assetState, underlyingPMState);

        // Prepare expected internal call.
        address[] memory assets = new address[](1);
        uint256[] memory assetIds = new uint256[](1);
        uint256[] memory assetAmounts = new uint256[](1);
        assets[0] = assetState.underlyingAsset;
        assetIds[0] = assetState.underlyingAssetId;
        assetAmounts[0] = 1e18;
        bytes memory data =
            abi.encodeCall(registry.getValuesInUsdRecursive, (assetState.creditor, assets, assetIds, assetAmounts));

        // When: "getValue" is called.
        // Then: The Function "getUsdValue" on "Registry" is called with correct parameters.
        vm.expectCall(address(registry), data);
        (uint256 actualValueInUsd,,) =
            derivedAM.getValue(assetState.creditor, assetState.asset, assetState.assetId, amount);

        // And: Transaction returns correct "valueInUsd".
        uint256 expectedValueInUsd = rateUnderlyingAssetToUsd * assetState.exposureAssetToUnderlyingAsset / 1e18;
        assertEq(actualValueInUsd, expectedValueInUsd);
    }

    function testFuzz_Success_getValue_DerivedUnderlyingAsset(
        DerivedAMAssetState memory assetState,
        DerivedAMProtocolState memory underlyingProtocolState,
        DerivedAMAssetState memory underlyingAssetState,
        UnderlyingAssetModuleState memory underlyingPMState,
        uint16[2] memory assetFactors,
        uint16[2] memory riskFactors,
        uint256 amount
    ) public {
        // Given: The underlying asset is a derived asset with its own underlying asset.
        vm.assume(underlyingAssetState.asset != underlyingAssetState.underlyingAsset);
        assetState.assetId = bound(assetState.assetId, 0, type(uint96).max);
        underlyingAssetState.assetId = bound(underlyingAssetState.assetId, 0, type(uint96).max);
        underlyingAssetState.underlyingAssetId = bound(underlyingAssetState.underlyingAssetId, 0, type(uint96).max);

        // And: No value overflows.
        underlyingPMState.assetUnit = uint64(bound(underlyingPMState.assetUnit, 1, type(uint64).max));
        underlyingPMState.rateInUsd = bound(underlyingPMState.rateInUsd, 0, type(uint256).max / 1e18);
        uint256 rateInUsd = 1e18 * underlyingPMState.rateInUsd / underlyingPMState.assetUnit;
        if (rateInUsd > 0) {
            underlyingAssetState.exposureAssetToUnderlyingAsset =
                bound(underlyingAssetState.exposureAssetToUnderlyingAsset, 0, type(uint256).max / rateInUsd);
        }
        rateInUsd = rateInUsd * underlyingAssetState.exposureAssetToUnderlyingAsset / 1e18;
        if (rateInUsd > 0) {
            assetState.exposureAssetToUnderlyingAsset =
                bound(assetState.exposureAssetToUnderlyingAsset, 0, type(uint256).max / rateInUsd);
        }

        // And: State is persisted.
        setDerivedUnderlyingAsset(assetState, underlyingProtocolState, underlyingAssetState, underlyingPMState);
        setDerivedAMAssetState(assetState);

        // And: The primary asset and both derived modules have risk factors.
        assetFactors[1] = uint16(bound(assetFactors[1], 0, AssetValuationLib.ONE_4));
        assetFactors[0] = uint16(bound(assetFactors[0], 0, assetFactors[1]));
        riskFactors[0] = uint16(bound(riskFactors[0], 0, AssetValuationLib.ONE_4));
        riskFactors[1] = uint16(bound(riskFactors[1], 0, AssetValuationLib.ONE_4));
        vm.startPrank(address(registry));
        primaryAM.setRiskParameters(
            assetState.creditor,
            underlyingAssetState.underlyingAsset,
            underlyingAssetState.underlyingAssetId,
            0,
            assetFactors[0],
            assetFactors[1]
        );
        underlyingDerivedAM.setRiskParameters(assetState.creditor, 0, riskFactors[0]);
        derivedAM.setRiskParameters(assetState.creditor, 0, riskFactors[1]);
        vm.stopPrank();

        // When: "getValue" is called.
        (uint256 valueInUsd, uint256 collateralFactor, uint256 liquidationFactor) =
            derivedAM.getValue(assetState.creditor, assetState.asset, assetState.assetId, amount);

        // Then: The value is priced through both derived modules.
        assertEq(valueInUsd, rateInUsd * assetState.exposureAssetToUnderlyingAsset / 1e18);

        // And: The factors are lowered by the risk factor of both derived modules.
        assertEq(
            collateralFactor,
            uint256(assetFactors[0]) * riskFactors[0] / AssetValuationLib.ONE_4 * riskFactors[1]
                / AssetValuationLib.ONE_4
        );
        assertEq(
            liquidationFactor,
            uint256(assetFactors[1]) * riskFactors[0] / AssetValuationLib.ONE_4 * riskFactors[1]
                / AssetValuationLib.ONE_4
        );
    }
}
