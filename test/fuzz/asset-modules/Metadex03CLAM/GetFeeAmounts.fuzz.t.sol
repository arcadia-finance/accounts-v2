/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { FixedPoint128 } from "../../../../src/asset-modules/UniswapV3/libraries/FixedPoint128.sol";
import { FullMath } from "../../../../src/asset-modules/UniswapV3/libraries/FullMath.sol";
import { Metadex03CLAM_Fuzz_Test } from "./_Metadex03CLAM.fuzz.t.sol";
import { NonfungiblePositionManagerMock } from "../../../utils/mocks/Slipstream/NonfungiblePositionManager.sol";
import { TickMath } from "../../../../src/asset-modules/UniswapV3/libraries/TickMath.sol";

/**
 * @notice Fuzz tests for the function "_getFeeAmounts" of contract "Metadex03CLAM".
 */
// forge-lint: disable-next-item(unsafe-typecast)
contract GetFeeAmounts_Metadex03CLAM_Fuzz_Test is Metadex03CLAM_Fuzz_Test {
    /* ///////////////////////////////////////////////////////////////
                              SETUP
    /////////////////////////////////////////////////////////////// */

    function setUp() public override {
        Metadex03CLAM_Fuzz_Test.setUp();

        deployMetadex03CLAM(address(nonfungiblePositionManagerMock));
    }

    /*//////////////////////////////////////////////////////////////
                              TESTS
    //////////////////////////////////////////////////////////////*/

    function testFuzz_Success_getFeeAmounts_BelowRange(
        uint256 tokenId,
        int24 tickCurrent,
        uint256 feeGrowthInside0X128,
        uint256 feeGrowthInside1X128,
        FeeGrowth memory feeGrowth,
        NonfungiblePositionManagerMock.Position memory position
    ) public {
        // Given: The current tick of the pool is below the range of the position.
        position = givenValidPosition(position);
        position.tickLower = int24(bound(position.tickLower, TickMath.MIN_TICK + 1, TickMath.MAX_TICK - 1));
        position.tickUpper = int24(bound(position.tickUpper, position.tickLower + 1, TickMath.MAX_TICK));
        poolStable1Stable2.setCurrentTick(int24(bound(tickCurrent, TickMath.MIN_TICK, position.tickLower - 1)));

        // And: The fees grew in both tokens since the last update of the position.
        position.feeGrowthInside0LastX128 = bound(position.feeGrowthInside0LastX128, 0, type(uint256).max - 1);
        position.feeGrowthInside1LastX128 = bound(position.feeGrowthInside1LastX128, 0, type(uint256).max - 1);
        feeGrowthInside0X128 = bound(feeGrowthInside0X128, position.feeGrowthInside0LastX128 + 1, type(uint256).max);
        feeGrowthInside1X128 = bound(feeGrowthInside1X128, position.feeGrowthInside1LastX128 + 1, type(uint256).max);
        nonfungiblePositionManagerMock.setPosition(address(poolStable1Stable2), tokenId, position);

        // And: The growth outside the lower tick exceeds the upper one by the growth in range.
        unchecked {
            feeGrowth.lowerFeeGrowthOutside0X128 = feeGrowth.upperFeeGrowthOutside0X128 + feeGrowthInside0X128;
            feeGrowth.lowerFeeGrowthOutside1X128 = feeGrowth.upperFeeGrowthOutside1X128 + feeGrowthInside1X128;
        }
        setFeeGrowth(poolStable1Stable2, position.tickLower, position.tickUpper, feeGrowth);

        // When: The fees of the position are calculated.
        (uint256 fee0, uint256 fee1) = metadex03CLAM.getFeeAmounts(tokenId);

        // Then: The fees are the growth on the liquidity plus the owed tokens.
        uint256 growth0 = feeGrowthInside0X128 - position.feeGrowthInside0LastX128;
        uint256 growth1 = feeGrowthInside1X128 - position.feeGrowthInside1LastX128;
        assertEq(fee0, FullMath.mulDiv(growth0, position.liquidity, FixedPoint128.Q128) + position.tokensOwed0);
        assertEq(fee1, FullMath.mulDiv(growth1, position.liquidity, FixedPoint128.Q128) + position.tokensOwed1);
    }

    function testFuzz_Success_getFeeAmounts_InRange(
        uint256 tokenId,
        int24 tickCurrent,
        uint256 feeGrowthInside0X128,
        uint256 feeGrowthInside1X128,
        FeeGrowth memory feeGrowth,
        NonfungiblePositionManagerMock.Position memory position
    ) public {
        // Given: The current tick of the pool is in the range of the position.
        position = givenValidPosition(position);
        (position.tickLower, position.tickUpper) = givenValidTicks(position.tickLower, position.tickUpper);
        poolStable1Stable2.setCurrentTick(int24(bound(tickCurrent, position.tickLower, position.tickUpper - 1)));

        // And: The fees grew in both tokens since the last update of the position.
        position.feeGrowthInside0LastX128 = bound(position.feeGrowthInside0LastX128, 0, type(uint256).max - 1);
        position.feeGrowthInside1LastX128 = bound(position.feeGrowthInside1LastX128, 0, type(uint256).max - 1);
        feeGrowthInside0X128 = bound(feeGrowthInside0X128, position.feeGrowthInside0LastX128 + 1, type(uint256).max);
        feeGrowthInside1X128 = bound(feeGrowthInside1X128, position.feeGrowthInside1LastX128 + 1, type(uint256).max);
        nonfungiblePositionManagerMock.setPosition(address(poolStable1Stable2), tokenId, position);

        // And: The global growth is the growth in the range plus that outside both ticks.
        unchecked {
            feeGrowth.feeGrowthGlobal0X128 =
                feeGrowthInside0X128 + feeGrowth.lowerFeeGrowthOutside0X128 + feeGrowth.upperFeeGrowthOutside0X128;
            feeGrowth.feeGrowthGlobal1X128 =
                feeGrowthInside1X128 + feeGrowth.lowerFeeGrowthOutside1X128 + feeGrowth.upperFeeGrowthOutside1X128;
        }
        setFeeGrowth(poolStable1Stable2, position.tickLower, position.tickUpper, feeGrowth);

        // When: The fees of the position are calculated.
        (uint256 fee0, uint256 fee1) = metadex03CLAM.getFeeAmounts(tokenId);

        // Then: The fees are the growth on the liquidity plus the owed tokens.
        uint256 growth0 = feeGrowthInside0X128 - position.feeGrowthInside0LastX128;
        uint256 growth1 = feeGrowthInside1X128 - position.feeGrowthInside1LastX128;
        assertEq(fee0, FullMath.mulDiv(growth0, position.liquidity, FixedPoint128.Q128) + position.tokensOwed0);
        assertEq(fee1, FullMath.mulDiv(growth1, position.liquidity, FixedPoint128.Q128) + position.tokensOwed1);
    }

    function testFuzz_Success_getFeeAmounts_AboveRange(
        uint256 tokenId,
        int24 tickCurrent,
        uint256 feeGrowthInside0X128,
        uint256 feeGrowthInside1X128,
        FeeGrowth memory feeGrowth,
        NonfungiblePositionManagerMock.Position memory position
    ) public {
        // Given: The current tick of the pool is above the range of the position.
        position = givenValidPosition(position);
        (position.tickLower, position.tickUpper) = givenValidTicks(position.tickLower, position.tickUpper);
        poolStable1Stable2.setCurrentTick(int24(bound(tickCurrent, position.tickUpper, TickMath.MAX_TICK)));

        // And: The fees grew in both tokens since the last update of the position.
        position.feeGrowthInside0LastX128 = bound(position.feeGrowthInside0LastX128, 0, type(uint256).max - 1);
        position.feeGrowthInside1LastX128 = bound(position.feeGrowthInside1LastX128, 0, type(uint256).max - 1);
        feeGrowthInside0X128 = bound(feeGrowthInside0X128, position.feeGrowthInside0LastX128 + 1, type(uint256).max);
        feeGrowthInside1X128 = bound(feeGrowthInside1X128, position.feeGrowthInside1LastX128 + 1, type(uint256).max);
        nonfungiblePositionManagerMock.setPosition(address(poolStable1Stable2), tokenId, position);

        // And: The growth outside the upper tick exceeds the lower one by the growth in range.
        unchecked {
            feeGrowth.upperFeeGrowthOutside0X128 = feeGrowth.lowerFeeGrowthOutside0X128 + feeGrowthInside0X128;
            feeGrowth.upperFeeGrowthOutside1X128 = feeGrowth.lowerFeeGrowthOutside1X128 + feeGrowthInside1X128;
        }
        setFeeGrowth(poolStable1Stable2, position.tickLower, position.tickUpper, feeGrowth);

        // When: The fees of the position are calculated.
        (uint256 fee0, uint256 fee1) = metadex03CLAM.getFeeAmounts(tokenId);

        // Then: The fees are the growth on the liquidity plus the owed tokens.
        uint256 growth0 = feeGrowthInside0X128 - position.feeGrowthInside0LastX128;
        uint256 growth1 = feeGrowthInside1X128 - position.feeGrowthInside1LastX128;
        assertEq(fee0, FullMath.mulDiv(growth0, position.liquidity, FixedPoint128.Q128) + position.tokensOwed0);
        assertEq(fee1, FullMath.mulDiv(growth1, position.liquidity, FixedPoint128.Q128) + position.tokensOwed1);
    }

    function testFuzz_Success_getFeeAmounts_FeeGrowthWrapped(
        uint256 tokenId,
        int24 tickCurrent,
        uint256 feeGrowthInside0X128,
        uint256 feeGrowthInside1X128,
        FeeGrowth memory feeGrowth,
        NonfungiblePositionManagerMock.Position memory position
    ) public {
        // Given: The current tick of the pool is in the range of the position.
        position = givenValidPosition(position);
        (position.tickLower, position.tickUpper) = givenValidTicks(position.tickLower, position.tickUpper);
        poolStable1Stable2.setCurrentTick(int24(bound(tickCurrent, position.tickLower, position.tickUpper - 1)));

        // And: The growth in the range wrapped in both tokens since the last position update.
        position.feeGrowthInside0LastX128 = bound(position.feeGrowthInside0LastX128, 1, type(uint256).max);
        position.feeGrowthInside1LastX128 = bound(position.feeGrowthInside1LastX128, 1, type(uint256).max);
        feeGrowthInside0X128 = bound(feeGrowthInside0X128, 0, position.feeGrowthInside0LastX128 - 1);
        feeGrowthInside1X128 = bound(feeGrowthInside1X128, 0, position.feeGrowthInside1LastX128 - 1);
        nonfungiblePositionManagerMock.setPosition(address(poolStable1Stable2), tokenId, position);

        // And: The global growth is the growth in the range plus that outside both ticks.
        unchecked {
            feeGrowth.feeGrowthGlobal0X128 =
                feeGrowthInside0X128 + feeGrowth.lowerFeeGrowthOutside0X128 + feeGrowth.upperFeeGrowthOutside0X128;
            feeGrowth.feeGrowthGlobal1X128 =
                feeGrowthInside1X128 + feeGrowth.lowerFeeGrowthOutside1X128 + feeGrowth.upperFeeGrowthOutside1X128;
        }
        setFeeGrowth(poolStable1Stable2, position.tickLower, position.tickUpper, feeGrowth);

        // When: The fees of the position are calculated.
        (uint256 fee0, uint256 fee1) = metadex03CLAM.getFeeAmounts(tokenId);

        // Then: The fees are the growth on the liquidity plus the owed tokens.
        uint256 growth0 = type(uint256).max - position.feeGrowthInside0LastX128 + feeGrowthInside0X128 + 1;
        uint256 growth1 = type(uint256).max - position.feeGrowthInside1LastX128 + feeGrowthInside1X128 + 1;
        assertEq(fee0, FullMath.mulDiv(growth0, position.liquidity, FixedPoint128.Q128) + position.tokensOwed0);
        assertEq(fee1, FullMath.mulDiv(growth1, position.liquidity, FixedPoint128.Q128) + position.tokensOwed1);
    }

    function testFuzz_Success_getFeeAmounts_TokensOwed(
        uint256 tokenId,
        int24 tickCurrent,
        NonfungiblePositionManagerMock.Position memory position
    ) public {
        // Given: A position with owed tokens.
        position = givenValidPosition(position);
        position.tokensOwed0 = uint128(bound(position.tokensOwed0, 1, type(uint128).max));
        position.tokensOwed1 = uint128(bound(position.tokensOwed1, 1, type(uint128).max));

        // And: The fees did not grow since the last update of the position.
        position.feeGrowthInside0LastX128 = 0;
        position.feeGrowthInside1LastX128 = 0;
        poolStable1Stable2.setCurrentTick(int24(bound(tickCurrent, TickMath.MIN_TICK, TickMath.MAX_TICK)));
        nonfungiblePositionManagerMock.setPosition(address(poolStable1Stable2), tokenId, position);

        // When: The fees of the position are calculated.
        (uint256 fee0, uint256 fee1) = metadex03CLAM.getFeeAmounts(tokenId);

        // Then: The fees are the owed tokens.
        assertEq(fee0, position.tokensOwed0);
        assertEq(fee1, position.tokensOwed1);
    }
}
