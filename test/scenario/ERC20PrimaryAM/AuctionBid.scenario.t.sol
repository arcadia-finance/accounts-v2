/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { AuctionBid_Scenario_Test } from "../_AuctionBid.scenario.t.sol";
import { ERC20PrimaryAM_Scenario_Test } from "./_ERC20PrimaryAM.scenario.t.sol";
import { Fuzz_Test } from "../../fuzz/Fuzz.t.sol";

/**
 * @notice Scenario tests for the function "auctionBid" of contract "AccountV5" with "ERC20PrimaryAM" assets.
 */
contract AuctionBid_ERC20PrimaryAM_Scenario_Test is ERC20PrimaryAM_Scenario_Test, AuctionBid_Scenario_Test {
    function setUp() public override(Fuzz_Test, ERC20PrimaryAM_Scenario_Test) {
        ERC20PrimaryAM_Scenario_Test.setUp();
    }
}
