/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { IUnderlyingAssets } from "../interfaces/IUnderlyingAssets.sol";
import { Metadex03CLAM } from "../../../../src/asset-modules/Metadex03/Metadex03CLAM.sol";

contract Metadex03CLAMHarness is Metadex03CLAM {
    /* //////////////////////////////////////////////////////////////
                                CONSTANTS
    ////////////////////////////////////////////////////////////// */

    IUnderlyingAssets internal immutable UNDERLYING_ASSETS;

    /* //////////////////////////////////////////////////////////////
                                CONSTRUCTOR
    ////////////////////////////////////////////////////////////// */

    constructor(address owner_, address registry_, address positionManager, address underlyingAssets)
        Metadex03CLAM(owner_, registry_, positionManager)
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
