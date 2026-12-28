/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { AuctionBid_Scenario_Test } from "../_AuctionBid.scenario.t.sol";
import { Fuzz_Test } from "../../fuzz/Fuzz.t.sol";
import { SlipstreamAM_Scenario_Test } from "./_SlipstreamAM.scenario.t.sol";

/**
 * @notice Scenario tests for the function "auctionBid" of contract "AccountV5" with "SlipstreamAM" assets.
 */
contract AuctionBid_SlipstreamAM_Scenario_Test is SlipstreamAM_Scenario_Test, AuctionBid_Scenario_Test {
    function setUp() public override(Fuzz_Test, SlipstreamAM_Scenario_Test) {
        SlipstreamAM_Scenario_Test.setUp();
    }
}
