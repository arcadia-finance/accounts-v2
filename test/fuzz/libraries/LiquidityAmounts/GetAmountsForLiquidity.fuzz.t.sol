/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { LiquidityAmounts } from "../../../../src/asset-modules/UniswapV3/libraries/LiquidityAmounts.sol";
import { SqrtPriceMath } from "../../../../lib/v4-periphery/lib/v4-core/src/libraries/SqrtPriceMath.sol";
import { Test } from "../../../../lib/forge-std/src/Test.sol";
import { TickMath } from "../../../../lib/v4-periphery/lib/v4-core/src/libraries/TickMath.sol";

/**
 * @notice Fuzz tests for the function "getAmountsForLiquidity" of library "LiquidityAmounts".
 */
// forge-lint: disable-next-item(unsafe-typecast)
contract GetAmountsForLiquidity_LiquidityAmounts_Fuzz_Test is Test {
    /*//////////////////////////////////////////////////////////////
                              TESTS
    //////////////////////////////////////////////////////////////*/
    function testFuzz_Success_getAmountsForLiquidity_BelowRange(
        uint160 sqrtPrice,
        int24 tickLower,
        int24 tickUpper,
        uint128 liquidity
    ) public pure {
        // Given: A position with any range.
        (uint160 sqrtLower, uint160 sqrtUpper) = givenRange(tickLower, tickUpper);

        // And: The price is at or below the lower bound.
        sqrtPrice = uint160(bound(sqrtPrice, TickMath.MIN_SQRT_PRICE, sqrtLower));

        // When: The amounts are calculated.
        (uint256 amount0, uint256 amount1) =
            LiquidityAmounts.getAmountsForLiquidity(sqrtPrice, sqrtLower, sqrtUpper, liquidity);

        // Then: The position has the amount of token0 that a Uniswap pool pays, and no token1.
        assertEq(amount0, SqrtPriceMath.getAmount0Delta(sqrtLower, sqrtUpper, liquidity, false));
        assertEq(amount1, 0);
    }

    function testFuzz_Success_getAmountsForLiquidity_InRange(
        uint160 sqrtPrice,
        int24 tickLower,
        int24 tickUpper,
        uint128 liquidity
    ) public pure {
        // Given: A position with any range.
        (uint160 sqrtLower, uint160 sqrtUpper) = givenRange(tickLower, tickUpper);

        // And: The price is between the bounds.
        sqrtPrice = uint160(bound(sqrtPrice, sqrtLower + 1, sqrtUpper - 1));

        // When: The amounts are calculated.
        (uint256 amount0, uint256 amount1) =
            LiquidityAmounts.getAmountsForLiquidity(sqrtPrice, sqrtLower, sqrtUpper, liquidity);

        // Then: The position has the amounts of both tokens that a Uniswap pool pays.
        assertEq(amount0, SqrtPriceMath.getAmount0Delta(sqrtPrice, sqrtUpper, liquidity, false));
        assertEq(amount1, SqrtPriceMath.getAmount1Delta(sqrtLower, sqrtPrice, liquidity, false));
    }

    function testFuzz_Success_getAmountsForLiquidity_AboveRange(
        uint160 sqrtPrice,
        int24 tickLower,
        int24 tickUpper,
        uint128 liquidity
    ) public pure {
        // Given: A position with any range.
        (uint160 sqrtLower, uint160 sqrtUpper) = givenRange(tickLower, tickUpper);

        // And: The price is at or above the upper bound.
        sqrtPrice = uint160(bound(sqrtPrice, sqrtUpper, TickMath.MAX_SQRT_PRICE));

        // When: The amounts are calculated.
        (uint256 amount0, uint256 amount1) =
            LiquidityAmounts.getAmountsForLiquidity(sqrtPrice, sqrtLower, sqrtUpper, liquidity);

        // Then: The position has the amount of token1 that a Uniswap pool pays, and no token0.
        assertEq(amount0, 0);
        assertEq(amount1, SqrtPriceMath.getAmount1Delta(sqrtLower, sqrtUpper, liquidity, false));
    }

    function testFuzz_Success_getAmountsForLiquidity_UnsortedBounds(
        uint160 sqrtPrice,
        int24 tickLower,
        int24 tickUpper,
        uint128 liquidity
    ) public pure {
        // Given: A position with any range, and any price.
        (uint160 sqrtLower, uint160 sqrtUpper) = givenRange(tickLower, tickUpper);
        sqrtPrice = uint160(bound(sqrtPrice, TickMath.MIN_SQRT_PRICE, TickMath.MAX_SQRT_PRICE));

        // When: The amounts are calculated with the upper bound first.
        (uint256 amount0, uint256 amount1) =
            LiquidityAmounts.getAmountsForLiquidity(sqrtPrice, sqrtUpper, sqrtLower, liquidity);

        // Then: The amounts are those with the lower bound first.
        (uint256 expectedAmount0, uint256 expectedAmount1) =
            LiquidityAmounts.getAmountsForLiquidity(sqrtPrice, sqrtLower, sqrtUpper, liquidity);
        assertEq(amount0, expectedAmount0);
        assertEq(amount1, expectedAmount1);

        // And: The same holds for the amount of each token over the whole range.
        assertEq(
            LiquidityAmounts.getAmount0ForLiquidity(sqrtUpper, sqrtLower, liquidity),
            SqrtPriceMath.getAmount0Delta(sqrtLower, sqrtUpper, liquidity, false)
        );
        assertEq(
            LiquidityAmounts.getAmount1ForLiquidity(sqrtUpper, sqrtLower, liquidity),
            SqrtPriceMath.getAmount1Delta(sqrtLower, sqrtUpper, liquidity, false)
        );
    }

    /*////////////////////////////////////////////////////////////////
                        HELPER FUNCTIONS
    ////////////////////////////////////////////////////////////////*/
    function givenRange(int24 tickLower, int24 tickUpper) internal pure returns (uint160 sqrtLower, uint160 sqrtUpper) {
        tickLower = int24(bound(tickLower, TickMath.MIN_TICK, TickMath.MAX_TICK - 1));
        tickUpper = int24(bound(tickUpper, tickLower + 1, TickMath.MAX_TICK));
        sqrtLower = TickMath.getSqrtPriceAtTick(tickLower);
        sqrtUpper = TickMath.getSqrtPriceAtTick(tickUpper);
    }
}
