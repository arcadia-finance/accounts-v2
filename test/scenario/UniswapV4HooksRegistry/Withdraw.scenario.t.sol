/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { Fuzz_Test } from "../../fuzz/Fuzz.t.sol";
import { UniswapV4HooksRegistry_Scenario_Test } from "./_UniswapV4HooksRegistry.scenario.t.sol";
import { Withdraw_Scenario_Test } from "../_Withdraw.scenario.t.sol";

/**
 * @notice Scenario tests for the function "withdraw" of contract "AccountV5" with "UniswapV4HooksRegistry" assets.
 */
contract Withdraw_UniswapV4HooksRegistry_Scenario_Test is UniswapV4HooksRegistry_Scenario_Test, Withdraw_Scenario_Test {
    function setUp() public override(Fuzz_Test, UniswapV4HooksRegistry_Scenario_Test) {
        UniswapV4HooksRegistry_Scenario_Test.setUp();
    }
}
