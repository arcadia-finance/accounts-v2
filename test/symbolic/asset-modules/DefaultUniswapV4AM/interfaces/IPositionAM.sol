/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { AssetValueAndRiskFactors } from "../../../../../src/libraries/AssetValuationLib.sol";

interface IPositionAM {
    error InvalidAmount();
    error InvalidId();
    error ZeroLiquidity();

    function assetToUnderlyingAssets(bytes32 assetKey, uint256 index) external view returns (bytes32 underlyingAssetKey);

    function calculateValueAndRiskFactors(
        address creditor,
        uint256[] memory underlyingAssetsAmounts,
        AssetValueAndRiskFactors[] memory rateUnderlyingAssetsToUsd
    ) external view returns (uint256 valueInUsd, uint256 collateralFactor, uint256 liquidationFactor);

    function getUnderlyingAssetsAmounts(
        address creditor,
        bytes32 assetKey,
        uint256 exposureAsset,
        bytes32[] memory underlyingAssetKeys
    ) external view returns (uint256[] memory amounts, AssetValueAndRiskFactors[] memory rateUnderlyingAssetsToUsd);

    function getSqrtPriceX96(uint256 priceToken0, uint256 priceToken1) external pure returns (uint160 sqrtPriceX96);
}
