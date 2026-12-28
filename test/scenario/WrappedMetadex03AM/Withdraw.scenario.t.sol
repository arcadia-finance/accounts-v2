/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { Fuzz_Test } from "../../fuzz/Fuzz.t.sol";
import { Withdraw_Scenario_Test } from "../_Withdraw.scenario.t.sol";
import { WrappedMetadex03AM_Scenario_Test } from "./_WrappedMetadex03AM.scenario.t.sol";

/**
 * @notice Scenario tests for the function "withdraw" of contract "AccountV5" with "WrappedMetadex03AM" assets.
 */
contract Withdraw_WrappedMetadex03AM_Scenario_Test is WrappedMetadex03AM_Scenario_Test, Withdraw_Scenario_Test {
    function setUp() public override(Fuzz_Test, WrappedMetadex03AM_Scenario_Test) {
        WrappedMetadex03AM_Scenario_Test.setUp();
    }
}
