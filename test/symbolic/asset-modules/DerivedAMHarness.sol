/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { AssetValueAndRiskFactors } from "../../../src/libraries/AssetValuationLib.sol";
import { DerivedAM } from "../../../src/asset-modules/abstracts/AbstractDerivedAM.sol";
import { IUnderlyingAssets } from "./interfaces/IUnderlyingAssets.sol";

contract DerivedAMHarness is DerivedAM {
    /* //////////////////////////////////////////////////////////////
                                CONSTANTS
    ////////////////////////////////////////////////////////////// */

    bool internal immutable ANSWERS_PROCESS;
    IUnderlyingAssets internal immutable UNDERLYING_ASSETS;

    /* //////////////////////////////////////////////////////////////
                                CONSTRUCTOR
    ////////////////////////////////////////////////////////////// */

    constructor(address owner_, address registry_, uint256 assetType_, address underlyingAssets, bool answersProcess)
        DerivedAM(owner_, registry_, assetType_)
    {
        ANSWERS_PROCESS = answersProcess;
        UNDERLYING_ASSETS = IUnderlyingAssets(underlyingAssets);
    }

    /* //////////////////////////////////////////////////////////////
                                LOGIC
    ////////////////////////////////////////////////////////////// */

    function isAllowed(address asset, uint256 assetId) public view override returns (bool) {
        return UNDERLYING_ASSETS.isAllowed(asset, assetId);
    }

    function getRiskFactors(address creditor, address asset, uint256 assetId)
        external
        view
        override
        returns (uint16 collateralFactor, uint16 liquidationFactor)
    {
        return UNDERLYING_ASSETS.getRiskFactors(creditor, asset, assetId);
    }

    function _getUnderlyingAssets(bytes32 assetKey) internal view override returns (bytes32[] memory) {
        return UNDERLYING_ASSETS.getUnderlyingAssets(assetKey);
    }

    function _getUnderlyingAssetsAmounts(
        address creditor,
        bytes32 assetKey,
        uint256 assetAmount,
        bytes32[] memory underlyingAssetKeys
    ) internal view override returns (uint256[] memory, AssetValueAndRiskFactors[] memory) {
        return UNDERLYING_ASSETS.getUnderlyingAssetsAmounts(creditor, assetKey, assetAmount, underlyingAssetKeys);
    }

    function _calculateValueAndRiskFactors(
        address creditor,
        uint256[] memory underlyingAssetsAmounts,
        AssetValueAndRiskFactors[] memory rateUnderlyingAssetsToUsd
    ) internal view override returns (uint256, uint256, uint256) {
        return
            UNDERLYING_ASSETS.calculateValueAndRiskFactors(creditor, underlyingAssetsAmounts, rateUnderlyingAssetsToUsd);
    }

    function _processDeposit(uint256 exposureAsset, address creditor, bytes32 assetKey)
        internal
        override
        returns (uint256 underlyingCalls, uint256 usdExposureAsset)
    {
        if (!ANSWERS_PROCESS) return super._processDeposit(exposureAsset, creditor, assetKey);
        return UNDERLYING_ASSETS.processDeposit(exposureAsset, creditor, assetKey);
    }

    function _processWithdrawal(address creditor, bytes32 assetKey, uint256 exposureAsset)
        internal
        override
        returns (uint256 usdExposureAsset)
    {
        if (!ANSWERS_PROCESS) return super._processWithdrawal(creditor, assetKey, exposureAsset);
        return UNDERLYING_ASSETS.processWithdrawal(creditor, assetKey, exposureAsset);
    }

    function getAndUpdateExposureAsset(address creditor, bytes32 assetKey, int256 deltaAsset)
        external
        returns (uint256 exposureAsset)
    {
        exposureAsset = _getAndUpdateExposureAsset(creditor, assetKey, deltaAsset);
    }

    function processDeposit(uint256 exposureAsset, address creditor, bytes32 assetKey)
        external
        returns (uint256 underlyingCalls, uint256 usdExposureAsset)
    {
        (underlyingCalls, usdExposureAsset) = _processDeposit(exposureAsset, creditor, assetKey);
    }

    function processWithdrawal(address creditor, bytes32 assetKey, uint256 exposureAsset)
        external
        returns (uint256 usdExposureAsset)
    {
        usdExposureAsset = _processWithdrawal(creditor, assetKey, exposureAsset);
    }

    function getRateUnderlyingAssetsToUsd(address creditor, bytes32[] memory underlyingAssetKeys)
        external
        view
        returns (AssetValueAndRiskFactors[] memory rateUnderlyingAssetsToUsd)
    {
        rateUnderlyingAssetsToUsd = _getRateUnderlyingAssetsToUsd(creditor, underlyingAssetKeys);
    }
}
