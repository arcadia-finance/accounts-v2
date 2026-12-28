/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { Fuzz_Test } from "../../fuzz/Fuzz.t.sol";
import { StakedMetadex03CLAM_Scenario_Test } from "./_StakedMetadex03CLAM.scenario.t.sol";
import { Withdraw_Scenario_Test } from "../_Withdraw.scenario.t.sol";

/**
 * @notice Scenario tests for the function "withdraw" of contract "AccountV5" with "StakedMetadex03CLAM" assets.
 */
contract Withdraw_StakedMetadex03CLAM_Scenario_Test is StakedMetadex03CLAM_Scenario_Test, Withdraw_Scenario_Test {
    function setUp() public override(Fuzz_Test, StakedMetadex03CLAM_Scenario_Test) {
        StakedMetadex03CLAM_Scenario_Test.setUp();
    }
}
