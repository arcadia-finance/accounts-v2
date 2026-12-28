/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { FullMathExtension } from "../../../utils/extensions/FullMathExtension.sol";
import { Test } from "../../../../lib/forge-std/src/Test.sol";

/**
 * @notice Common logic needed by all "FullMath" fuzz tests.
 */
abstract contract FullMath_Fuzz_Test is Test {
    /*////////////////////////////////////////////////////////////////
                            TEST CONTRACTS
    /////////////////////////////////////////////////////////////// */

    FullMathExtension internal fullMath;

    /* ///////////////////////////////////////////////////////////////
                              SETUP
    /////////////////////////////////////////////////////////////// */

    function setUp() public virtual {
        fullMath = new FullMathExtension();
    }
}
