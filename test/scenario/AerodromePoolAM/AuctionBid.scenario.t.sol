/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { AerodromePoolAM_Scenario_Test } from "./_AerodromePoolAM.scenario.t.sol";
import { AuctionBid_Scenario_Test } from "../_AuctionBid.scenario.t.sol";
import { Fuzz_Test } from "../../fuzz/Fuzz.t.sol";

/**
 * @notice Scenario tests for the function "auctionBid" of contract "AccountV5" with "AerodromePoolAM" assets.
 */
contract AuctionBid_AerodromePoolAM_Scenario_Test is AerodromePoolAM_Scenario_Test, AuctionBid_Scenario_Test {
    function setUp() public override(Fuzz_Test, AerodromePoolAM_Scenario_Test) {
        AerodromePoolAM_Scenario_Test.setUp();
    }
}
