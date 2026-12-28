/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { DefaultUniswapV4AM_Fuzz_Test } from "./_DefaultUniswapV4AM.fuzz.t.sol";
import { FixedPoint128 } from "../../../../lib/v4-periphery/lib/v4-core/src/libraries/FixedPoint128.sol";
import { FixedPointMathLib } from "../../../../lib/solmate/src/utils/FixedPointMathLib.sol";
import { FullMath } from "../../../../src/asset-modules/UniswapV3/libraries/FullMath.sol";
import { PositionInfo, PositionInfoLibrary } from "../../../../lib/v4-periphery/src/libraries/PositionInfoLibrary.sol";
import { TickMath } from "../../../../lib/v4-periphery/lib/v4-core/src/libraries/TickMath.sol";

/**
 * @notice Fuzz tests for the function "_getFeeAmounts" of contract "DefaultUniswapV4AM".
 */
// forge-lint: disable-next-item(unsafe-typecast)
contract GetFeeAmounts_DefaultUniswapV4AM_Fuzz_Test is DefaultUniswapV4AM_Fuzz_Test {
    using FixedPointMathLib for uint256;
    /* ///////////////////////////////////////////////////////////////
                              SETUP
    /////////////////////////////////////////////////////////////// */

    function setUp() public override {
        DefaultUniswapV4AM_Fuzz_Test.setUp();
    }

    /*//////////////////////////////////////////////////////////////
                              TESTS
    //////////////////////////////////////////////////////////////*/

    function testFuzz_success_getFeeAmounts_outOfRangeRight(
        FeeGrowth memory feeData,
        uint128 liquidity,
        uint96 tokenId,
        int24 tickLower,
        int24 tickUpper
    ) public {
        // Given : Liquidity is > 0
        liquidity = uint128(bound(liquidity, 1, type(uint128).max));

        // And : Positive fee
        feeData.desiredFee0 = bound(feeData.desiredFee0, 1, type(uint128).max);
        feeData.desiredFee1 = bound(feeData.desiredFee1, 1, type(uint128).max);

        // And : Calculate expected feeGrowth difference in order to obtain desired fee
        // (fee * Q128) / liquidity = diff in Q128.
        uint256 feeGrowthDiff0X128 = feeData.desiredFee0.mulDivDown(FixedPoint128.Q128, liquidity);

        feeData.upperFeeGrowthOutside0X128 =
            bound(feeData.upperFeeGrowthOutside0X128, 0, type(uint256).max - feeGrowthDiff0X128);
        feeData.lowerFeeGrowthOutside0X128 = feeData.upperFeeGrowthOutside0X128 + feeGrowthDiff0X128;

        uint256 feeGrowthDiff1X128 = feeData.desiredFee1.mulDivDown(FixedPoint128.Q128, liquidity);

        feeData.upperFeeGrowthOutside1X128 =
            bound(feeData.upperFeeGrowthOutside1X128, 0, type(uint256).max - feeGrowthDiff1X128);
        feeData.lowerFeeGrowthOutside1X128 = feeData.upperFeeGrowthOutside1X128 + feeGrowthDiff1X128;

        {
            // And : Current tick should be < lower tick
            (, int24 currentTick,,) = stateView.getSlot0(stablePoolKey.toId());
            tickLower = int24(bound(tickLower, currentTick + 1, TickMath.MAX_TICK - 1));
            tickUpper = int24(bound(tickUpper, tickLower + 1, TickMath.MAX_TICK));

            // And : Position is set
            bytes32 positionKey = keccak256(
                abi.encodePacked(address(positionManagerV4), tickLower, tickUpper, bytes32(uint256(tokenId)))
            );
            poolManager.setPositionLiquidity(stablePoolKey.toId(), positionKey, liquidity);
            positionManagerV4.setPosition(users.owner, stablePoolKey, tickLower, tickUpper, tokenId);
        }

        // And : Valid pool state
        poolManager.setFeeGrowthOutside(
            stablePoolKey.toId(),
            tickLower,
            tickUpper,
            feeData.lowerFeeGrowthOutside0X128,
            feeData.upperFeeGrowthOutside0X128,
            feeData.lowerFeeGrowthOutside1X128,
            feeData.upperFeeGrowthOutside1X128
        );

        PositionInfo info = PositionInfoLibrary.initialize(stablePoolKey, tickLower, tickUpper);
        // When : calling getFeeAmounts()
        (uint256 fee0, uint256 fee1) = uniswapV4AM.getFeeAmounts(tokenId, stablePoolKey.toId(), info, liquidity);

        // Then : It should return the correct values, we can have rounding diff of max 1
        assertApproxEqAbs(feeData.desiredFee0, fee0, 1);
        assertApproxEqAbs(feeData.desiredFee1, fee1, 1);

        // And : Fees returned should always be lower or equal to expected fee (avoid reverting transactions)
        assertLe(fee0, feeData.desiredFee0);
        assertLe(fee1, feeData.desiredFee1);
    }

    function testFuzz_success_getFeeAmounts_outOfRangeLeft(
        FeeGrowth memory feeData,
        uint128 liquidity,
        uint96 tokenId,
        int24 tickLower,
        int24 tickUpper
    ) public {
        // Given : Liquidity is > 0
        liquidity = uint128(bound(liquidity, 1, type(uint128).max));

        // And : Positive fee
        feeData.desiredFee0 = bound(feeData.desiredFee0, 1, type(uint128).max);
        feeData.desiredFee1 = bound(feeData.desiredFee1, 1, type(uint128).max);

        // And : Calculate expected feeGrowth difference in order to obtain desired fee
        // (fee * Q128) / liquidity = diff in Q128.
        uint256 feeGrowthDiff0X128 = feeData.desiredFee0.mulDivDown(FixedPoint128.Q128, liquidity);

        feeData.lowerFeeGrowthOutside0X128 =
            bound(feeData.upperFeeGrowthOutside0X128, 0, type(uint256).max - feeGrowthDiff0X128);
        feeData.upperFeeGrowthOutside0X128 = feeData.lowerFeeGrowthOutside0X128 + feeGrowthDiff0X128;

        uint256 feeGrowthDiff1X128 = feeData.desiredFee1.mulDivDown(FixedPoint128.Q128, liquidity);

        feeData.lowerFeeGrowthOutside1X128 =
            bound(feeData.lowerFeeGrowthOutside1X128, 0, type(uint256).max - feeGrowthDiff1X128);
        feeData.upperFeeGrowthOutside1X128 = feeData.lowerFeeGrowthOutside1X128 + feeGrowthDiff1X128;

        {
            // And : Current tick should be >= upper tick
            (, int24 currentTick,,) = stateView.getSlot0(stablePoolKey.toId());
            tickUpper = int24(bound(tickUpper, TickMath.MIN_TICK + 2, currentTick));
            tickLower = int24(bound(tickLower, TickMath.MIN_TICK, tickUpper - 1));

            // And : Position is set
            bytes32 positionKey = keccak256(
                abi.encodePacked(address(positionManagerV4), tickLower, tickUpper, bytes32(uint256(tokenId)))
            );
            poolManager.setPositionLiquidity(stablePoolKey.toId(), positionKey, liquidity);
            positionManagerV4.setPosition(users.owner, stablePoolKey, tickLower, tickUpper, tokenId);
        }

        // And : Valid pool state
        poolManager.setFeeGrowthOutside(
            stablePoolKey.toId(),
            tickLower,
            tickUpper,
            feeData.lowerFeeGrowthOutside0X128,
            feeData.upperFeeGrowthOutside0X128,
            feeData.lowerFeeGrowthOutside1X128,
            feeData.upperFeeGrowthOutside1X128
        );

        PositionInfo info = PositionInfoLibrary.initialize(stablePoolKey, tickLower, tickUpper);
        // When : calling getFeeAmounts()
        (uint256 fee0, uint256 fee1) = uniswapV4AM.getFeeAmounts(tokenId, stablePoolKey.toId(), info, liquidity);

        // Then : It should return the correct values, we can have rounding diff of max 1
        assertApproxEqAbs(feeData.desiredFee0, fee0, 1);
        assertApproxEqAbs(feeData.desiredFee1, fee1, 1);

        // And : Fees returned should always be lower or equal to expected fee (avoid reverting transactions)
        assertLe(fee0, feeData.desiredFee0);
        assertLe(fee1, feeData.desiredFee1);
    }

    function testFuzz_success_getFeeAmounts_positionInRange(
        FeeGrowth memory feeData,
        uint128 liquidity,
        uint96 tokenId,
        int24 tickLower,
        int24 tickUpper
    ) public {
        // Given : Liquidity is > 0
        liquidity = uint128(bound(liquidity, 1, type(uint128).max));

        // And : Positive fee
        feeData.desiredFee0 = bound(feeData.desiredFee0, 1, type(uint128).max);
        feeData.desiredFee1 = bound(feeData.desiredFee1, 1, type(uint128).max);

        // And : Calculate expected feeGrowth difference in order to obtain desired fee
        // (fee * Q128) / liquidity = diff in Q128.
        // As fee amount is calculated based on deducting feeGrowthOutside from feeGrowthGlobal,
        // no need to test with fuzzed feeGrowthOutside values as no risk of potential rounding errors (we're not testing UniV4 contracts).
        uint256 feeGrowthDiff0X128 = feeData.desiredFee0.mulDivDown(FixedPoint128.Q128, liquidity);
        feeData.feeGrowthGlobal0X128 = feeGrowthDiff0X128;

        uint256 feeGrowthDiff1X128 = feeData.desiredFee1.mulDivDown(FixedPoint128.Q128, liquidity);
        feeData.feeGrowthGlobal1X128 = feeGrowthDiff1X128;

        {
            // And : Position should be in range
            (, int24 currentTick,,) = stateView.getSlot0(stablePoolKey.toId());
            tickLower = int24(bound(tickLower, TickMath.MIN_TICK, currentTick));
            tickUpper = int24(bound(tickUpper, currentTick + 1, TickMath.MAX_TICK));

            // And : Position is set
            bytes32 positionKey = keccak256(
                abi.encodePacked(address(positionManagerV4), tickLower, tickUpper, bytes32(uint256(tokenId)))
            );
            poolManager.setPositionLiquidity(stablePoolKey.toId(), positionKey, liquidity);
            positionManagerV4.setPosition(users.owner, stablePoolKey, tickLower, tickUpper, tokenId);
        }

        // And : Valid pool state
        poolManager.setFeeGrowthGlobal(stablePoolKey.toId(), feeData.feeGrowthGlobal0X128, feeData.feeGrowthGlobal1X128);

        PositionInfo info = PositionInfoLibrary.initialize(stablePoolKey, tickLower, tickUpper);
        // When : calling getFeeAmounts()
        (uint256 fee0, uint256 fee1) = uniswapV4AM.getFeeAmounts(tokenId, stablePoolKey.toId(), info, liquidity);

        // Then : It should return the correct values, we can have rounding diff of max 1
        assertApproxEqAbs(feeData.desiredFee0, fee0, 1);
        assertApproxEqAbs(feeData.desiredFee1, fee1, 1);

        // And : Fees returned should always be lower or equal to expected fee (avoid reverting transactions)
        assertLe(fee0, feeData.desiredFee0);
        assertLe(fee1, feeData.desiredFee1);
    }

    function testFuzz_success_getFeeAmounts_withFeeGrowthInsideLast_positionInRange(
        FeeGrowth memory feeData,
        uint96 tokenId,
        int24 tickLower,
        int24 tickUpper,
        uint256 feeGrowthInside0LastX128,
        uint256 feeGrowthInside1LastX128,
        uint128 liquidity
    ) public {
        // Given : Liquidity is > 0
        liquidity = uint128(bound(liquidity, 1, type(uint128).max));

        // And : Positive freeGrowthInsideLast
        feeGrowthInside0LastX128 = bound(feeGrowthInside0LastX128, 1, type(uint96).max);
        feeGrowthInside0LastX128 *= FixedPoint128.Q128;
        feeGrowthInside1LastX128 = bound(feeGrowthInside1LastX128, 1, type(uint96).max);
        feeGrowthInside1LastX128 *= FixedPoint128.Q128;

        // And : Positive fee, for which feeGrowthGlobal does not overflow.
        {
            uint256 maxFee =
                FullMath.mulDiv(type(uint256).max - feeGrowthInside0LastX128 - 1, liquidity, FixedPoint128.Q128);
            if (maxFee > type(uint128).max - 1) maxFee = type(uint128).max - 1;
            feeData.desiredFee0 = bound(feeData.desiredFee0, 1, maxFee);
        }
        {
            uint256 maxFee =
                FullMath.mulDiv(type(uint256).max - feeGrowthInside1LastX128 - 1, liquidity, FixedPoint128.Q128);
            if (maxFee > type(uint128).max - 1) maxFee = type(uint128).max - 1;
            feeData.desiredFee1 = bound(feeData.desiredFee1, 1, maxFee);
        }

        // And : Calculate expected feeGrowth difference in order to obtain desired fee
        // (fee * Q128) / liquidity = diff in Q128.
        // As fee amount is calculated based on deducting feeGrowthOutside from feeGrowthGlobal,
        // no need to test with fuzzed feeGrowthOutside values as no risk of potential rounding errors (we're not testing UniV4 contracts).
        uint256 feeGrowthDiff0X128 = feeData.desiredFee0.mulDivDown(FixedPoint128.Q128, liquidity);

        feeData.feeGrowthGlobal0X128 = feeGrowthDiff0X128 + feeGrowthInside0LastX128;

        uint256 feeGrowthDiff1X128 = feeData.desiredFee1.mulDivDown(FixedPoint128.Q128, liquidity);

        feeData.feeGrowthGlobal1X128 = feeGrowthDiff1X128 + feeGrowthInside1LastX128;

        bytes32 positionKey;
        {
            // And : Position should be in range
            (, int24 currentTick,,) = stateView.getSlot0(stablePoolKey.toId());
            tickLower = int24(bound(tickLower, TickMath.MIN_TICK, currentTick));
            tickUpper = int24(bound(tickUpper, currentTick + 1, TickMath.MAX_TICK));

            // And : Position is set
            positionKey = keccak256(
                abi.encodePacked(address(positionManagerV4), tickLower, tickUpper, bytes32(uint256(tokenId)))
            );
            poolManager.setPositionLiquidity(stablePoolKey.toId(), positionKey, liquidity);
            positionManagerV4.setPosition(users.owner, stablePoolKey, tickLower, tickUpper, tokenId);
        }

        // And : Valid pool state
        poolManager.setFeeGrowthGlobal(stablePoolKey.toId(), feeData.feeGrowthGlobal0X128, feeData.feeGrowthGlobal1X128);
        poolManager.setFeeGrowthInsideLast(
            stablePoolKey.toId(), positionKey, feeGrowthInside0LastX128, feeGrowthInside1LastX128
        );

        {
            // Validate the call to PoolManager returns the expected values
            (, uint256 feeGrowthInside0LastX128_, uint256 feeGrowthInside1LastX128_) =
                stateView.getPositionInfo(stablePoolKey.toId(), positionKey);
            assertEq(feeGrowthInside0LastX128, feeGrowthInside0LastX128_);
            assertEq(feeGrowthInside1LastX128, feeGrowthInside1LastX128_);
        }

        PositionInfo info = PositionInfoLibrary.initialize(stablePoolKey, tickLower, tickUpper);
        // When : calling getFeeAmounts()
        (uint256 fee0, uint256 fee1) = uniswapV4AM.getFeeAmounts(tokenId, stablePoolKey.toId(), info, liquidity);

        // Then : It should return the correct values, we can have rounding diff of max 1
        assertApproxEqAbs(feeData.desiredFee0, fee0, 1);
        assertApproxEqAbs(feeData.desiredFee1, fee1, 1);

        // And : Fees returned should always be lower or equal to expected fee (avoid reverting transactions)
        assertLe(fee0, feeData.desiredFee0);
        assertLe(fee1, feeData.desiredFee1);
    }

    function testFuzz_Success_getFeeAmounts_FeeGrowthWrapped(
        uint96 tokenId,
        int24 tickLower,
        int24 tickUpper,
        uint256 feeGrowthInside0X128,
        uint256 feeGrowthInside1X128,
        uint256 feeGrowthInside0LastX128,
        uint256 feeGrowthInside1LastX128,
        uint128 liquidity,
        FeeGrowth memory feeData
    ) public {
        // Given: A position in the range of the current tick of the pool.
        {
            (, int24 tickCurrent,,) = stateView.getSlot0(stablePoolKey.toId());
            tickLower = int24(bound(tickLower, TickMath.MIN_TICK, tickCurrent));
            tickUpper = int24(bound(tickUpper, tickCurrent + 1, TickMath.MAX_TICK));
        }
        positionManagerV4.setPosition(users.owner, stablePoolKey, tickLower, tickUpper, tokenId);

        // And: The growth in the range wrapped in both tokens since the last position update.
        feeGrowthInside0LastX128 = bound(feeGrowthInside0LastX128, 1, type(uint256).max);
        feeGrowthInside1LastX128 = bound(feeGrowthInside1LastX128, 1, type(uint256).max);
        feeGrowthInside0X128 = bound(feeGrowthInside0X128, 0, feeGrowthInside0LastX128 - 1);
        feeGrowthInside1X128 = bound(feeGrowthInside1X128, 0, feeGrowthInside1LastX128 - 1);
        {
            bytes32 positionKey = keccak256(
                abi.encodePacked(address(positionManagerV4), tickLower, tickUpper, bytes32(uint256(tokenId)))
            );
            poolManager.setPositionLiquidity(stablePoolKey.toId(), positionKey, liquidity);
            poolManager.setFeeGrowthInsideLast(
                stablePoolKey.toId(), positionKey, feeGrowthInside0LastX128, feeGrowthInside1LastX128
            );
        }

        // And: The global growth is the growth in the range plus that outside both ticks.
        unchecked {
            feeData.feeGrowthGlobal0X128 =
                feeGrowthInside0X128 + feeData.lowerFeeGrowthOutside0X128 + feeData.upperFeeGrowthOutside0X128;
            feeData.feeGrowthGlobal1X128 =
                feeGrowthInside1X128 + feeData.lowerFeeGrowthOutside1X128 + feeData.upperFeeGrowthOutside1X128;
        }
        poolManager.setFeeGrowthGlobal(stablePoolKey.toId(), feeData.feeGrowthGlobal0X128, feeData.feeGrowthGlobal1X128);
        poolManager.setFeeGrowthOutside(
            stablePoolKey.toId(),
            tickLower,
            tickUpper,
            feeData.lowerFeeGrowthOutside0X128,
            feeData.upperFeeGrowthOutside0X128,
            feeData.lowerFeeGrowthOutside1X128,
            feeData.upperFeeGrowthOutside1X128
        );

        // When: The fees of the position are calculated.
        PositionInfo info = PositionInfoLibrary.initialize(stablePoolKey, tickLower, tickUpper);
        (uint256 fee0, uint256 fee1) = uniswapV4AM.getFeeAmounts(tokenId, stablePoolKey.toId(), info, liquidity);

        // Then: The fees are the wrapped growth on the liquidity.
        uint256 growth0X128 = type(uint256).max - feeGrowthInside0LastX128 + feeGrowthInside0X128 + 1;
        uint256 growth1X128 = type(uint256).max - feeGrowthInside1LastX128 + feeGrowthInside1X128 + 1;
        assertEq(fee0, FullMath.mulDiv(growth0X128, liquidity, FixedPoint128.Q128));
        assertEq(fee1, FullMath.mulDiv(growth1X128, liquidity, FixedPoint128.Q128));
    }
}
