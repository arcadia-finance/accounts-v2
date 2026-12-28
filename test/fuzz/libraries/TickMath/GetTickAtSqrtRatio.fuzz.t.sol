/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { TickMath } from "../../../../lib/v4-periphery/lib/v4-core/src/libraries/TickMath.sol";
import { TickMath_Fuzz_Test } from "./_TickMath.fuzz.t.sol";

/**
 * @notice Fuzz tests for the function "getTickAtSqrtRatio" of library "TickMath".
 */
// forge-lint: disable-next-item(unsafe-typecast)
contract GetTickAtSqrtRatio_TickMath_Fuzz_Test is TickMath_Fuzz_Test {
    /* ///////////////////////////////////////////////////////////////
                              SETUP
    /////////////////////////////////////////////////////////////// */

    function setUp() public override {
        TickMath_Fuzz_Test.setUp();
    }

    /*//////////////////////////////////////////////////////////////
                              TESTS
    //////////////////////////////////////////////////////////////*/
    function testFuzz_Revert_getTickAtSqrtRatio_BelowMinimum(uint160 sqrtPriceX96) public {
        // Given: The price is below the minimum.
        sqrtPriceX96 = uint160(bound(sqrtPriceX96, 0, TickMath.MIN_SQRT_PRICE - 1));

        // When: The tick is calculated.
        // Then: It should revert.
        vm.expectRevert(bytes("R"));
        tickMath.getTickAtSqrtRatio(sqrtPriceX96);
    }

    function testFuzz_Revert_getTickAtSqrtRatio_AtOrAboveMaximum(uint160 sqrtPriceX96) public {
        // Given: The price is at or above the maximum.
        sqrtPriceX96 = uint160(bound(sqrtPriceX96, TickMath.MAX_SQRT_PRICE, type(uint160).max));

        // When: The tick is calculated.
        // Then: It should revert.
        vm.expectRevert(bytes("R"));
        tickMath.getTickAtSqrtRatio(sqrtPriceX96);
    }

    function testFuzz_Success_getTickAtSqrtRatio(uint160 sqrtPriceX96) public view {
        // Given: The price is within its limits.
        sqrtPriceX96 = uint160(bound(sqrtPriceX96, TickMath.MIN_SQRT_PRICE, TickMath.MAX_SQRT_PRICE - 1));

        // When: The tick is calculated.
        // Then: It is the tick of the library of Uniswap V4.
        assertEq(tickMath.getTickAtSqrtRatio(sqrtPriceX96), TickMath.getTickAtSqrtPrice(sqrtPriceX96));
    }

    function testFuzz_Success_getTickAtSqrtRatio_PriceOfATick(int24 tick) public view {
        // Given: The price is exactly that of a tick.
        tick = int24(bound(tick, TickMath.MIN_TICK, TickMath.MAX_TICK - 1));
        uint160 sqrtPriceX96 = TickMath.getSqrtPriceAtTick(tick);

        // When: The tick is calculated.
        // Then: It is that tick.
        assertEq(tickMath.getTickAtSqrtRatio(sqrtPriceX96), tick);
    }

    function testFuzz_Success_getTickAtSqrtRatio_PriceJustBelowATick(int24 tick) public view {
        // Given: The price is just below that of a tick.
        tick = int24(bound(tick, TickMath.MIN_TICK + 1, TickMath.MAX_TICK));
        uint160 sqrtPriceX96 = TickMath.getSqrtPriceAtTick(tick) - 1;

        // When: The tick is calculated.
        // Then: It is the tick below.
        assertEq(tickMath.getTickAtSqrtRatio(sqrtPriceX96), tick - 1);
    }
}
