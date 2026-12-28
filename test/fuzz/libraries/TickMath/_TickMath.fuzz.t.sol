/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { TickMathExtension } from "../../../utils/extensions/TickMathExtension.sol";
import { Test } from "../../../../lib/forge-std/src/Test.sol";

/**
 * @notice Common logic needed by all "TickMath" fuzz tests.
 */
abstract contract TickMath_Fuzz_Test is Test {
    /*////////////////////////////////////////////////////////////////
                            TEST CONTRACTS
    /////////////////////////////////////////////////////////////// */

    TickMathExtension internal tickMath;

    /* ///////////////////////////////////////////////////////////////
                              SETUP
    /////////////////////////////////////////////////////////////// */

    function setUp() public virtual {
        tickMath = new TickMathExtension();
    }
}
