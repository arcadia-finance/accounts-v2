/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { ERC721_Symbolic_Test } from "./ERC721.symbolic.t.sol";
import { WrappedMetadex03AM } from "../../../../src/asset-modules/Metadex03/WrappedMetadex03AM.sol";

/**
 * @notice Symbolic tests for the ERC721 functions of the contract "WrappedMetadex03AM".
 */
contract WrappedMetadex03AM_ERC721_Symbolic_Test is ERC721_Symbolic_Test {
    /* //////////////////////////////////////////////////////////////
                                  SETUP
    ////////////////////////////////////////////////////////////// */

    function setUp() public override {
        super.setUp();
        positions = new WrappedMetadex03AM(address(this), address(0));
    }
}
