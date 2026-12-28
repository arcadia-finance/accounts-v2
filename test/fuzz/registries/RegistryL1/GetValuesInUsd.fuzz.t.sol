/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { RegistryL1_Fuzz_Test } from "./_RegistryL1.fuzz.t.sol";

import { AssetValuationLib, AssetValueAndRiskFactors } from "../../../../src/libraries/AssetValuationLib.sol";

/**
 * @notice Fuzz tests for the function "getValuesInUsd" of contract "RegistryL1".
 */
// forge-lint: disable-next-item(unsafe-typecast)
contract GetValuesInUsd_RegistryL1_Fuzz_Test is RegistryL1_Fuzz_Test {
    /* ///////////////////////////////////////////////////////////////
                              SETUP
    /////////////////////////////////////////////////////////////// */

    function setUp() public override {
        RegistryL1_Fuzz_Test.setUp();
    }

    /*//////////////////////////////////////////////////////////////
                              TESTS
    //////////////////////////////////////////////////////////////*/
    function testFuzz_Revert_getValuesInUsd_UnknownAsset(address asset, uint96 assetId, uint256 assetAmount) public {
        vm.assume(asset != address(mockERC20.stable1));
        vm.assume(asset != address(mockERC20.stable2));
        vm.assume(asset != address(mockERC20.token1));
        vm.assume(asset != address(mockERC20.token2));
        vm.assume(asset != address(mockERC721.nft1));
        vm.assume(asset != address(mockERC1155.sft1));

        address[] memory assetAddresses = new address[](1);
        assetAddresses[0] = asset;
        uint256[] memory assetIds = new uint256[](1);
        assetIds[0] = assetId;
        uint256[] memory assetAmounts = new uint256[](1);
        assetAmounts[0] = assetAmount;

        vm.expectRevert(bytes(""));
        registry_.getValuesInUsd(address(creditorUsd), assetAddresses, assetIds, assetAmounts);
    }

    function testFuzz_Success_getValuesInUsd(
        address asset,
        uint96 assetId,
        uint256 assetAmount,
        uint64 assetUnit,
        uint256 usdValue,
        uint112 maxExposure,
        uint16 collateralFactor,
        uint16 liquidationFactor,
        uint32 currentTime
    ) public {
        // Given: oracle staleness-check does not underflow.
        currentTime = uint32(bound(currentTime, 1, type(uint32).max));
        vm.warp(currentTime);

        // And: Risk parameters are set.
        vm.prank(creditorUsd.riskManager());
        registry_.setRiskParameters(address(creditorUsd), 0, type(uint64).max);

        collateralFactor = uint16(bound(collateralFactor, 0, AssetValuationLib.ONE_4));
        liquidationFactor = uint16(bound(liquidationFactor, collateralFactor, AssetValuationLib.ONE_4));

        registry_.setAssetModule(asset, address(primaryAM));

        // And: The asset price does not overflow.
        assetUnit = uint64(bound(assetUnit, 1, type(uint64).max));
        usdValue = bound(usdValue, 0, type(uint256).max / 1e18);
        assetAmount = bound(assetAmount, 0, usdValue == 0 ? type(uint256).max : type(uint256).max / usdValue);
        setPrimaryAMOracle(asset, assetId, assetUnit, usdValue);

        vm.prank(users.riskManager);
        registry_.setRiskParametersOfPrimaryAsset(
            address(creditorUsd), asset, assetId, maxExposure, collateralFactor, liquidationFactor
        );

        address[] memory assetAddresses = new address[](1);
        assetAddresses[0] = asset;
        uint256[] memory assetIds = new uint256[](1);
        assetIds[0] = assetId;
        uint256[] memory assetAmounts = new uint256[](1);
        assetAmounts[0] = assetAmount;

        AssetValueAndRiskFactors[] memory valuesAndRiskFactors =
            registry_.getValuesInUsd(address(creditorUsd), assetAddresses, assetIds, assetAmounts);

        assertEq(valuesAndRiskFactors[0].assetValue, assetAmount * usdValue / assetUnit);
        assertEq(valuesAndRiskFactors[0].collateralFactor, collateralFactor);
        assertEq(valuesAndRiskFactors[0].liquidationFactor, liquidationFactor);
    }

    function testFuzz_Success_getValuesInUsd_BelowMinUsdValue(
        address asset,
        uint96 assetId,
        uint256 assetAmount,
        uint64 assetUnit,
        uint256 usdValue,
        uint128 minUsdValue,
        uint112 maxExposure,
        uint16 collateralFactor,
        uint16 liquidationFactor
    ) public {
        collateralFactor = uint16(bound(collateralFactor, 0, AssetValuationLib.ONE_4));
        liquidationFactor = uint16(bound(liquidationFactor, collateralFactor, AssetValuationLib.ONE_4));

        registry_.setAssetModule(asset, address(primaryAM));

        // And: The asset price does not overflow and its value stays below "minUsdValue".
        assetUnit = uint64(bound(assetUnit, 1, type(uint64).max));
        usdValue = bound(usdValue, 0, type(uint256).max / 1e18);
        assetAmount = bound(
            assetAmount, 0, usdValue == 0 ? type(uint256).max : (type(uint128).max - 1) * uint256(assetUnit) / usdValue
        );
        uint256 assetValue = assetAmount * usdValue / assetUnit;
        minUsdValue = uint128(bound(minUsdValue, assetValue + 1, type(uint128).max));
        setPrimaryAMOracle(asset, assetId, assetUnit, usdValue);

        vm.startPrank(users.riskManager);
        registry_.setRiskParametersOfPrimaryAsset(
            address(creditorUsd), asset, assetId, maxExposure, collateralFactor, liquidationFactor
        );
        registry_.setRiskParameters(address(creditorUsd), minUsdValue, type(uint64).max);
        vm.stopPrank();

        address[] memory assetAddresses = new address[](1);
        assetAddresses[0] = asset;
        uint256[] memory assetIds = new uint256[](1);
        assetIds[0] = assetId;
        uint256[] memory assetAmounts = new uint256[](1);
        assetAmounts[0] = assetAmount;

        AssetValueAndRiskFactors[] memory valuesAndRiskFactors =
            registry_.getValuesInUsd(address(creditorUsd), assetAddresses, assetIds, assetAmounts);

        assertEq(valuesAndRiskFactors[0].assetValue, 0);
        assertEq(valuesAndRiskFactors[0].collateralFactor, collateralFactor);
        assertEq(valuesAndRiskFactors[0].liquidationFactor, liquidationFactor);
    }

    function testFuzz_Success_getValuesInUsd_AboveMinUsdValue(
        address asset,
        uint96 assetId,
        uint256 assetValue,
        uint128 minUsdValue
    ) public {
        // Given: An asset for which the amount is equal to the value in USD.
        registry_.setAssetModule(asset, address(primaryAM));
        setPrimaryAMOracle(asset, assetId, 1, 1);

        // And: The value of the asset is above "minUsdValue".
        minUsdValue = uint128(bound(minUsdValue, 1, type(uint128).max));
        assetValue = bound(assetValue, uint256(minUsdValue) + 1, type(uint256).max);
        vm.prank(users.riskManager);
        registry_.setRiskParameters(address(creditorUsd), minUsdValue, type(uint64).max);

        address[] memory assetAddresses = new address[](1);
        assetAddresses[0] = asset;
        uint256[] memory assetIds = new uint256[](1);
        assetIds[0] = assetId;
        uint256[] memory assetAmounts = new uint256[](1);
        assetAmounts[0] = assetValue;

        AssetValueAndRiskFactors[] memory valuesAndRiskFactors =
            registry_.getValuesInUsd(address(creditorUsd), assetAddresses, assetIds, assetAmounts);

        assertEq(valuesAndRiskFactors[0].assetValue, assetValue - minUsdValue);
    }

    function testFuzz_Success_getValuesInUsd_EqualToMinUsdValue(
        address asset,
        uint96 assetId,
        uint256 assetAmount,
        uint64 assetUnit,
        uint256 usdValue
    ) public {
        registry_.setAssetModule(asset, address(primaryAM));

        // Given: The value of the asset is non-zero and fits in "minUsdValue".
        assetUnit = uint64(bound(assetUnit, 1, type(uint64).max));
        usdValue = bound(usdValue, 1, uint256(type(uint128).max) * assetUnit);
        assetAmount =
            bound(assetAmount, (assetUnit - 1) / usdValue + 1, uint256(type(uint128).max) * assetUnit / usdValue);
        setPrimaryAMOracle(asset, assetId, assetUnit, usdValue);

        // And: "minUsdValue" is equal to the value of the asset.
        uint256 assetValue = assetAmount * usdValue / assetUnit;
        vm.prank(users.riskManager);
        registry_.setRiskParameters(address(creditorUsd), uint128(assetValue), type(uint64).max);

        address[] memory assetAddresses = new address[](1);
        assetAddresses[0] = asset;
        uint256[] memory assetIds = new uint256[](1);
        assetIds[0] = assetId;
        uint256[] memory assetAmounts = new uint256[](1);
        assetAmounts[0] = assetAmount;

        AssetValueAndRiskFactors[] memory valuesAndRiskFactors =
            registry_.getValuesInUsd(address(creditorUsd), assetAddresses, assetIds, assetAmounts);

        assertEq(valuesAndRiskFactors[0].assetValue, 0);
    }

    function testFuzz_Success_getValuesInUsd_MultipleAssets(
        address asset,
        uint96 assetId,
        uint256[3] memory assetValues,
        uint128 minUsdValue
    ) public {
        registry_.setAssetModule(asset, address(primaryAM));

        // Given: The value of an asset is equal to its amount.
        setPrimaryAMOracle(asset, assetId, 1e18, 1e18);

        // And: The value of the first and last asset is at least "minUsdValue", that of the second at most.
        assetValues[0] = bound(assetValues[0], minUsdValue, type(uint128).max);
        assetValues[1] = bound(assetValues[1], 0, minUsdValue);
        assetValues[2] = bound(assetValues[2], minUsdValue, type(uint128).max);

        vm.prank(users.riskManager);
        registry_.setRiskParameters(address(creditorUsd), minUsdValue, type(uint64).max);

        address[] memory assetAddresses = new address[](3);
        uint256[] memory assetIds = new uint256[](3);
        uint256[] memory assetAmounts = new uint256[](3);
        for (uint256 i; i < 3; ++i) {
            assetAddresses[i] = asset;
            assetIds[i] = assetId;
            assetAmounts[i] = assetValues[i];
        }

        AssetValueAndRiskFactors[] memory valuesAndRiskFactors =
            registry_.getValuesInUsd(address(creditorUsd), assetAddresses, assetIds, assetAmounts);

        assertEq(valuesAndRiskFactors[0].assetValue, assetValues[0] - minUsdValue);
        assertEq(valuesAndRiskFactors[1].assetValue, 0);
        assertEq(valuesAndRiskFactors[2].assetValue, assetValues[2] - minUsdValue);
    }
}
