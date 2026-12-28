/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { CbrtSteps } from "./CbrtSteps.sol";
import { FixedPointMathLib } from "../../../lib/solady/src/utils/FixedPointMathLib.sol";
import { Symbolic_Test } from "../Symbolic.t.sol";

/**
 * @notice Symbolic bindings of solady's cbrt, fullMulDivUnchecked and cbrtWad to their steps.
 */
contract Cbrt_Symbolic_Test is Symbolic_Test {
    /* //////////////////////////////////////////////////////////////
                                  TESTS
    ////////////////////////////////////////////////////////////// */

    function prove_binding_cbrt(uint256 x) public pure {
        // When: Taking the cube root with solady and with the composition of the steps.
        // Then: Both are equal.
        assertEq(CbrtSteps.cbrt(x), FixedPointMathLib.cbrt(x));
    }

    function prove_binding_fullMulDivUnchecked(uint256 x, uint256 y, uint256 d) public pure {
        // When: Dividing the product with solady and with the composition of the steps.
        // Then: Both are equal.
        assertEq(CbrtSteps.fullMulDivUnchecked(x, y, d), FixedPointMathLib.fullMulDivUnchecked(x, y, d));
    }

    function prove_binding_cbrtWad(uint256 x) public pure {
        // When: Taking the WAD cube root with solady and with the composition of the steps.
        // Then: Both are equal.
        assertEq(CbrtSteps.cbrtWad(x), FixedPointMathLib.cbrtWad(x));
    }
}
