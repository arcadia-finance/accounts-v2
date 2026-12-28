/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { AuctionBid_Scenario_Test } from "../_AuctionBid.scenario.t.sol";
import { Fuzz_Test } from "../../fuzz/Fuzz.t.sol";
import { Metadex03CLAM_Scenario_Test } from "./_Metadex03CLAM.scenario.t.sol";

/**
 * @notice Scenario tests for the function "auctionBid" of contract "AccountV5" with "Metadex03CLAM" assets.
 */
contract AuctionBid_Metadex03CLAM_Scenario_Test is Metadex03CLAM_Scenario_Test, AuctionBid_Scenario_Test {
    function setUp() public override(Fuzz_Test, Metadex03CLAM_Scenario_Test) {
        Metadex03CLAM_Scenario_Test.setUp();
    }
}
