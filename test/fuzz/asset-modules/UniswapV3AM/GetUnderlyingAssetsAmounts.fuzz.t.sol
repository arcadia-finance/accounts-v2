/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { AssetValueAndRiskFactors } from "../../../../src/libraries/AssetValuationLib.sol";
import { ERC20Mock } from "../../../utils/mocks/tokens/ERC20Mock.sol";
import {
    IUniswapV3PoolExtension
} from "../../../utils/fixtures/uniswap-v3/extensions/interfaces/IUniswapV3PoolExtension.sol";
import { LiquidityAmounts } from "../../../../src/asset-modules/UniswapV3/libraries/LiquidityAmounts.sol";
import { NonfungiblePositionManagerMock } from "../../../utils/mocks/UniswapV3/NonfungiblePositionManager.sol";
import { TickMath } from "../../../../src/asset-modules/UniswapV3/libraries/TickMath.sol";
import { UniswapV3AM_Fuzz_Test } from "./_UniswapV3AM.fuzz.t.sol";

/**
 * @notice Fuzz tests for the function "_getUnderlyingAssetsAmounts" of contract "UniswapV3AM".
 */
// forge-lint: disable-next-item(unsafe-typecast,divide-before-multiply)
contract GetUnderlyingAssetsAmounts_UniswapV3AM_Fuzz_Test is UniswapV3AM_Fuzz_Test {
    /* ///////////////////////////////////////////////////////////////
                              SETUP
    /////////////////////////////////////////////////////////////// */

    function setUp() public override {
        UniswapV3AM_Fuzz_Test.setUp();

        deployUniswapV3AM(address(nonfungiblePositionManagerMock));
    }

    /*//////////////////////////////////////////////////////////////
                              TESTS
    //////////////////////////////////////////////////////////////*/

    function testFuzz_Revert_GetUnderlyingAssetsAmounts_Overflow_PriceToken0(
        uint96 tokenId,
        NonfungiblePositionManagerMock.Position memory position,
        UnderlyingAssetState memory asset0,
        UnderlyingAssetState memory asset1
    ) public {
        // Given: underlying asset decimals are equal or less than 18.
        asset0.decimals = bound(asset0.decimals, 0, 18);
        asset1.decimals = bound(asset1.decimals, 0, 18);

        ERC20Mock token0 = new ERC20Mock("Token 0", "TOK0", uint8(asset0.decimals));
        ERC20Mock token1 = new ERC20Mock("Token 1", "TOK1", uint8(asset1.decimals));
        if (address(token0) > address(token1)) {
            (token0, token1) = (token1, token0);
            (asset0, asset1) = (asset1, asset0);
        }

        // And: "rateUnderlyingAssetsToUsd" for token0 overflows in "_getRateUnderlyingAssetsToUsd" (test-case).
        // Or: "priceXd18" overflows in "_getSqrtPriceX96" (test-case).
        // And: "usdValue" for token0 does not overflow on cast to int256.
        if (asset1.usdValue > 0) {
            asset0.usdValue = bound(asset0.usdValue, type(uint256).max / 10 ** (46 - asset0.decimals) + 1, INT256_MAX);
        } else {
            asset0.usdValue = bound(asset0.usdValue, type(uint256).max / 10 ** 18 + 1, INT256_MAX);
        }

        // And: "rateUnderlyingAssetsToUsd" for token1 does not overflows in "_getRateUnderlyingAssetsToUsd".
        asset1.usdValue = bound(asset1.usdValue, 0, type(uint256).max / 10 ** 18);
        asset1.usdValue = type(uint256).max / 10 ** 18;

        // And: position is valid.
        position = givenValidPosition(position);

        // And: State is persisted.
        addAssetToArcadia(address(token0), int256(asset0.usdValue));
        addAssetToArcadia(address(token1), int256(asset1.usdValue));
        IUniswapV3PoolExtension pool = createPoolUniV3(address(token0), address(token1), 100, 1e18, 300);
        nonfungiblePositionManagerMock.setPosition(address(pool), tokenId, position);

        // When: "getUnderlyingAssetsAmounts" is called.
        // Then: The transaction overflows.
        bytes32 assetKey = bytes32(abi.encodePacked(tokenId, address(nonfungiblePositionManagerMock)));
        vm.expectRevert(bytes(""));
        uniV3AM.getUnderlyingAssetsAmounts(address(creditorUsd), assetKey, 1, new bytes32[](0));
    }

    function testFuzz_Revert_GetUnderlyingAssetsAmounts_Overflow_PriceToken1(
        uint96 tokenId,
        NonfungiblePositionManagerMock.Position memory position,
        UnderlyingAssetState memory asset0,
        UnderlyingAssetState memory asset1
    ) public {
        // Given: underlying asset decimals are equal or less than 18.
        asset0.decimals = bound(asset0.decimals, 0, 18);
        asset1.decimals = bound(asset1.decimals, 0, 18);

        ERC20Mock token0 = new ERC20Mock("Token 0", "TOK0", uint8(asset0.decimals));
        ERC20Mock token1 = new ERC20Mock("Token 1", "TOK1", uint8(asset1.decimals));
        if (address(token0) > address(token1)) {
            (token0, token1) = (token1, token0);
            (asset0, asset1) = (asset1, asset0);
        }

        // And: "priceXd18" does not overflow in "_getSqrtPriceX96".
        asset0.usdValue = bound(asset0.usdValue, 0, type(uint256).max / 10 ** (46 - asset0.decimals));

        // And: "rateUnderlyingAssetsToUsd" for token1 overflows in "_getRateUnderlyingAssetsToUsd" (test-case).
        // And: "usdValue" for token1 does not overflow on cast to int256.
        asset1.usdValue = bound(asset1.usdValue, type(uint256).max / 10 ** 18 + 1, INT256_MAX);

        // And: position is valid.
        position = givenValidPosition(position);

        // And: State is persisted.
        addAssetToArcadia(address(token0), int256(asset0.usdValue));
        addAssetToArcadia(address(token1), int256(asset1.usdValue));
        IUniswapV3PoolExtension pool = createPoolUniV3(address(token0), address(token1), 100, 1e18, 300);
        nonfungiblePositionManagerMock.setPosition(address(pool), tokenId, position);

        // When: "getUnderlyingAssetsAmounts" is called.
        // Then: The transaction overflows.
        bytes32 assetKey = bytes32(abi.encodePacked(tokenId, address(nonfungiblePositionManagerMock)));
        vm.expectRevert(bytes(""));
        uniV3AM.getUnderlyingAssetsAmounts(address(creditorUsd), assetKey, 1, new bytes32[](0));
    }

    function testFuzz_Success_GetUnderlyingAssetsAmounts(
        uint96 tokenId,
        UnderlyingAssetState memory asset0,
        UnderlyingAssetState memory asset1,
        NonfungiblePositionManagerMock.Position memory position
    ) public {
        // Given: underlying asset decimals are equal or less than 18.
        asset0.decimals = bound(asset0.decimals, 0, 18);
        asset1.decimals = bound(asset1.decimals, 0, 18);

        ERC20Mock token0 = new ERC20Mock("Token 0", "TOK0", uint8(asset0.decimals));
        ERC20Mock token1 = new ERC20Mock("Token 1", "TOK1", uint8(asset1.decimals));
        if (address(token0) > address(token1)) {
            (token0, token1) = (token1, token0);
            (asset0, asset1) = (asset1, asset0);
        }

        // And: "priceXd18" does not overflow in "_getSqrtPriceX96".
        asset0.usdValue = bound(asset0.usdValue, 0, type(uint256).max / 10 ** (46 - asset0.decimals));

        // And: "rateUnderlyingAssetsToUsd" for token1 does not overflows in "_getRateUnderlyingAssetsToUsd".
        asset1.usdValue = bound(asset1.usdValue, 0, type(uint256).max / 10 ** 18);

        // And: Cast to uint160 in _getSqrtPriceX96 does not overflow.
        if (asset1.usdValue > 0) {
            uint256 maxUsdValue0 = type(uint256).max / 10 ** (46 - asset0.decimals);
            uint256 maxRatio = 2 ** 128 / 10 ** asset1.decimals;
            if (maxRatio < maxUsdValue0 / asset1.usdValue / 10 ** asset0.decimals) {
                maxUsdValue0 = asset1.usdValue * maxRatio * 10 ** asset0.decimals - 1;
            }
            asset0.usdValue = bound(asset0.usdValue, 0, maxUsdValue0);
        }

        // And: position is valid.
        position = givenValidPosition(position);

        // And: fees are the already realised fees (tokensOwed), the pool has no fee growth.
        position.feeGrowthInside0LastX128 = 0;
        position.feeGrowthInside1LastX128 = 0;

        // And: State is persisted.
        addAssetToArcadia(address(token0), int256(asset0.usdValue));
        addAssetToArcadia(address(token1), int256(asset1.usdValue));
        IUniswapV3PoolExtension pool = createPoolUniV3(address(token0), address(token1), 100, 1e18, 300);
        nonfungiblePositionManagerMock.setPosition(address(pool), tokenId, position);

        // When: "getUnderlyingAssetsAmounts" is called.
        uint256[] memory underlyingAssetsAmounts;
        AssetValueAndRiskFactors[] memory rateUnderlyingAssetsToUsd;
        {
            bytes32 assetKey = bytes32(abi.encodePacked(tokenId, address(nonfungiblePositionManagerMock)));
            (underlyingAssetsAmounts, rateUnderlyingAssetsToUsd) =
                uniV3AM.getUnderlyingAssetsAmounts(address(creditorUsd), assetKey, 1, new bytes32[](0));
        }

        // Then: The correct "rateUnderlyingAssetsToUsd" are returned.
        uint256 expectedRateUnderlyingAssetsToUsd0 = asset0.usdValue * 10 ** (18 - asset0.decimals);
        uint256 expectedRateUnderlyingAssetsToUsd1 = asset1.usdValue * 10 ** (18 - asset1.decimals);
        assertEq(rateUnderlyingAssetsToUsd[0].assetValue, expectedRateUnderlyingAssetsToUsd0);
        assertEq(rateUnderlyingAssetsToUsd[1].assetValue, expectedRateUnderlyingAssetsToUsd1);

        // And: The correct "underlyingAssetsAmounts" rates are returned.
        uint160 sqrtPriceX96 =
            uniV3AM.getSqrtPriceX96(expectedRateUnderlyingAssetsToUsd0, expectedRateUnderlyingAssetsToUsd1);
        (uint256 expectedUnderlyingAssetsAmount0, uint256 expectedUnderlyingAssetsAmount1) = LiquidityAmounts.getAmountsForLiquidity(
            sqrtPriceX96,
            TickMath.getSqrtRatioAtTick(position.tickLower),
            TickMath.getSqrtRatioAtTick(position.tickUpper),
            position.liquidity
        );

        // And: fees are added to the principal, capped at the principal.
        uint256 expectedFee0 = position.tokensOwed0 > expectedUnderlyingAssetsAmount0
            ? expectedUnderlyingAssetsAmount0
            : position.tokensOwed0;
        uint256 expectedFee1 = position.tokensOwed1 > expectedUnderlyingAssetsAmount1
            ? expectedUnderlyingAssetsAmount1
            : position.tokensOwed1;
        assertEq(underlyingAssetsAmounts[0], expectedUnderlyingAssetsAmount0 + expectedFee0);
        assertEq(underlyingAssetsAmounts[1], expectedUnderlyingAssetsAmount1 + expectedFee1);
    }

    function testFuzz_Success_GetUnderlyingAssetsAmounts_FeeToken0Capped(
        uint96 tokenId,
        int24 tickCurrent,
        uint256 priceToken0,
        uint256 priceToken1,
        NonfungiblePositionManagerMock.Position memory position
    ) public {
        // Given: A position in a pool of two tokens with a trusted usd price.
        (priceToken0, priceToken1) = givenValidPrices(priceToken0, priceToken1);
        IUniswapV3PoolExtension pool = deployPoolAtPrices(tickCurrent, priceToken0, priceToken1);
        position = givenValidPosition(position);
        (position.tickLower, position.tickUpper) = givenValidTicks(position.tickLower, position.tickUpper);
        position.feeGrowthInside0LastX128 = 0;
        position.feeGrowthInside1LastX128 = 0;

        // And: The principal of both tokens fits an uint128.
        uint160 sqrtPriceX96 = uint160(calculateAndValidateRangeTickCurrent(priceToken0, priceToken1));
        position.liquidity = givenValidLiquidity(
            position.liquidity,
            type(uint128).max,
            type(uint128).max,
            sqrtPriceX96,
            position.tickLower,
            position.tickUpper
        );

        // And: The fees of token 0 exceed its principal, the fees of token 1 do not.
        (uint256 principal0, uint256 principal1) = LiquidityAmounts.getAmountsForLiquidity(
            sqrtPriceX96,
            TickMath.getSqrtRatioAtTick(position.tickLower),
            TickMath.getSqrtRatioAtTick(position.tickUpper),
            position.liquidity
        );
        position.tokensOwed0 = uint128(bound(position.tokensOwed0, principal0 + 1, type(uint128).max));
        position.tokensOwed1 = uint128(bound(position.tokensOwed1, 0, principal1));
        nonfungiblePositionManagerMock.setPosition(address(pool), tokenId, position);

        // When: The underlying amounts of the position are calculated.
        bytes32 assetKey = bytes32(abi.encodePacked(tokenId, address(nonfungiblePositionManagerMock)));
        (uint256[] memory underlyingAssetsAmounts,) =
            uniV3AM.getUnderlyingAssetsAmounts(address(creditorUsd), assetKey, 1, new bytes32[](0));

        // Then: The fees of token 0 are capped at its principal, those of token 1 are not capped.
        assertEq(underlyingAssetsAmounts[0], 2 * principal0);
        assertEq(underlyingAssetsAmounts[1], principal1 + position.tokensOwed1);
    }

    function testFuzz_Success_GetUnderlyingAssetsAmounts_FeeToken1Capped(
        uint96 tokenId,
        int24 tickCurrent,
        uint256 priceToken0,
        uint256 priceToken1,
        NonfungiblePositionManagerMock.Position memory position
    ) public {
        // Given: A position in a pool of two tokens with a trusted usd price.
        (priceToken0, priceToken1) = givenValidPrices(priceToken0, priceToken1);
        IUniswapV3PoolExtension pool = deployPoolAtPrices(tickCurrent, priceToken0, priceToken1);
        position = givenValidPosition(position);
        (position.tickLower, position.tickUpper) = givenValidTicks(position.tickLower, position.tickUpper);
        position.feeGrowthInside0LastX128 = 0;
        position.feeGrowthInside1LastX128 = 0;

        // And: The principal of both tokens fits an uint128.
        uint160 sqrtPriceX96 = uint160(calculateAndValidateRangeTickCurrent(priceToken0, priceToken1));
        position.liquidity = givenValidLiquidity(
            position.liquidity,
            type(uint128).max,
            type(uint128).max,
            sqrtPriceX96,
            position.tickLower,
            position.tickUpper
        );

        // And: The fees of token 1 exceed its principal, the fees of token 0 do not.
        (uint256 principal0, uint256 principal1) = LiquidityAmounts.getAmountsForLiquidity(
            sqrtPriceX96,
            TickMath.getSqrtRatioAtTick(position.tickLower),
            TickMath.getSqrtRatioAtTick(position.tickUpper),
            position.liquidity
        );
        position.tokensOwed0 = uint128(bound(position.tokensOwed0, 0, principal0));
        position.tokensOwed1 = uint128(bound(position.tokensOwed1, principal1 + 1, type(uint128).max));
        nonfungiblePositionManagerMock.setPosition(address(pool), tokenId, position);

        // When: The underlying amounts of the position are calculated.
        bytes32 assetKey = bytes32(abi.encodePacked(tokenId, address(nonfungiblePositionManagerMock)));
        (uint256[] memory underlyingAssetsAmounts,) =
            uniV3AM.getUnderlyingAssetsAmounts(address(creditorUsd), assetKey, 1, new bytes32[](0));

        // Then: The fees of token 1 are capped at its principal, those of token 0 are not capped.
        assertEq(underlyingAssetsAmounts[0], principal0 + position.tokensOwed0);
        assertEq(underlyingAssetsAmounts[1], 2 * principal1);
    }

    function testFuzz_Success_GetUnderlyingAssetsAmounts_BothFeesCapped(
        uint96 tokenId,
        int24 tickCurrent,
        uint256 priceToken0,
        uint256 priceToken1,
        NonfungiblePositionManagerMock.Position memory position
    ) public {
        // Given: A position in a pool of two tokens with a trusted usd price.
        (priceToken0, priceToken1) = givenValidPrices(priceToken0, priceToken1);
        IUniswapV3PoolExtension pool = deployPoolAtPrices(tickCurrent, priceToken0, priceToken1);
        position = givenValidPosition(position);
        (position.tickLower, position.tickUpper) = givenValidTicks(position.tickLower, position.tickUpper);
        position.feeGrowthInside0LastX128 = 0;
        position.feeGrowthInside1LastX128 = 0;

        // And: The principal of both tokens fits an uint128.
        uint160 sqrtPriceX96 = uint160(calculateAndValidateRangeTickCurrent(priceToken0, priceToken1));
        position.liquidity = givenValidLiquidity(
            position.liquidity,
            type(uint128).max,
            type(uint128).max,
            sqrtPriceX96,
            position.tickLower,
            position.tickUpper
        );

        // And: The fees of both tokens exceed their principal.
        (uint256 principal0, uint256 principal1) = LiquidityAmounts.getAmountsForLiquidity(
            sqrtPriceX96,
            TickMath.getSqrtRatioAtTick(position.tickLower),
            TickMath.getSqrtRatioAtTick(position.tickUpper),
            position.liquidity
        );
        position.tokensOwed0 = uint128(bound(position.tokensOwed0, principal0 + 1, type(uint128).max));
        position.tokensOwed1 = uint128(bound(position.tokensOwed1, principal1 + 1, type(uint128).max));
        nonfungiblePositionManagerMock.setPosition(address(pool), tokenId, position);

        // When: The underlying amounts of the position are calculated.
        bytes32 assetKey = bytes32(abi.encodePacked(tokenId, address(nonfungiblePositionManagerMock)));
        (uint256[] memory underlyingAssetsAmounts,) =
            uniV3AM.getUnderlyingAssetsAmounts(address(creditorUsd), assetKey, 1, new bytes32[](0));

        // Then: The fees of both tokens are capped at their principal.
        assertEq(underlyingAssetsAmounts[0], 2 * principal0);
        assertEq(underlyingAssetsAmounts[1], 2 * principal1);
    }

    function testFuzz_Success_GetUnderlyingAssetsAmounts_NoFeesCapped(
        uint96 tokenId,
        int24 tickCurrent,
        uint256 priceToken0,
        uint256 priceToken1,
        NonfungiblePositionManagerMock.Position memory position
    ) public {
        // Given: A position in a pool of two tokens with a trusted usd price.
        (priceToken0, priceToken1) = givenValidPrices(priceToken0, priceToken1);
        IUniswapV3PoolExtension pool = deployPoolAtPrices(tickCurrent, priceToken0, priceToken1);
        position = givenValidPosition(position);
        (position.tickLower, position.tickUpper) = givenValidTicks(position.tickLower, position.tickUpper);
        position.feeGrowthInside0LastX128 = 0;
        position.feeGrowthInside1LastX128 = 0;

        // And: The fees of neither token exceed their principal.
        (uint256 principal0, uint256 principal1) = LiquidityAmounts.getAmountsForLiquidity(
            uint160(calculateAndValidateRangeTickCurrent(priceToken0, priceToken1)),
            TickMath.getSqrtRatioAtTick(position.tickLower),
            TickMath.getSqrtRatioAtTick(position.tickUpper),
            position.liquidity
        );
        position.tokensOwed0 =
            uint128(bound(position.tokensOwed0, 0, principal0 < type(uint128).max ? principal0 : type(uint128).max));
        position.tokensOwed1 =
            uint128(bound(position.tokensOwed1, 0, principal1 < type(uint128).max ? principal1 : type(uint128).max));
        nonfungiblePositionManagerMock.setPosition(address(pool), tokenId, position);

        // When: The underlying amounts of the position are calculated.
        bytes32 assetKey = bytes32(abi.encodePacked(tokenId, address(nonfungiblePositionManagerMock)));
        (uint256[] memory underlyingAssetsAmounts,) =
            uniV3AM.getUnderlyingAssetsAmounts(address(creditorUsd), assetKey, 1, new bytes32[](0));

        // Then: The fees of both tokens are counted in full.
        assertEq(underlyingAssetsAmounts[0], principal0 + position.tokensOwed0);
        assertEq(underlyingAssetsAmounts[1], principal1 + position.tokensOwed1);
    }

    function testFuzz_Success_GetUnderlyingAssetsAmounts_ZeroPriceToken0(
        uint96 tokenId,
        int24 tickCurrent,
        uint256 priceToken1,
        NonfungiblePositionManagerMock.Position memory position
    ) public {
        // Given: A position in a pool where the trusted usd price of token 0 is zero.
        priceToken1 = bound(priceToken1, 1, type(uint256).max / 10 ** 18);
        IUniswapV3PoolExtension pool = deployPoolAtPrices(tickCurrent, 0, priceToken1);
        position = givenValidPosition(position);
        (position.tickLower, position.tickUpper) = givenValidTicks(position.tickLower, position.tickUpper);
        position.feeGrowthInside0LastX128 = 0;
        position.feeGrowthInside1LastX128 = 0;
        nonfungiblePositionManagerMock.setPosition(address(pool), tokenId, position);

        // When: The underlying amounts of the position are calculated.
        bytes32 assetKey = bytes32(abi.encodePacked(tokenId, address(nonfungiblePositionManagerMock)));
        (uint256[] memory underlyingAssetsAmounts, AssetValueAndRiskFactors[] memory rateUnderlyingAssetsToUsd) =
            uniV3AM.getUnderlyingAssetsAmounts(address(creditorUsd), assetKey, 1, new bytes32[](0));

        // Then: The full principal is in token 0, its fees are capped at that principal.
        uint256 principal0 = LiquidityAmounts.getAmount0ForLiquidity(
            TickMath.getSqrtRatioAtTick(position.tickLower),
            TickMath.getSqrtRatioAtTick(position.tickUpper),
            position.liquidity
        );
        uint256 fee0 = position.tokensOwed0 < principal0 ? position.tokensOwed0 : principal0;
        assertEq(underlyingAssetsAmounts[0], principal0 + fee0);
        assertEq(rateUnderlyingAssetsToUsd[0].assetValue, 0);

        // And: There is no principal in token 1, so none of its fees are counted.
        assertEq(underlyingAssetsAmounts[1], 0);
    }

    function testFuzz_Success_GetUnderlyingAssetsAmounts_ZeroPriceToken1(
        uint96 tokenId,
        int24 tickCurrent,
        uint256 priceToken0,
        NonfungiblePositionManagerMock.Position memory position
    ) public {
        // Given: A position in a pool where the trusted usd price of token 1 is zero.
        priceToken0 = bound(priceToken0, 0, type(uint256).max / 10 ** 18);
        IUniswapV3PoolExtension pool = deployPoolAtPrices(tickCurrent, priceToken0, 0);
        position = givenValidPosition(position);
        (position.tickLower, position.tickUpper) = givenValidTicks(position.tickLower, position.tickUpper);
        position.feeGrowthInside0LastX128 = 0;
        position.feeGrowthInside1LastX128 = 0;
        nonfungiblePositionManagerMock.setPosition(address(pool), tokenId, position);

        // When: The underlying amounts of the position are calculated.
        bytes32 assetKey = bytes32(abi.encodePacked(tokenId, address(nonfungiblePositionManagerMock)));
        (uint256[] memory underlyingAssetsAmounts, AssetValueAndRiskFactors[] memory rateUnderlyingAssetsToUsd) =
            uniV3AM.getUnderlyingAssetsAmounts(address(creditorUsd), assetKey, 1, new bytes32[](0));

        // Then: The full principal is in token 1, its fees are capped at that principal.
        uint256 principal1 = LiquidityAmounts.getAmount1ForLiquidity(
            TickMath.getSqrtRatioAtTick(position.tickLower),
            TickMath.getSqrtRatioAtTick(position.tickUpper),
            position.liquidity
        );
        uint256 fee1 = position.tokensOwed1 < principal1 ? position.tokensOwed1 : principal1;
        assertEq(underlyingAssetsAmounts[1], principal1 + fee1);
        assertEq(rateUnderlyingAssetsToUsd[1].assetValue, 0);

        // And: There is no principal in token 0, so none of its fees are counted.
        assertEq(underlyingAssetsAmounts[0], 0);
    }

    function testFuzz_Success_GetUnderlyingAssetsAmounts_PoolPriceMovedBySwap(
        uint256 priceToken0,
        uint256 priceToken1,
        bool zeroForOne,
        uint256 sqrtPriceLimitX96,
        int24 tickLower,
        int24 tickUpper,
        uint128 liquidity
    ) public {
        // Given: A pool at the trusted price of its tokens.
        (priceToken0, priceToken1) = givenValidPrices(priceToken0, priceToken1);
        uint160 sqrtPriceX96 = uint160(calculateAndValidateRangeTickCurrent(priceToken0, priceToken1));
        int24 tickCurrent = TickMath.getTickAtSqrtRatio(sqrtPriceX96);
        IUniswapV3PoolExtension pool = deployPoolAtPrices(tickCurrent, priceToken0, priceToken1);
        pool.setSqrtPriceX96(sqrtPriceX96);

        // And: A position around the current tick.
        tickLower = int24(bound(tickLower, TickMath.MIN_TICK + 1, tickCurrent - 1));
        tickUpper = int24(bound(tickUpper, tickCurrent + 1, TickMath.MAX_TICK));
        liquidity = uint128(bound(liquidity, 1, pool.maxLiquidityPerTick()));
        (uint256 tokenId,,) = addLiquidityUniV3(pool, liquidity, users.liquidityProvider, tickLower, tickUpper, false);
        deployUniswapV3AM(address(nonfungiblePositionManager));

        // And: A swap moved the price of the pool away from the trusted price.
        sqrtPriceLimitX96 = zeroForOne
            ? bound(sqrtPriceLimitX96, TickMath.getSqrtRatioAtTick(tickLower), sqrtPriceX96 - 1)
            : bound(sqrtPriceLimitX96, sqrtPriceX96 + 1, TickMath.getSqrtRatioAtTick(tickUpper) - 1);
        {
            (bool success,) = address(pool)
                .call(
                    abi.encodeWithSignature(
                        "swap(address,bool,int256,uint160,bytes)",
                        users.swapper,
                        zeroForOne,
                        type(int256).max,
                        uint160(sqrtPriceLimitX96),
                        ""
                    )
                );
            assertTrue(success);
            (uint160 sqrtPriceMovedX96,,,,,,) = pool.slot0();
            assertEq(sqrtPriceMovedX96, sqrtPriceLimitX96);
        }

        // When: The underlying amounts of the position are calculated.
        uint256[] memory underlyingAssetsAmounts;
        {
            bytes32 assetKey = bytes32(abi.encodePacked(uint96(tokenId), address(nonfungiblePositionManager)));
            (underlyingAssetsAmounts,) =
                uniV3AM.getUnderlyingAssetsAmounts(address(creditorUsd), assetKey, 1, new bytes32[](0));
        }

        // Then: The principal is the liquidity at the trusted price, plus the capped swap fees.
        (,,,,,,, liquidity,,,,) = nonfungiblePositionManager.positions(tokenId);
        (uint256 principal0, uint256 principal1) = LiquidityAmounts.getAmountsForLiquidity(
            sqrtPriceX96, TickMath.getSqrtRatioAtTick(tickLower), TickMath.getSqrtRatioAtTick(tickUpper), liquidity
        );
        (uint256 fee0, uint256 fee1) = getFeeAmountsV3(tokenId);
        assertEq(underlyingAssetsAmounts[0], principal0 + (fee0 < principal0 ? fee0 : principal0));
        assertEq(underlyingAssetsAmounts[1], principal1 + (fee1 < principal1 ? fee1 : principal1));
    }

    function testFuzz_Success_GetUnderlyingAssetsAmounts_AmountIsZero(uint96 tokenId) public view {
        // Given : Zero amount
        uint256 amount = 0;

        bytes32 assetKey = bytes32(abi.encodePacked(tokenId, address(nonfungiblePositionManagerMock)));

        // When: "getUnderlyingAssetsAmounts" is called.
        (uint256[] memory underlyingAssetsAmounts, AssetValueAndRiskFactors[] memory rateUnderlyingAssetsToUsd) =
            uniV3AM.getUnderlyingAssetsAmounts(address(creditorUsd), assetKey, amount, new bytes32[](0));

        // Then: Values returned should be zero.
        assertEq(underlyingAssetsAmounts[0], 0);
        assertEq(underlyingAssetsAmounts[1], 0);
        assertEq(rateUnderlyingAssetsToUsd.length, 0);
    }
}
