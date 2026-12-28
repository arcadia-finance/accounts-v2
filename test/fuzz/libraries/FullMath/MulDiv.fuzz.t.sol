/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { FullMath } from "../../../../lib/v4-periphery/lib/v4-core/src/libraries/FullMath.sol";
import { FullMath_Fuzz_Test } from "./_FullMath.fuzz.t.sol";

/**
 * @notice Fuzz tests for the function "mulDiv" of library "FullMath".
 */
contract MulDiv_FullMath_Fuzz_Test is FullMath_Fuzz_Test {
    /* ///////////////////////////////////////////////////////////////
                              SETUP
    /////////////////////////////////////////////////////////////// */

    function setUp() public override {
        FullMath_Fuzz_Test.setUp();
    }

    /*//////////////////////////////////////////////////////////////
                              TESTS
    //////////////////////////////////////////////////////////////*/
    function testFuzz_Revert_mulDiv_ZeroDenominator(uint256 a, uint256 b) public {
        // Given: The denominator is zero.
        // When: The quotient is calculated.
        // Then: It should revert.
        vm.expectRevert(bytes(""));
        fullMath.mulDiv(a, b, 0);
    }

    function testFuzz_Revert_mulDiv_Overflow(uint256 a, uint256 b, uint256 denominator) public {
        // Given: The quotient does not fit in a uint256.
        a = bound(a, 2 ** 128, type(uint256).max);
        b = bound(b, 2 ** 128, type(uint256).max);
        denominator = bound(denominator, 1, a / 2 ** 128 * (b / 2 ** 128));

        // When: The quotient is calculated.
        // Then: It should revert.
        vm.expectRevert(bytes(""));
        fullMath.mulDiv(a, b, denominator);
    }

    function testFuzz_Revert_mulDiv_QuotientJustTooHigh(uint256 a, uint256 b) public {
        // Given: The quotient is exactly 2 ** 256.
        a = bound(a, 1, type(uint128).max);
        b = bound(b, 1, type(uint128).max);

        // When: The quotient is calculated.
        // Then: It should revert.
        vm.expectRevert(bytes(""));
        fullMath.mulDiv(a * 2 ** 128, b * 2 ** 128, a * b);
    }

    function testFuzz_Success_mulDiv_ProductFits(uint256 a, uint256 b, uint256 denominator) public view {
        // Given: The product fits in a uint256.
        a = bound(a, 0, type(uint256).max);
        b = bound(b, 0, a == 0 ? type(uint256).max : type(uint256).max / a);
        denominator = bound(denominator, 1, type(uint256).max);

        // When: The quotient is calculated.
        // Then: It is the quotient of the product.
        assertEq(fullMath.mulDiv(a, b, denominator), a * b / denominator);
    }

    function testFuzz_Success_mulDiv_ProductDoesNotFit(uint256 a, uint256 b, uint256 denominator) public view {
        // Given: The product does not fit in a uint256, and the quotient does.
        a = bound(a, 2, type(uint256).max);
        b = bound(b, type(uint256).max / a + 1, type(uint256).max);
        denominator = bound(denominator, a < b ? a : b, type(uint256).max);

        // When: The quotient is calculated.
        // Then: It is the quotient of the library of Uniswap V4.
        assertEq(fullMath.mulDiv(a, b, denominator), FullMath.mulDiv(a, b, denominator));
    }
}
