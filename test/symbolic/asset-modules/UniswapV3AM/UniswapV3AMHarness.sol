/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { IUnderlyingAssets } from "../interfaces/IUnderlyingAssets.sol";
import { UniswapV3AM } from "../../../../src/asset-modules/UniswapV3/UniswapV3AM.sol";

contract UniswapV3AMHarness is UniswapV3AM {
    /* //////////////////////////////////////////////////////////////
                                CONSTANTS
    ////////////////////////////////////////////////////////////// */

    IUnderlyingAssets internal immutable UNDERLYING_ASSETS;

    /* //////////////////////////////////////////////////////////////
                                CONSTRUCTOR
    ////////////////////////////////////////////////////////////// */

    constructor(address owner_, address registry_, address positionManager, address underlyingAssets)
        UniswapV3AM(owner_, registry_, positionManager)
    {
        UNDERLYING_ASSETS = IUnderlyingAssets(underlyingAssets);
    }

    /* //////////////////////////////////////////////////////////////
                                LOGIC
    ////////////////////////////////////////////////////////////// */

    function _processDeposit(uint256 exposureAsset, address creditor, bytes32 assetKey)
        internal
        override
        returns (uint256 underlyingCalls, uint256 usdExposureAsset)
    {
        return UNDERLYING_ASSETS.processDeposit(exposureAsset, creditor, assetKey);
    }

    function _processWithdrawal(address creditor, bytes32 assetKey, uint256 exposureAsset)
        internal
        override
        returns (uint256 usdExposureAsset)
    {
        return UNDERLYING_ASSETS.processWithdrawal(creditor, assetKey, exposureAsset);
    }
}
