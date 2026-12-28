/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { Deposit_Scenario_Test } from "../_Deposit.scenario.t.sol";
import { Fuzz_Test } from "../../fuzz/Fuzz.t.sol";
import { WrappedAerodromeAM_Scenario_Test } from "./_WrappedAerodromeAM.scenario.t.sol";

/**
 * @notice Scenario tests for the function "deposit" of contract "AccountV5" with "WrappedAerodromeAM" assets.
 */
contract Deposit_WrappedAerodromeAM_Scenario_Test is WrappedAerodromeAM_Scenario_Test, Deposit_Scenario_Test {
    function setUp() public override(Fuzz_Test, WrappedAerodromeAM_Scenario_Test) {
        WrappedAerodromeAM_Scenario_Test.setUp();
    }
}
