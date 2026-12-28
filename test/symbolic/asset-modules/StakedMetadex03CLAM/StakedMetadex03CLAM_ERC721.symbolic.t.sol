/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { ERC721_Symbolic_Test } from "../WrappedMetadex03AM/ERC721.symbolic.t.sol";
import { StakedMetadex03CLAM } from "../../../../src/asset-modules/Metadex03/StakedMetadex03CLAM.sol";
import { StakingContracts_Symbolic_Test } from "./StakingContracts.symbolic.t.sol";

/**
 * @notice Symbolic tests for the ERC721 functions of the contract "StakedMetadex03CLAM".
 */
contract StakedMetadex03CLAM_ERC721_Symbolic_Test is ERC721_Symbolic_Test, StakingContracts_Symbolic_Test {
    /* //////////////////////////////////////////////////////////////
                                  SETUP
    ////////////////////////////////////////////////////////////// */

    function setUp() public override {
        super.setUp();
        setStakingContracts(getStakingContracts(), false, 0);
        positions = new StakedMetadex03CLAM(
            address(this), address(0), getStakingContracts().gaugeFactory, getStakingContracts().rewardToken, receiver
        );
    }
}
