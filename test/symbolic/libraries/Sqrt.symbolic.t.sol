/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { FixedPointMathLib } from "../../../lib/solmate/src/utils/FixedPointMathLib.sol";
import { SqrtSteps } from "./SqrtSteps.sol";
import { Symbolic_Test } from "../Symbolic.t.sol";

/**
 * @notice Symbolic binding of solmate's sqrt to its steps.
 */
contract Sqrt_Symbolic_Test is Symbolic_Test {
    /* //////////////////////////////////////////////////////////////
                                  TESTS
    ////////////////////////////////////////////////////////////// */

    function prove_binding_sqrt(uint256 x) public pure {
        // When: Taking the square root with solmate and with the composition of the steps.
        // Then: Both are equal.
        assertEq(SqrtSteps.sqrt(x), FixedPointMathLib.sqrt(x));
    }
}
