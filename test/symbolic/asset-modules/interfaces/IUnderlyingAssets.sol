/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { AssetValueAndRiskFactors } from "../../../../src/libraries/AssetValuationLib.sol";

interface IUnderlyingAssets {
    function isAllowed(address asset, uint256 assetId) external view returns (bool);

    function getRiskFactors(address creditor, address asset, uint256 assetId)
        external
        view
        returns (uint16 collateralFactor, uint16 liquidationFactor);

    function getUnderlyingAssets(bytes32 assetKey) external view returns (bytes32[] memory underlyingAssetKeys);

    function getUnderlyingAssetsAmounts(
        address creditor,
        bytes32 assetKey,
        uint256 assetAmount,
        bytes32[] memory underlyingAssetKeys
    )
        external
        view
        returns (uint256[] memory underlyingAssetsAmounts, AssetValueAndRiskFactors[] memory rateUnderlyingAssetsToUsd);

    function calculateValueAndRiskFactors(
        address creditor,
        uint256[] memory underlyingAssetsAmounts,
        AssetValueAndRiskFactors[] memory rateUnderlyingAssetsToUsd
    ) external view returns (uint256 valueInUsd, uint256 collateralFactor, uint256 liquidationFactor);

    function processDeposit(uint256 exposureAsset, address creditor, bytes32 assetKey)
        external
        returns (uint256 underlyingCalls, uint256 usdExposureAsset);

    function processWithdrawal(address creditor, bytes32 assetKey, uint256 exposureAsset)
        external
        returns (uint256 usdExposureAsset);
}
