/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { FixedPointMathLib } from "../../../../../lib/solmate/src/utils/FixedPointMathLib.sol";
import {
    FixedPointMathLib as SoladyFixedPointMathLib
} from "../../../../../lib/solady/src/utils/FixedPointMathLib.sol";
import { FullMath } from "../../../../../src/asset-modules/UniswapV3/libraries/FullMath.sol";
import { FullMath as FullMathV4 } from "../../../../../lib/v4-periphery/lib/v4-core/src/libraries/FullMath.sol";
import { LiquidityAmounts } from "../../../../../src/asset-modules/UniswapV3/libraries/LiquidityAmounts.sol";
import { Symbolic_Test } from "../../../Symbolic.t.sol";
import { TickMath } from "../../../../../src/asset-modules/UniswapV3/libraries/TickMath.sol";
import { TickMath as TickMathV4 } from "../../../../../lib/v4-periphery/lib/v4-core/src/libraries/TickMath.sol";

/**
 * @notice Tests of the libraries that the summaries replace.
 */
contract SummarisedLibraries_Symbolic_Test is Symbolic_Test {
    /* //////////////////////////////////////////////////////////////
                              SETUP
    ////////////////////////////////////////////////////////////// */

    function setUp() public pure {
        assertEq(FixedPointMathLib.mulDivDown(7, 3, 2), 10);
        assertEq(FixedPointMathLib.mulDivUp(7, 3, 2), 11);
        assertEq(FixedPointMathLib.sqrt(9), 3);
        assertEq(SoladyFixedPointMathLib.cbrtWad(8e18), 2e18);
        assertEq(FullMath.mulDiv(7, 3, 2), 10);
        assertEq(FullMathV4.mulDiv(7, 3, 2), 10);
        assertEq(TickMath.getSqrtRatioAtTick(0), 2 ** 96);
        assertEq(TickMathV4.getSqrtPriceAtTick(0), 2 ** 96);
        (uint256 amount0, uint256 amount1) = LiquidityAmounts.getAmountsForLiquidity(2 ** 97, 2 ** 95, 2 ** 96, 8);
        assertEq(amount0, 0);
        assertEq(amount1, 4);
    }

    /* //////////////////////////////////////////////////////////////
                              HELPER FUNCTIONS
    ////////////////////////////////////////////////////////////// */

    function mulDivDown(uint256 x, uint256 y, uint256 denominator) external pure returns (uint256) {
        return FixedPointMathLib.mulDivDown(x, y, denominator);
    }

    function mulDivUp(uint256 x, uint256 y, uint256 denominator) external pure returns (uint256) {
        return FixedPointMathLib.mulDivUp(x, y, denominator);
    }

    function mulDiv(uint256 a, uint256 b, uint256 denominator) external pure returns (uint256) {
        return FullMath.mulDiv(a, b, denominator);
    }

    function mulDivV4(uint256 a, uint256 b, uint256 denominator) external pure returns (uint256) {
        return FullMathV4.mulDiv(a, b, denominator);
    }

    function getAmountsForLiquidity(uint160 sqrtPrice, uint160 sqrtLower, uint160 sqrtUpper, uint128 liquidity)
        external
        pure
        returns (uint256, uint256)
    {
        return LiquidityAmounts.getAmountsForLiquidity(sqrtPrice, sqrtLower, sqrtUpper, liquidity);
    }

    function getSqrtRatioAtTick(int24 tick) external pure returns (uint160) {
        return TickMath.getSqrtRatioAtTick(tick);
    }

    function getSqrtPriceAtTick(int24 tick) external pure returns (uint160) {
        return TickMathV4.getSqrtPriceAtTick(tick);
    }

    function assertQuotient(bytes4 selector, uint256 x, uint256 y, uint256 denominator) internal view {
        (bool success, bytes memory result) =
            address(this).staticcall(abi.encodeWithSelector(selector, x, y, denominator));
        bool isSmall = x < 2 ** 128 && y < 2 ** 128;
        if (denominator == 0) assertFalse(success);
        else if (x == 0 || y == 0 || isSmall) assertTrue(success);
        else if (y == 1e28) assertEq(success, x <= type(uint256).max / 1e28);
        if (!success) assertEq(result, bytes(""));
        else if (x == 0 || y == 0) assertEq(abi.decode(result, (uint256)), 0);
    }

    function assertMulDiv(bool passes, uint256 a, uint256 b, uint256 denominator) internal view {
        (bool success,) = address(this).staticcall(abi.encodeCall(this.mulDiv, (a, b, denominator)));
        (bool successV4,) = address(this).staticcall(abi.encodeCall(this.mulDivV4, (a, b, denominator)));
        assertEq(success, passes);
        assertEq(successV4, passes);
    }

    /* //////////////////////////////////////////////////////////////
                                  TESTS
    ////////////////////////////////////////////////////////////// */

    function prove_mulDivDown_RevertsAsItsSummary(uint256 x, uint256 y, uint256 denominator) public view {
        // Given: Any factors and denominator.
        // When: Dividing their product, rounded down.
        // Then: It reverts for a denominator of zero, and not for small factors or a factor of zero.
        assertQuotient(this.mulDivDown.selector, x, y, denominator);
    }

    function prove_mulDivUp_RevertsAsItsSummary(uint256 x, uint256 y, uint256 denominator) public view {
        // Given: Any factors and denominator.
        // When: Dividing their product, rounded up.
        // Then: It reverts for a denominator of zero, and not for small factors or a factor of zero.
        assertQuotient(this.mulDivUp.selector, x, y, denominator);
    }

    function prove_mulDivDown_OverTenThousandIsTheQuotient(uint256 x, uint256 y) public view {
        // Given: Any factors below 2^128.
        vm.assume(x < 2 ** 128 && y < 2 ** 128);

        // When: Dividing their product by 10,000.
        // Then: It is the quotient, rounded down.
        assertEq(this.mulDivDown(x, y, 10_000), x * y / 10_000);
    }

    function prove_mulDiv_RevertsForADenominatorOfZero(uint256 a, uint256 b) public view {
        // Given: Any factors.
        // When: Dividing their product by zero.
        // Then: It reverts.
        assertMulDiv(false, a, b, 0);
    }

    function prove_mulDiv_PassesForAFactorUpToTheDenominator(uint256 a, uint256 b, uint256 denominator) public view {
        // Given: Any factor up to a denominator above zero.
        vm.assume(b <= denominator && denominator > 0);

        // When: Dividing the product.
        // Then: It does not revert.
        assertMulDiv(true, a, b, denominator);
    }

    function prove_mulDiv_PassesForSmallFactorsOverALargeDenominator(uint128 a, uint160 b, uint256 denominator)
        public
        view
    {
        // Given: Any factors below 2^128 and 2^160 and a denominator from 2^96.
        vm.assume(denominator >= 2 ** 96);

        // When: Dividing their product.
        // Then: It does not revert.
        assertMulDiv(true, a, b, denominator);
    }

    function prove_mulDiv_AShareOfOneEtherIsAtMostOneEther(uint128 a, uint256 denominator) public view {
        // Given: Any factor below 2^128 up to a denominator above zero.
        vm.assume(a <= denominator && denominator > 0);

        // When: Dividing its product with one ether.
        // Then: It is at most one ether.
        assertLe(this.mulDiv(a, 1e18, denominator), 1e18);
        assertLe(this.mulDivV4(a, 1e18, denominator), 1e18);
    }

    function prove_getAmountsForLiquidity_PassesForAPriceAboveTheRange(
        uint160 sqrtPrice,
        uint160 sqrtLower,
        uint160 sqrtUpper,
        uint128 liquidity
    ) public view {
        // Given: Any liquidity and a price above both prices of the range.
        vm.assume(sqrtPrice > sqrtLower && sqrtPrice > sqrtUpper);

        // When: Getting the amounts.
        (bool success,) = address(this)
            .staticcall(abi.encodeCall(this.getAmountsForLiquidity, (sqrtPrice, sqrtLower, sqrtUpper, liquidity)));

        // Then: It does not revert.
        assertTrue(success);
    }

    function prove_getSqrtRatioAtTick_RevertsOutsideTheTicks(int24 tick) public view {
        // Given: Any tick outside the range.
        vm.assume(tick < -887_272 || tick > 887_272);

        // When: Getting its price.
        (bool success, bytes memory result) = address(this).staticcall(abi.encodeCall(this.getSqrtRatioAtTick, (tick)));

        // Then: It reverts.
        assertFalse(success);
        assertEq(keccak256(result), keccak256(toError("T")));
    }

    function prove_getSqrtPriceAtTick_RevertsOutsideTheTicks(int24 tick) public view {
        // Given: Any tick outside the range.
        vm.assume(tick < -887_272 || tick > 887_272);

        // When: Getting its price in Uniswap V4.
        (bool success, bytes memory result) = address(this).staticcall(abi.encodeCall(this.getSqrtPriceAtTick, (tick)));

        // Then: It reverts.
        assertFalse(success);
        assertEq(keccak256(result), keccak256(abi.encodeWithSelector(TickMathV4.InvalidTick.selector, tick)));
    }

    function test_getSqrtRatioAtTick_IsBetweenItsBoundsForEveryTick() public {
        // Given: Every tick.
        // When: Getting the price of the tick.
        // Then: It is between the lowest and the highest price, in both libraries.
        vm.pauseGasMetering();
        for (int24 tick = -887_272; tick <= 887_272; ++tick) {
            uint160 sqrtPriceX96 = TickMath.getSqrtRatioAtTick(tick);
            assert(sqrtPriceX96 >= TickMath.MIN_SQRT_RATIO && sqrtPriceX96 <= TickMath.MAX_SQRT_RATIO);
            assert(sqrtPriceX96 == TickMathV4.getSqrtPriceAtTick(tick));
        }
    }
}
