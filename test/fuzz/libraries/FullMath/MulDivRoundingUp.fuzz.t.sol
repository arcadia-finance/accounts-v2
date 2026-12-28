/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { FullMath } from "../../../../lib/v4-periphery/lib/v4-core/src/libraries/FullMath.sol";
import { FullMath_Fuzz_Test } from "./_FullMath.fuzz.t.sol";

/**
 * @notice Fuzz tests for the function "mulDivRoundingUp" of library "FullMath".
 */
contract MulDivRoundingUp_FullMath_Fuzz_Test is FullMath_Fuzz_Test {
    /* ///////////////////////////////////////////////////////////////
                              SETUP
    /////////////////////////////////////////////////////////////// */

    function setUp() public override {
        FullMath_Fuzz_Test.setUp();
    }

    /*//////////////////////////////////////////////////////////////
                              TESTS
    //////////////////////////////////////////////////////////////*/
    function testFuzz_Revert_mulDivRoundingUp_OverflowAfterRounding() public {
        // Given: The quotient is the maximum of a uint256, with a remainder.
        uint256 a = 535_006_138_814_359;
        uint256 b = 432_862_656_469_423_142_931_042_426_214_547_535_783_388_063_929_571_229_938_474_969;

        // When: The quotient is rounded up.
        // Then: It should revert.
        vm.expectRevert(bytes(""));
        fullMath.mulDivRoundingUp(a, b, 2);
    }

    function testFuzz_Success_mulDivRoundingUp(uint256 a, uint256 b, uint256 denominator) public view {
        // Given: The quotient fits in a uint256.
        denominator = bound(denominator, 1, type(uint256).max);
        a = bound(a, 0, denominator);

        // When: The quotient is calculated.
        // Then: It is the quotient of the library of Uniswap V4.
        assertEq(fullMath.mulDivRoundingUp(a, b, denominator), FullMath.mulDivRoundingUp(a, b, denominator));
    }
}
