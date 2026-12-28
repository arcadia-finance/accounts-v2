/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { AssetValueAndRiskFactors } from "../../../../src/libraries/AssetValuationLib.sol";
import { DefaultUniswapV4AM_Fuzz_Test } from "./_DefaultUniswapV4AM.fuzz.t.sol";
import { ERC20Mock } from "../../../utils/mocks/tokens/ERC20Mock.sol";
import { FixedPoint128 } from "../../../../lib/v4-periphery/lib/v4-core/src/libraries/FixedPoint128.sol";
import { FixedPointMathLib } from "../../../../lib/solmate/src/utils/FixedPointMathLib.sol";
import { FullMath } from "../../../../src/asset-modules/UniswapV3/libraries/FullMath.sol";
import { LiquidityAmounts } from "../../../../src/asset-modules/UniswapV3/libraries/LiquidityAmounts.sol";
import {
    LiquidityAmountsExtension
} from "../../../utils/fixtures/uniswap-v3/extensions/libraries/LiquidityAmountsExtension.sol";
import { PositionInfoLibrary } from "../../../../lib/v4-periphery/src/libraries/PositionInfoLibrary.sol";
import { TickMath } from "../../../../lib/v4-periphery/lib/v4-core/src/libraries/TickMath.sol";

/**
 * @notice Fuzz tests for the function "_getUnderlyingAssetsAmounts" of contract "DefaultUniswapV4AM".
 */
// forge-lint: disable-next-item(unsafe-typecast,divide-before-multiply)
contract GetUnderlyingAssetsAmounts_DefaultUniswapV4AM_Fuzz_Test is DefaultUniswapV4AM_Fuzz_Test {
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

    function testFuzz_Revert_GetUnderlyingAssetsAmounts_Overflow_PriceToken0(
        uint96 tokenId,
        int24 tickLower,
        int24 tickUpper,
        uint128 liquidity,
        UnderlyingAssetState memory asset0,
        UnderlyingAssetState memory asset1
    ) public {
        // Given: underlying asset decimals are equal or less than 18.
        asset0.decimals = bound(asset0.decimals, 0, 18);
        asset1.decimals = bound(asset1.decimals, 0, 18);

        ERC20Mock token0_ = new ERC20Mock("Token 0", "TOK0", uint8(asset0.decimals));
        ERC20Mock token1_ = new ERC20Mock("Token 1", "TOK1", uint8(asset1.decimals));
        if (address(token0_) > address(token1_)) {
            (token0_, token1_) = (token1_, token0_);
            (asset0, asset1) = (asset1, asset0);
        }

        // And: "rateUnderlyingAssetsToUsd" for token0_ overflows in "_getRateUnderlyingAssetsToUsd" (test-case).
        // Or: "priceXd18" overflows in "_getSqrtPriceX96" (test-case).
        // And: "usdValue" for token0_ does not overflow on cast to int256.
        if (asset1.usdValue > 0) {
            asset0.usdValue = bound(asset0.usdValue, type(uint256).max / 10 ** (46 - asset0.decimals) + 1, INT256_MAX);
        } else {
            asset0.usdValue = bound(asset0.usdValue, type(uint256).max / 10 ** 18 + 1, INT256_MAX);
        }

        // And: "rateUnderlyingAssetsToUsd" for token1_ does not overflows in "_getRateUnderlyingAssetsToUsd".
        asset1.usdValue = bound(asset1.usdValue, 0, type(uint256).max / 10 ** 18);

        // And: State is valid for pool and position.
        randomPoolKey = initializePoolV4(address(token0_), address(token1_), 1e18, address(validHook), 500, 1);
        (tickLower, tickUpper) = givenValidTicks(tickLower, tickUpper);
        liquidity = uint128(bound(liquidity, 1, type(uint128).max));
        bytes32 positionKey =
            keccak256(abi.encodePacked(address(positionManagerV4), tickLower, tickUpper, bytes32(uint256(tokenId))));
        poolManager.setPositionLiquidity(randomPoolKey.toId(), positionKey, liquidity);
        positionManagerV4.setPosition(users.owner, randomPoolKey, tickLower, tickUpper, tokenId);

        // And: Both tokens are added to the Registry.
        addAssetToArcadia(address(token0_), int256(asset0.usdValue));
        addAssetToArcadia(address(token1_), int256(asset1.usdValue));

        // When: "getUnderlyingAssetsAmounts" is called.
        // Then: The transaction overflows.
        bytes32 assetKey = bytes32(abi.encodePacked(tokenId, address(positionManagerV4)));
        vm.expectRevert(bytes(""));
        uniswapV4AM.getUnderlyingAssetsAmounts(address(creditorUsd), assetKey, 1, new bytes32[](0));
    }

    function testFuzz_Revert_GetUnderlyingAssetsAmounts_Overflow_PriceToken1(
        uint96 tokenId,
        int24 tickLower,
        int24 tickUpper,
        uint128 liquidity,
        UnderlyingAssetState memory asset0,
        UnderlyingAssetState memory asset1
    ) public {
        // Given: underlying asset decimals are equal or less than 18.
        asset0.decimals = bound(asset0.decimals, 0, 18);
        asset1.decimals = bound(asset1.decimals, 0, 18);

        ERC20Mock token0_ = new ERC20Mock("Token 0", "TOK0", uint8(asset0.decimals));
        ERC20Mock token1_ = new ERC20Mock("Token 1", "TOK1", uint8(asset1.decimals));
        if (address(token0_) > address(token1_)) {
            (token0_, token1_) = (token1_, token0_);
            (asset0, asset1) = (asset1, asset0);
        }

        // And: "priceXd18" does not overflow in "_getSqrtPriceX96".
        asset0.usdValue = bound(asset0.usdValue, 0, type(uint256).max / 10 ** (46 - asset0.decimals));

        // And: "rateUnderlyingAssetsToUsd" for token1_ overflows in "_getRateUnderlyingAssetsToUsd" (test-case).
        // And: "usdValue" for token1_ does not overflow on cast to int256.
        asset1.usdValue = bound(asset1.usdValue, type(uint256).max / 10 ** 18 + 1, INT256_MAX);

        // And: State is valid for pool and position.
        randomPoolKey = initializePoolV4(address(token0_), address(token1_), 1e18, address(validHook), 500, 1);
        (tickLower, tickUpper) = givenValidTicks(tickLower, tickUpper);
        liquidity = uint128(bound(liquidity, 1, type(uint128).max));
        bytes32 positionKey =
            keccak256(abi.encodePacked(address(positionManagerV4), tickLower, tickUpper, bytes32(uint256(tokenId))));
        poolManager.setPositionLiquidity(randomPoolKey.toId(), positionKey, liquidity);
        positionManagerV4.setPosition(users.owner, randomPoolKey, tickLower, tickUpper, tokenId);

        // And: Both tokens are added to the Registry.
        addAssetToArcadia(address(token0_), int256(asset0.usdValue));
        addAssetToArcadia(address(token1_), int256(asset1.usdValue));

        // When: "getUnderlyingAssetsAmounts" is called.
        // Then: The transaction overflows.
        bytes32 assetKey = bytes32(abi.encodePacked(tokenId, address(positionManagerV4)));
        vm.expectRevert(bytes(""));
        uniswapV4AM.getUnderlyingAssetsAmounts(address(creditorUsd), assetKey, 1, new bytes32[](0));
    }

    function testFuzz_Revert_GetUnderlyingAssetsAmounts_ZeroPriceToken0(
        uint96 tokenId,
        int24 tickLower,
        int24 tickUpper,
        uint128 liquidity,
        uint256 priceToken1
    ) public {
        // Given: A position in a pool of two tokens.
        token0 = new ERC20Mock("Token 0", "TOK0", 18);
        token1 = new ERC20Mock("Token 1", "TOK1", 18);
        (token0, token1) = address(token0) < address(token1) ? (token0, token1) : (token1, token0);
        randomPoolKey = initializePoolV4(address(token0), address(token1), 1e18, address(validHook), 500, 1);
        (tickLower, tickUpper) = givenValidTicks(tickLower, tickUpper);
        liquidity = uint128(bound(liquidity, 1, type(uint128).max));
        bytes32 positionKey =
            keccak256(abi.encodePacked(address(positionManagerV4), tickLower, tickUpper, bytes32(uint256(tokenId))));
        poolManager.setPositionLiquidity(randomPoolKey.toId(), positionKey, liquidity);
        positionManagerV4.setPosition(users.owner, randomPoolKey, tickLower, tickUpper, tokenId);

        // And: The trusted usd price of token 0 is zero.
        priceToken1 = bound(priceToken1, 1, type(uint256).max / 10 ** 18);
        addAssetToArcadia(address(token0), 0);
        addAssetToArcadia(address(token1), int256(priceToken1));

        // When: The underlying amounts of the position are calculated.
        // Then: It reverts, the principal can not be converted into token 0.
        bytes32 assetKey = bytes32(abi.encodePacked(tokenId, address(positionManagerV4)));
        vm.expectRevert(bytes(""));
        uniswapV4AM.getUnderlyingAssetsAmounts(address(creditorUsd), assetKey, 1, new bytes32[](0));
    }

    function testFuzz_Revert_GetUnderlyingAssetsAmounts_ZeroPriceToken1(
        uint96 tokenId,
        int24 tickLower,
        int24 tickUpper,
        uint128 liquidity,
        uint256 priceToken0
    ) public {
        // Given: A position in a pool of two tokens.
        token0 = new ERC20Mock("Token 0", "TOK0", 18);
        token1 = new ERC20Mock("Token 1", "TOK1", 18);
        (token0, token1) = address(token0) < address(token1) ? (token0, token1) : (token1, token0);
        randomPoolKey = initializePoolV4(address(token0), address(token1), 1e18, address(validHook), 500, 1);
        (tickLower, tickUpper) = givenValidTicks(tickLower, tickUpper);
        liquidity = uint128(bound(liquidity, 1, type(uint128).max));
        bytes32 positionKey =
            keccak256(abi.encodePacked(address(positionManagerV4), tickLower, tickUpper, bytes32(uint256(tokenId))));
        poolManager.setPositionLiquidity(randomPoolKey.toId(), positionKey, liquidity);
        positionManagerV4.setPosition(users.owner, randomPoolKey, tickLower, tickUpper, tokenId);

        // And: The trusted usd price of token 1 is zero.
        priceToken0 = bound(priceToken0, 0, type(uint256).max / 10 ** 18);
        addAssetToArcadia(address(token0), int256(priceToken0));
        addAssetToArcadia(address(token1), 0);

        // When: The underlying amounts of the position are calculated.
        // Then: It reverts, the principal can not be converted into token 1.
        bytes32 assetKey = bytes32(abi.encodePacked(tokenId, address(positionManagerV4)));
        vm.expectRevert(bytes(""));
        uniswapV4AM.getUnderlyingAssetsAmounts(address(creditorUsd), assetKey, 1, new bytes32[](0));
    }

    function testFuzz_Success_GetUnderlyingAssetsAmounts_AmountIsZero(uint96 tokenId) public view {
        // Given : Zero amount
        uint256 amount = 0;

        bytes32 assetKey = bytes32(abi.encodePacked(tokenId, address(positionManagerV4)));

        // When: "getUnderlyingAssetsAmounts" is called.
        (uint256[] memory underlyingAssetsAmounts, AssetValueAndRiskFactors[] memory rateUnderlyingAssetsToUsd) =
            uniswapV4AM.getUnderlyingAssetsAmounts(address(creditorUsd), assetKey, amount, new bytes32[](0));

        // Then: Values returned should be zero.
        assertEq(underlyingAssetsAmounts[0], 0);
        assertEq(underlyingAssetsAmounts[1], 0);
        assertEq(rateUnderlyingAssetsToUsd.length, 0);
    }

    function testFuzz_Success_GetUnderlyingAssetsAmounts(
        UnderlyingAssetState memory asset0,
        UnderlyingAssetState memory asset1,
        uint96 tokenId,
        int24 tickLower,
        int24 tickUpper,
        uint128 liquidity
    ) public {
        // Given: underlying asset decimals are between 6 and 18 decimals.
        asset0.decimals = bound(asset0.decimals, 6, 18);
        asset1.decimals = bound(asset1.decimals, 6, 18);

        ERC20Mock token0_ = new ERC20Mock("Token 0", "TOK0", uint8(asset0.decimals));
        ERC20Mock token1_ = new ERC20Mock("Token 1", "TOK1", uint8(asset1.decimals));
        if (address(token0_) > address(token1_)) {
            (token0_, token1_) = (token1_, token0_);
            (asset0, asset1) = (asset1, asset0);
        }

        // And: "priceXd18" does not overflow in "_getSqrtPriceX96".
        asset0.usdValue = bound(asset0.usdValue, 0, type(uint256).max / 10 ** (46 - asset0.decimals));

        // And: No overflow in capped fee calculation (max fee that can be considered as underlying amount to avoid bypassing max exposure)
        asset1.usdValue = bound(asset1.usdValue, 1, type(uint256).max / 10 ** (46 - asset1.decimals));

        // And: Cast to uint160 in _getSqrtPriceX96 does not overflow.
        if (asset1.usdValue > 0) {
            uint256 maxUsdValue0 = type(uint256).max / 10 ** (46 - asset0.decimals);
            uint256 maxRatio = 2 ** 128 / 10 ** asset1.decimals;
            if (maxRatio < maxUsdValue0 / asset1.usdValue / 10 ** asset0.decimals) {
                maxUsdValue0 = asset1.usdValue * maxRatio * 10 ** asset0.decimals - 1;
            }
            // And: sqrtPriceX96 is within the allowed range.
            if (asset1.usdValue < 2 ** 128) {
                uint256 ratioBound = asset1.usdValue * MAX_PRICE_RATIO;
                if (ratioBound < maxUsdValue0) maxUsdValue0 = ratioBound;
            }
            asset0.usdValue = bound(asset0.usdValue, (asset1.usdValue - 1) / 10 ** 28 + 1, maxUsdValue0);
        }

        // Calculate and check that tick current is within allowed ranges.
        uint160 sqrtPriceX96_ = uint160(calculateAndValidateRangeTickCurrent(asset0.usdValue, asset1.usdValue));

        // And: State is valid for pool and position.
        {
            randomPoolKey =
                initializePoolV4(address(token0_), address(token1_), sqrtPriceX96_, address(validHook), 500, 1);
            (tickLower, tickUpper) = givenValidTicks(tickLower, tickUpper);
            bytes32 positionKey = keccak256(
                abi.encodePacked(address(positionManagerV4), tickLower, tickUpper, bytes32(uint256(tokenId)))
            );

            // And: The amounts stay within the capped fee calculation and the principals do not overflow.
            {
                uint256 maxAmount0 = type(uint256).max / (asset0.usdValue * 10 ** (18 - asset0.decimals));
                uint256 maxAmount1 = type(uint256).max / (asset1.usdValue * 10 ** (18 - asset1.decimals));
                if (maxAmount0 > type(uint96).max - 1) maxAmount0 = type(uint96).max - 1;
                if (maxAmount1 > type(uint96).max - 1) maxAmount1 = type(uint96).max - 1;
                uint256 maxLiquidity = LiquidityAmountsExtension.getLiquidityForAmounts(
                    sqrtPriceX96_,
                    TickMath.getSqrtPriceAtTick(tickLower),
                    TickMath.getSqrtPriceAtTick(tickUpper),
                    maxAmount0,
                    maxAmount1
                );
                vm.assume(maxLiquidity > 0);
                if (maxLiquidity > type(uint128).max) maxLiquidity = type(uint128).max;
                liquidity = uint128(bound(liquidity, 1, maxLiquidity));
            }
            poolManager.setPositionLiquidity(randomPoolKey.toId(), positionKey, liquidity);
            positionManagerV4.setPosition(users.owner, randomPoolKey, tickLower, tickUpper, tokenId);
        }

        // And: Both tokens are added to the Registry.
        addAssetToArcadia(address(token0_), int256(asset0.usdValue));
        addAssetToArcadia(address(token1_), int256(asset1.usdValue));

        // When: "getUnderlyingAssetsAmounts" is called.
        uint256[] memory underlyingAssetsAmounts;
        AssetValueAndRiskFactors[] memory rateUnderlyingAssetsToUsd;
        {
            bytes32 assetKey = bytes32(abi.encodePacked(tokenId, address(positionManagerV4)));
            (underlyingAssetsAmounts, rateUnderlyingAssetsToUsd) =
                uniswapV4AM.getUnderlyingAssetsAmounts(address(creditorUsd), assetKey, 1, new bytes32[](0));
        }

        // Then: The correct "rateUnderlyingAssetsToUsd" are returned.
        uint256 expectedRateUnderlyingAssetsToUsd0 = asset0.usdValue * 10 ** (18 - asset0.decimals);
        uint256 expectedRateUnderlyingAssetsToUsd1 = asset1.usdValue * 10 ** (18 - asset1.decimals);
        assertEq(rateUnderlyingAssetsToUsd[0].assetValue, expectedRateUnderlyingAssetsToUsd0);
        assertEq(rateUnderlyingAssetsToUsd[1].assetValue, expectedRateUnderlyingAssetsToUsd1);

        // And: The correct "underlyingAssetsAmounts" rates are returned.
        uint160 sqrtPriceX96 =
            uniswapV4AM.getSqrtPriceX96(expectedRateUnderlyingAssetsToUsd0, expectedRateUnderlyingAssetsToUsd1);
        (uint256 expectedUnderlyingAssetsAmount0, uint256 expectedUnderlyingAssetsAmount1) = LiquidityAmounts.getAmountsForLiquidity(
            sqrtPriceX96, TickMath.getSqrtPriceAtTick(tickLower), TickMath.getSqrtPriceAtTick(tickUpper), liquidity
        );
        assertEq(underlyingAssetsAmounts[0], expectedUnderlyingAssetsAmount0);
        assertEq(underlyingAssetsAmounts[1], expectedUnderlyingAssetsAmount1);
    }

    function testFuzz_Success_GetUnderlyingAssetsAmounts_NativeToken(
        UnderlyingAssetState memory asset0,
        UnderlyingAssetState memory asset1,
        uint96 tokenId,
        int24 tickLower,
        int24 tickUpper,
        uint128 liquidity
    ) public {
        // Given: underlying asset decimals are between 6 and 18 decimals.
        asset0.decimals = 18;
        asset1.decimals = bound(asset1.decimals, 6, 18);

        ERC20Mock token1_ = new ERC20Mock("Token 1", "TOK1", uint8(asset1.decimals));

        // And: "priceXd18" does not overflow in "_getSqrtPriceX96".
        asset0.usdValue = bound(asset0.usdValue, 0, type(uint256).max / 10 ** (46 - asset0.decimals));

        // And: No overflow in capped fee calculation (max fee that can be considered as underlying amount to avoid bypassing max exposure)
        asset1.usdValue = bound(asset1.usdValue, 1, type(uint256).max / 10 ** (46 - asset1.decimals));

        // And: Cast to uint160 in _getSqrtPriceX96 does not overflow.
        if (asset1.usdValue > 0) {
            uint256 maxUsdValue0 = type(uint256).max / 10 ** (46 - asset0.decimals);
            uint256 maxRatio = 2 ** 128 / 10 ** asset1.decimals;
            if (maxRatio < maxUsdValue0 / asset1.usdValue / 10 ** asset0.decimals) {
                maxUsdValue0 = asset1.usdValue * maxRatio * 10 ** asset0.decimals - 1;
            }
            // And: sqrtPriceX96 is within the allowed range.
            if (asset1.usdValue < 2 ** 128) {
                uint256 ratioBound = asset1.usdValue * MAX_PRICE_RATIO;
                if (ratioBound < maxUsdValue0) maxUsdValue0 = ratioBound;
            }
            asset0.usdValue = bound(asset0.usdValue, (asset1.usdValue - 1) / 10 ** 28 + 1, maxUsdValue0);
        }

        // Calculate and check that tick current is within allowed ranges.
        uint160 sqrtPriceX96_ = uint160(calculateAndValidateRangeTickCurrent(asset0.usdValue, asset1.usdValue));

        // And: State is valid for pool and position.
        {
            randomPoolKey = initializePoolV4(address(0), address(token1_), sqrtPriceX96_, address(validHook), 500, 1);
            (tickLower, tickUpper) = givenValidTicks(tickLower, tickUpper);
            bytes32 positionKey = keccak256(
                abi.encodePacked(address(positionManagerV4), tickLower, tickUpper, bytes32(uint256(tokenId)))
            );

            // And: The amounts stay within the capped fee calculation and the principals do not overflow.
            {
                uint256 maxAmount0 = type(uint256).max / (asset0.usdValue * 10 ** (18 - asset0.decimals));
                uint256 maxAmount1 = type(uint256).max / (asset1.usdValue * 10 ** (18 - asset1.decimals));
                if (maxAmount0 > type(uint96).max - 1) maxAmount0 = type(uint96).max - 1;
                if (maxAmount1 > type(uint96).max - 1) maxAmount1 = type(uint96).max - 1;
                uint256 maxLiquidity = LiquidityAmountsExtension.getLiquidityForAmounts(
                    sqrtPriceX96_,
                    TickMath.getSqrtPriceAtTick(tickLower),
                    TickMath.getSqrtPriceAtTick(tickUpper),
                    maxAmount0,
                    maxAmount1
                );
                vm.assume(maxLiquidity > 0);
                if (maxLiquidity > type(uint128).max) maxLiquidity = type(uint128).max;
                liquidity = uint128(bound(liquidity, 1, maxLiquidity));
            }
            poolManager.setPositionLiquidity(randomPoolKey.toId(), positionKey, liquidity);
            positionManagerV4.setPosition(users.owner, randomPoolKey, tickLower, tickUpper, tokenId);
        }

        // And: Both tokens are added to the Registry.
        addNativeTokenToArcadia(address(0), int256(asset0.usdValue));
        addAssetToArcadia(address(token1_), int256(asset1.usdValue));

        // When: "getUnderlyingAssetsAmounts" is called.
        uint256[] memory underlyingAssetsAmounts;
        AssetValueAndRiskFactors[] memory rateUnderlyingAssetsToUsd;
        {
            bytes32 assetKey = bytes32(abi.encodePacked(tokenId, address(positionManagerV4)));
            (underlyingAssetsAmounts, rateUnderlyingAssetsToUsd) =
                uniswapV4AM.getUnderlyingAssetsAmounts(address(creditorUsd), assetKey, 1, new bytes32[](0));
        }

        // Then: The correct "rateUnderlyingAssetsToUsd" are returned.
        uint256 expectedRateUnderlyingAssetsToUsd0 = asset0.usdValue * 10 ** (18 - asset0.decimals);
        uint256 expectedRateUnderlyingAssetsToUsd1 = asset1.usdValue * 10 ** (18 - asset1.decimals);
        assertEq(rateUnderlyingAssetsToUsd[0].assetValue, expectedRateUnderlyingAssetsToUsd0);
        assertEq(rateUnderlyingAssetsToUsd[1].assetValue, expectedRateUnderlyingAssetsToUsd1);

        // And: The correct "underlyingAssetsAmounts" rates are returned.
        uint160 sqrtPriceX96 =
            uniswapV4AM.getSqrtPriceX96(expectedRateUnderlyingAssetsToUsd0, expectedRateUnderlyingAssetsToUsd1);
        (uint256 expectedUnderlyingAssetsAmount0, uint256 expectedUnderlyingAssetsAmount1) = LiquidityAmounts.getAmountsForLiquidity(
            sqrtPriceX96, TickMath.getSqrtPriceAtTick(tickLower), TickMath.getSqrtPriceAtTick(tickUpper), liquidity
        );
        assertEq(underlyingAssetsAmounts[0], expectedUnderlyingAssetsAmount0);
        assertEq(underlyingAssetsAmounts[1], expectedUnderlyingAssetsAmount1);
    }

    function testFuzz_Success_GetUnderlyingAssetsAmounts_PoolPriceMoved(
        uint128 liquidity,
        int24 tickLower,
        int24 tickUpper,
        uint256 priceToken0,
        uint256 priceToken1,
        int24 tickCurrent
    ) public {
        // Given: A position in a pool of two tokens with a trusted usd price.
        token0 = new ERC20Mock("Token 0", "TOK0", 18);
        token1 = new ERC20Mock("Token 1", "TOK1", 18);
        (token0, token1) = address(token0) < address(token1) ? (token0, token1) : (token1, token0);
        (priceToken0, priceToken1) = givenValidPrices(priceToken0, priceToken1);
        addAssetToArcadia(address(token0), int256(priceToken0));
        addAssetToArcadia(address(token1), int256(priceToken1));
        (uint256 tokenId, uint256 principal0, uint256 principal1,) =
            givenValidPosition(liquidity, tickLower, tickUpper, priceToken0, priceToken1, 0);

        // And: The price of the pool moves away from the trusted price.
        tickCurrent = int24(bound(tickCurrent, TickMath.MIN_TICK, TickMath.MAX_TICK - 1));
        poolManager.setCurrentPrice(randomPoolKey.toId(), tickCurrent, TickMath.getSqrtPriceAtTick(tickCurrent));

        // When: The underlying amounts of the position are calculated.
        bytes32 assetKey = bytes32(abi.encodePacked(uint96(tokenId), address(positionManagerV4)));
        (uint256[] memory underlyingAssetsAmounts,) =
            uniswapV4AM.getUnderlyingAssetsAmounts(address(creditorUsd), assetKey, 1, new bytes32[](0));

        // Then: The amounts are those at the trusted price.
        assertEq(underlyingAssetsAmounts[0], principal0);
        assertEq(underlyingAssetsAmounts[1], principal1);
    }

    function testFuzz_Success_GetUnderlyingAssetsAmounts_getFeeAmounts_NotCapped(
        UnderlyingAssetState memory asset0,
        UnderlyingAssetState memory asset1,
        uint96 tokenId,
        uint128 liquidity,
        int24 tickLower,
        int24 tickUpper,
        FeeGrowth memory feeData
    ) public {
        // Given: underlying asset decimals are between 6 and 18 decimals.
        asset0.decimals = bound(asset0.decimals, 6, 18);
        asset1.decimals = bound(asset1.decimals, 6, 18);

        token0 = new ERC20Mock("Token 0", "TOK0", uint8(asset0.decimals));
        token1 = new ERC20Mock("Token 1", "TOK1", uint8(asset1.decimals));
        if (address(token0) > address(token1)) {
            (token0, token1) = (token1, token0);
            (asset0, asset1) = (asset1, asset0);
        }

        // And: Reasonable prices.
        asset0.usdValue = bound(asset0.usdValue, 0, type(uint128).max / 10 ** (46 - asset0.decimals));

        // And: No overflow in capped fee calculation (max fee that can be considered as underlying amount to avoid bypassing max exposure)
        uint256 maxUsdValue1 = type(uint128).max / 10 ** (46 - asset1.decimals);
        vm.assume(maxUsdValue1 > 0);
        asset1.usdValue = bound(asset1.usdValue, 1, maxUsdValue1);

        // And: Cast to uint160 in _getSqrtPriceX96 does not overflow.
        if (asset1.usdValue > 0) {
            uint256 maxUsdValue0 = type(uint256).max / 10 ** (46 - asset0.decimals);
            uint256 maxRatio = 2 ** 128 / 10 ** asset1.decimals;
            if (maxRatio < maxUsdValue0 / asset1.usdValue / 10 ** asset0.decimals) {
                maxUsdValue0 = asset1.usdValue * maxRatio * 10 ** asset0.decimals - 1;
            }
            // And: sqrtPriceX96 is within the allowed range.
            if (asset1.usdValue < 2 ** 128) {
                uint256 ratioBound = asset1.usdValue * MAX_PRICE_RATIO;
                if (ratioBound < maxUsdValue0) maxUsdValue0 = ratioBound;
            }
            asset0.usdValue = bound(asset0.usdValue, (asset1.usdValue - 1) / 10 ** 28 + 1, maxUsdValue0);
        }

        // Calculate and check that tick current is within allowed ranges.
        {
            uint160 sqrtPriceX96_ = uint160(calculateAndValidateRangeTickCurrent(asset0.usdValue, asset1.usdValue));

            // And: State is valid for pool and position.
            randomPoolKey =
                initializePoolV4(address(token0), address(token1), sqrtPriceX96_, address(validHook), 500, 1);
            (tickLower, tickUpper) = givenValidTicks(tickLower, tickUpper);
            bytes32 positionKey = keccak256(
                abi.encodePacked(address(positionManagerV4), tickLower, tickUpper, bytes32(uint256(tokenId)))
            );

            // And: The amounts stay within the capped fee calculation.
            {
                uint256 maxLiquidity = LiquidityAmountsExtension.getLiquidityForAmounts(
                    sqrtPriceX96_,
                    TickMath.getSqrtPriceAtTick(tickLower),
                    TickMath.getSqrtPriceAtTick(tickUpper),
                    type(uint96).max - 1,
                    type(uint96).max - 1
                );
                vm.assume(maxLiquidity > 0);
                if (maxLiquidity > type(uint128).max) maxLiquidity = type(uint128).max;
                liquidity = uint128(bound(liquidity, 1, maxLiquidity));
            }
            poolManager.setPositionLiquidity(randomPoolKey.toId(), positionKey, liquidity);
            positionManagerV4.setPosition(users.owner, randomPoolKey, tickLower, tickUpper, tokenId);
        }

        // And: Both tokens are added to the Registry.
        addAssetToArcadia(address(token0), int256(asset0.usdValue));
        addAssetToArcadia(address(token1), int256(asset1.usdValue));

        uint256 principleInAmount0;
        uint256 principleInAmount1;
        uint256[] memory underlyingAssetsAmounts;
        {
            {
                AssetValueAndRiskFactors[] memory rateUnderlyingAssetsToUsd;
                {
                    bytes32 assetKey = bytes32(abi.encodePacked(tokenId, address(positionManagerV4)));
                    (underlyingAssetsAmounts, rateUnderlyingAssetsToUsd) =
                        uniswapV4AM.getUnderlyingAssetsAmounts(address(creditorUsd), assetKey, 1, new bytes32[](0));
                }

                principleInAmount0 = underlyingAssetsAmounts[0] + underlyingAssetsAmounts[1]
                    * rateUnderlyingAssetsToUsd[1].assetValue / rateUnderlyingAssetsToUsd[0].assetValue;
                principleInAmount1 = underlyingAssetsAmounts[1] + underlyingAssetsAmounts[0]
                    * rateUnderlyingAssetsToUsd[0].assetValue / rateUnderlyingAssetsToUsd[1].assetValue;
            }

            // And : Fee is not capped.
            feeData.desiredFee0 = bound(feeData.desiredFee0, 0, principleInAmount0);
            feeData.desiredFee1 = bound(feeData.desiredFee1, 0, principleInAmount1);

            // And : Calculate expected feeGrowth difference in order to obtain desired fee
            // (fee * Q128) / liquidity = diff in Q128.
            {
                uint256 feeGrowthDiff0X128 = feeData.desiredFee0.mulDivDown(FixedPoint128.Q128, liquidity);
                feeData.upperFeeGrowthOutside0X128 =
                    bound(feeData.upperFeeGrowthOutside0X128, 0, type(uint256).max - feeGrowthDiff0X128);
                feeData.lowerFeeGrowthOutside0X128 = feeData.upperFeeGrowthOutside0X128 + feeGrowthDiff0X128;
            }

            {
                feeData.desiredFee1 = bound(feeData.desiredFee1, 0, type(uint256).max / FixedPoint128.Q128);
                uint256 feeGrowthDiff1X128 = feeData.desiredFee1.mulDivDown(FixedPoint128.Q128, liquidity);
                feeData.upperFeeGrowthOutside1X128 =
                    bound(feeData.upperFeeGrowthOutside1X128, 0, type(uint256).max - feeGrowthDiff1X128);
                feeData.lowerFeeGrowthOutside1X128 = feeData.upperFeeGrowthOutside1X128 + feeGrowthDiff1X128;
            }

            poolManager.setFeeGrowthOutside(
                randomPoolKey.toId(),
                tickLower,
                tickUpper,
                feeData.lowerFeeGrowthOutside0X128,
                feeData.upperFeeGrowthOutside0X128,
                feeData.lowerFeeGrowthOutside1X128,
                feeData.upperFeeGrowthOutside1X128
            );
        }

        (uint256 fee0, uint256 fee1) = uniswapV4AM.getFeeAmounts(
            tokenId,
            randomPoolKey.toId(),
            PositionInfoLibrary.initialize(randomPoolKey, tickLower, tickUpper),
            liquidity
        );
        vm.assume(fee0 < principleInAmount0);
        vm.assume(fee1 < principleInAmount1);

        // When: "getUnderlyingAssetsAmounts" is called.
        uint256[] memory underlyingAssetsAmounts_;
        {
            bytes32 assetKey = bytes32(abi.encodePacked(tokenId, address(positionManagerV4)));
            (underlyingAssetsAmounts_,) =
                uniswapV4AM.getUnderlyingAssetsAmounts(address(creditorUsd), assetKey, 1, new bytes32[](0));
        }

        // And: The correct "underlyingAssetsAmounts" rates are returned.
        assertEq(underlyingAssetsAmounts_[0], underlyingAssetsAmounts[0] + fee0);
        assertEq(underlyingAssetsAmounts_[1], underlyingAssetsAmounts[1] + fee1);
    }

    function testFuzz_Success_GetUnderlyingAssetsAmounts_getFeeAmounts_Capped(
        UnderlyingAssetState memory asset0,
        UnderlyingAssetState memory asset1,
        uint96 tokenId,
        uint128 liquidity,
        int24 tickLower,
        int24 tickUpper,
        FeeGrowth memory feeData
    ) public {
        // Given: underlying asset decimals are between 6 and 18 decimals.
        asset0.decimals = bound(asset0.decimals, 6, 18);
        asset1.decimals = bound(asset1.decimals, 6, 18);

        token0 = new ERC20Mock("Token 0", "TOK0", uint8(asset0.decimals));
        token1 = new ERC20Mock("Token 1", "TOK1", uint8(asset1.decimals));
        if (address(token0) > address(token1)) {
            (token0, token1) = (token1, token0);
            (asset0, asset1) = (asset1, asset0);
        }

        // And: Reasonable prices.
        asset0.usdValue = bound(asset0.usdValue, 0, type(uint128).max / 10 ** (46 - asset0.decimals));

        // And: No overflow in capped fee calculation (max fee that can be considered as underlying amount to avoid bypassing max exposure)
        uint256 maxUsdValue1 = type(uint128).max / 10 ** (46 - asset1.decimals);
        vm.assume(maxUsdValue1 > 0);
        asset1.usdValue = bound(asset1.usdValue, 1, maxUsdValue1);

        // And: Cast to uint160 in _getSqrtPriceX96 does not overflow.
        if (asset1.usdValue > 0) {
            uint256 maxUsdValue0 = type(uint256).max / 10 ** (46 - asset0.decimals);
            uint256 maxRatio = 2 ** 128 / 10 ** asset1.decimals;
            if (maxRatio < maxUsdValue0 / asset1.usdValue / 10 ** asset0.decimals) {
                maxUsdValue0 = asset1.usdValue * maxRatio * 10 ** asset0.decimals - 1;
            }
            // And: sqrtPriceX96 is within the allowed range.
            if (asset1.usdValue < 2 ** 128) {
                uint256 ratioBound = asset1.usdValue * MAX_PRICE_RATIO;
                if (ratioBound < maxUsdValue0) maxUsdValue0 = ratioBound;
            }
            asset0.usdValue = bound(asset0.usdValue, (asset1.usdValue - 1) / 10 ** 28 + 1, maxUsdValue0);
        }

        // Calculate and check that tick current is within allowed ranges.
        {
            uint160 sqrtPriceX96_ = uint160(calculateAndValidateRangeTickCurrent(asset0.usdValue, asset1.usdValue));

            // And: State is valid for pool and position.
            randomPoolKey =
                initializePoolV4(address(token0), address(token1), sqrtPriceX96_, address(validHook), 500, 1);
            (tickLower, tickUpper) = givenValidTicks(tickLower, tickUpper);
            bytes32 positionKey = keccak256(
                abi.encodePacked(address(positionManagerV4), tickLower, tickUpper, bytes32(uint256(tokenId)))
            );

            // And: The amounts stay within the capped fee calculation.
            {
                uint256 maxLiquidity = LiquidityAmountsExtension.getLiquidityForAmounts(
                    sqrtPriceX96_,
                    TickMath.getSqrtPriceAtTick(tickLower),
                    TickMath.getSqrtPriceAtTick(tickUpper),
                    type(uint96).max - 1,
                    type(uint96).max - 1
                );
                vm.assume(maxLiquidity > 0);
                if (maxLiquidity > type(uint128).max) maxLiquidity = type(uint128).max;
                liquidity = uint128(bound(liquidity, 1, maxLiquidity));
            }
            poolManager.setPositionLiquidity(randomPoolKey.toId(), positionKey, liquidity);
            positionManagerV4.setPosition(users.owner, randomPoolKey, tickLower, tickUpper, tokenId);
        }

        // And: Both tokens are added to the Registry.
        addAssetToArcadia(address(token0), int256(asset0.usdValue));
        addAssetToArcadia(address(token1), int256(asset1.usdValue));

        uint256 principleInAmount0;
        uint256 principleInAmount1;
        uint256[] memory underlyingAssetsAmounts;
        {
            {
                AssetValueAndRiskFactors[] memory rateUnderlyingAssetsToUsd;
                {
                    bytes32 assetKey = bytes32(abi.encodePacked(tokenId, address(positionManagerV4)));
                    (underlyingAssetsAmounts, rateUnderlyingAssetsToUsd) =
                        uniswapV4AM.getUnderlyingAssetsAmounts(address(creditorUsd), assetKey, 1, new bytes32[](0));
                }

                principleInAmount0 = underlyingAssetsAmounts[0] + underlyingAssetsAmounts[1]
                    * rateUnderlyingAssetsToUsd[1].assetValue / rateUnderlyingAssetsToUsd[0].assetValue;
                principleInAmount1 = underlyingAssetsAmounts[1] + underlyingAssetsAmounts[0]
                    * rateUnderlyingAssetsToUsd[0].assetValue / rateUnderlyingAssetsToUsd[1].assetValue;
            }

            // And : Fee is not capped.
            vm.assume(principleInAmount0 < type(uint112).max);
            vm.assume(principleInAmount1 < type(uint112).max);
            feeData.desiredFee0 = bound(feeData.desiredFee0, principleInAmount0, type(uint112).max);
            feeData.desiredFee1 = bound(feeData.desiredFee1, principleInAmount1, type(uint112).max);

            // And : Calculate expected feeGrowth difference in order to obtain desired fee
            // (fee * Q128) / liquidity = diff in Q128.
            {
                uint256 feeGrowthDiff0X128 = feeData.desiredFee0.mulDivDown(FixedPoint128.Q128, liquidity);
                feeData.upperFeeGrowthOutside0X128 =
                    bound(feeData.upperFeeGrowthOutside0X128, 0, type(uint256).max - feeGrowthDiff0X128);
                feeData.lowerFeeGrowthOutside0X128 = feeData.upperFeeGrowthOutside0X128 + feeGrowthDiff0X128;
            }

            {
                uint256 feeGrowthDiff1X128 = feeData.desiredFee1.mulDivDown(FixedPoint128.Q128, liquidity);
                feeData.upperFeeGrowthOutside1X128 =
                    bound(feeData.upperFeeGrowthOutside1X128, 0, type(uint256).max - feeGrowthDiff1X128);
                feeData.lowerFeeGrowthOutside1X128 = feeData.upperFeeGrowthOutside1X128 + feeGrowthDiff1X128;
            }

            poolManager.setFeeGrowthOutside(
                randomPoolKey.toId(),
                tickLower,
                tickUpper,
                feeData.lowerFeeGrowthOutside0X128,
                feeData.upperFeeGrowthOutside0X128,
                feeData.lowerFeeGrowthOutside1X128,
                feeData.upperFeeGrowthOutside1X128
            );
        }

        (uint256 fee0, uint256 fee1) = uniswapV4AM.getFeeAmounts(
            tokenId,
            randomPoolKey.toId(),
            PositionInfoLibrary.initialize(randomPoolKey, tickLower, tickUpper),
            liquidity
        );
        vm.assume(fee0 >= principleInAmount0);
        vm.assume(fee1 >= principleInAmount1);

        // When: "getUnderlyingAssetsAmounts" is called.
        uint256[] memory underlyingAssetsAmounts_;
        {
            bytes32 assetKey = bytes32(abi.encodePacked(tokenId, address(positionManagerV4)));
            (underlyingAssetsAmounts_,) =
                uniswapV4AM.getUnderlyingAssetsAmounts(address(creditorUsd), assetKey, 1, new bytes32[](0));
        }

        // And: The correct "underlyingAssetsAmounts" rates are returned.
        assertEq(underlyingAssetsAmounts_[0], underlyingAssetsAmounts[0] + principleInAmount0);
        assertEq(underlyingAssetsAmounts_[1], underlyingAssetsAmounts[1] + principleInAmount1);
    }

    function testFuzz_Success_GetUnderlyingAssetsAmounts_getFeeAmounts_OnlyToken0Capped(
        int24 tickLower,
        int24 tickUpper,
        uint256 priceToken0,
        uint256 priceToken1,
        uint256 feeGrowth0X128,
        uint256 feeGrowth1X128,
        uint128 liquidity
    ) public {
        // Given: A position in a pool of two tokens with a trusted usd price.
        token0 = new ERC20Mock("Token 0", "TOK0", 18);
        token1 = new ERC20Mock("Token 1", "TOK1", 18);
        (token0, token1) = address(token0) < address(token1) ? (token0, token1) : (token1, token0);
        (priceToken0, priceToken1) = givenValidPrices(priceToken0, priceToken1);
        addAssetToArcadia(address(token0), int256(priceToken0));
        addAssetToArcadia(address(token1), int256(priceToken1));
        (uint256 tokenId, uint256 principal0, uint256 principal1, bytes32 positionKey) =
            givenValidPosition(liquidity, tickLower, tickUpper, priceToken0, priceToken1, 0);
        liquidity = stateView.getPositionLiquidity(randomPoolKey.toId(), positionKey);

        // And: The fees of token 0 exceed the full principal in token 0, those of token 1 do not.
        uint256 maxFee0 = principal0 + principal1 * priceToken1 / priceToken0;
        uint256 maxFee1 = principal1 + principal0 * priceToken0 / priceToken1;
        feeGrowth0X128 =
            bound(feeGrowth0X128, FullMath.mulDiv(maxFee0 + 1, FixedPoint128.Q128, liquidity) + 1, type(uint256).max);
        feeGrowth1X128 = bound(feeGrowth1X128, 0, FullMath.mulDiv(maxFee1, FixedPoint128.Q128, liquidity));
        unchecked {
            poolManager.setFeeGrowthInsideLast(
                randomPoolKey.toId(), positionKey, 0 - feeGrowth0X128, 0 - feeGrowth1X128
            );
        }

        // When: The underlying amounts of the position are calculated.
        bytes32 assetKey = bytes32(abi.encodePacked(uint96(tokenId), address(positionManagerV4)));
        (uint256[] memory underlyingAssetsAmounts,) =
            uniswapV4AM.getUnderlyingAssetsAmounts(address(creditorUsd), assetKey, 1, new bytes32[](0));

        // Then: Only the fees of token 0 are capped, at the principal converted into token 0.
        uint256 fee1 = FullMath.mulDiv(feeGrowth1X128, liquidity, FixedPoint128.Q128);
        assertEq(underlyingAssetsAmounts[0], principal0 + maxFee0);
        assertEq(underlyingAssetsAmounts[1], principal1 + fee1);
    }

    function testFuzz_Success_GetUnderlyingAssetsAmounts_getFeeAmounts_OnlyToken1Capped(
        int24 tickLower,
        int24 tickUpper,
        uint256 priceToken0,
        uint256 priceToken1,
        uint256 feeGrowth0X128,
        uint256 feeGrowth1X128,
        uint128 liquidity
    ) public {
        // Given: A position in a pool of two tokens with a trusted usd price.
        token0 = new ERC20Mock("Token 0", "TOK0", 18);
        token1 = new ERC20Mock("Token 1", "TOK1", 18);
        (token0, token1) = address(token0) < address(token1) ? (token0, token1) : (token1, token0);
        (priceToken0, priceToken1) = givenValidPrices(priceToken0, priceToken1);
        addAssetToArcadia(address(token0), int256(priceToken0));
        addAssetToArcadia(address(token1), int256(priceToken1));
        (uint256 tokenId, uint256 principal0, uint256 principal1, bytes32 positionKey) =
            givenValidPosition(liquidity, tickLower, tickUpper, priceToken0, priceToken1, 0);
        liquidity = stateView.getPositionLiquidity(randomPoolKey.toId(), positionKey);

        // And: The fees of token 1 exceed the full principal in token 1, those of token 0 do not.
        uint256 maxFee0 = principal0 + principal1 * priceToken1 / priceToken0;
        uint256 maxFee1 = principal1 + principal0 * priceToken0 / priceToken1;
        feeGrowth1X128 =
            bound(feeGrowth1X128, FullMath.mulDiv(maxFee1 + 1, FixedPoint128.Q128, liquidity) + 1, type(uint256).max);
        feeGrowth0X128 = bound(feeGrowth0X128, 0, FullMath.mulDiv(maxFee0, FixedPoint128.Q128, liquidity));
        unchecked {
            poolManager.setFeeGrowthInsideLast(
                randomPoolKey.toId(), positionKey, 0 - feeGrowth0X128, 0 - feeGrowth1X128
            );
        }

        // When: The underlying amounts of the position are calculated.
        bytes32 assetKey = bytes32(abi.encodePacked(uint96(tokenId), address(positionManagerV4)));
        (uint256[] memory underlyingAssetsAmounts,) =
            uniswapV4AM.getUnderlyingAssetsAmounts(address(creditorUsd), assetKey, 1, new bytes32[](0));

        // Then: Only the fees of token 1 are capped, at the principal converted into token 1.
        uint256 fee0 = FullMath.mulDiv(feeGrowth0X128, liquidity, FixedPoint128.Q128);
        assertEq(underlyingAssetsAmounts[1], principal1 + maxFee1);
        assertEq(underlyingAssetsAmounts[0], principal0 + fee0);
    }
}
