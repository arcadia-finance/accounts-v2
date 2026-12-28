/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { AssetValueAndRiskFactors } from "../../../../src/libraries/AssetValuationLib.sol";
import { ERC20Mock } from "../../../utils/mocks/tokens/ERC20Mock.sol";
import { ICLPoolExtension } from "../../../utils/fixtures/slipstream/extensions/interfaces/ICLPoolExtension.sol";
import { ICLSwapRouter } from "../../../utils/fixtures/slipstream/interfaces/ICLSwapRouter.sol";
import { LiquidityAmounts } from "../../../../src/asset-modules/UniswapV3/libraries/LiquidityAmounts.sol";
import { Metadex03CLAM_Fuzz_Test } from "./_Metadex03CLAM.fuzz.t.sol";
import { Metadex03CLSwapRouterFixture } from "../../../utils/fixtures/metadex03/Metadex03CLSwapRouter.f.sol";
import { NonfungiblePositionManagerMock } from "../../../utils/mocks/Slipstream/NonfungiblePositionManager.sol";
import { TickMath } from "../../../../src/asset-modules/UniswapV3/libraries/TickMath.sol";

/**
 * @notice Fuzz tests for the function "_getUnderlyingAssetsAmounts" of contract "Metadex03CLAM".
 */
// forge-lint: disable-next-item(unsafe-typecast)
contract GetUnderlyingAssetsAmounts_Metadex03CLAM_Fuzz_Test is Metadex03CLAM_Fuzz_Test, Metadex03CLSwapRouterFixture {
    /* ///////////////////////////////////////////////////////////////
                              SETUP
    /////////////////////////////////////////////////////////////// */

    function setUp() public override {
        Metadex03CLAM_Fuzz_Test.setUp();

        deployMetadex03CLAM(address(nonfungiblePositionManagerMock));
        deployMetadex03SwapRouter(address(metadex03CLFactory), address(weth9));
    }

    /*//////////////////////////////////////////////////////////////
                              TESTS
    //////////////////////////////////////////////////////////////*/

    function testFuzz_Revert_getUnderlyingAssetsAmounts_Overflow_PriceToken0(
        uint96 tokenId,
        int24 tickCurrent,
        NonfungiblePositionManagerMock.Position memory position,
        UnderlyingAssetState memory asset0,
        UnderlyingAssetState memory asset1
    ) public {
        // Given: Two underlying tokens, sorted the way the pool sorts them.
        asset0.decimals = bound(asset0.decimals, 0, 18);
        asset1.decimals = bound(asset1.decimals, 0, 18);
        ERC20Mock token0 = new ERC20Mock("Token 0", "TOK0", uint8(asset0.decimals));
        ERC20Mock token1 = new ERC20Mock("Token 1", "TOK1", uint8(asset1.decimals));
        if (address(token0) > address(token1)) {
            (token0, token1) = (token1, token0);
            (asset0, asset1) = (asset1, asset0);
        }

        // And: The usd rate of token1 stays within its unit correction.
        asset1.usdValue = bound(asset1.usdValue, 1, type(uint256).max / 10 ** 18);

        // And: The usd rate of token0 is too large to convert into a relative price.
        asset0.usdValue = bound(asset0.usdValue, type(uint256).max / 10 ** (46 - asset0.decimals) + 1, INT256_MAX);

        // And: Both underlying tokens are allowed assets with that usd rate.
        addAssetToArcadia(address(token0), int256(asset0.usdValue));
        addAssetToArcadia(address(token1), int256(asset1.usdValue));

        // And: A valid position in an initialised pool of both tokens.
        position = givenValidPosition(position);
        tickCurrent = int24(bound(tickCurrent, TickMath.MIN_TICK, TickMath.MAX_TICK - 1));
        ICLPoolExtension pool =
            createPoolMetadex03CL(address(token0), address(token1), 1, TickMath.getSqrtRatioAtTick(tickCurrent), 300);
        nonfungiblePositionManagerMock.setPosition(address(pool), tokenId, position);

        // When: The underlying asset amounts of the position are calculated.
        // Then: It reverts.
        vm.expectRevert(bytes(""));
        metadex03CLAM.getUnderlyingAssetsAmounts(
            address(creditorUsd),
            bytes32(abi.encodePacked(tokenId, address(nonfungiblePositionManagerMock))),
            1,
            new bytes32[](0)
        );
    }

    function testFuzz_Revert_getUnderlyingAssetsAmounts_Overflow_PriceToken1(
        uint96 tokenId,
        int24 tickCurrent,
        NonfungiblePositionManagerMock.Position memory position,
        UnderlyingAssetState memory asset0,
        UnderlyingAssetState memory asset1
    ) public {
        // Given: Two underlying tokens, sorted the way the pool sorts them.
        asset0.decimals = bound(asset0.decimals, 0, 18);
        asset1.decimals = bound(asset1.decimals, 0, 18);
        ERC20Mock token0 = new ERC20Mock("Token 0", "TOK0", uint8(asset0.decimals));
        ERC20Mock token1 = new ERC20Mock("Token 1", "TOK1", uint8(asset1.decimals));
        if (address(token0) > address(token1)) {
            (token0, token1) = (token1, token0);
            (asset0, asset1) = (asset1, asset0);
        }

        // And: The usd rate of token0 is small enough to convert into a relative price.
        asset0.usdValue = bound(asset0.usdValue, 0, type(uint256).max / 10 ** (46 - asset0.decimals));

        // And: The usd rate of token1 is too large for its unit correction.
        asset1.usdValue = bound(asset1.usdValue, type(uint256).max / 10 ** 18 + 1, INT256_MAX);

        // And: Both underlying tokens are allowed assets with that usd rate.
        addAssetToArcadia(address(token0), int256(asset0.usdValue));
        addAssetToArcadia(address(token1), int256(asset1.usdValue));

        // And: A valid position in an initialised pool of both tokens.
        position = givenValidPosition(position);
        tickCurrent = int24(bound(tickCurrent, TickMath.MIN_TICK, TickMath.MAX_TICK - 1));
        ICLPoolExtension pool =
            createPoolMetadex03CL(address(token0), address(token1), 1, TickMath.getSqrtRatioAtTick(tickCurrent), 300);
        nonfungiblePositionManagerMock.setPosition(address(pool), tokenId, position);

        // When: The underlying asset amounts of the position are calculated.
        // Then: It reverts.
        vm.expectRevert(bytes(""));
        metadex03CLAM.getUnderlyingAssetsAmounts(
            address(creditorUsd),
            bytes32(abi.encodePacked(tokenId, address(nonfungiblePositionManagerMock))),
            1,
            new bytes32[](0)
        );
    }

    function testFuzz_Success_getUnderlyingAssetsAmounts_AmountIsZero(uint96 tokenId) public view {
        // Given: The Account holds no amount of the position.

        // When: The underlying asset amounts of the position are calculated.
        (uint256[] memory underlyingAssetsAmounts, AssetValueAndRiskFactors[] memory rateUnderlyingAssetsToUsd) = metadex03CLAM.getUnderlyingAssetsAmounts(
            address(creditorUsd),
            bytes32(abi.encodePacked(tokenId, address(nonfungiblePositionManagerMock))),
            0,
            new bytes32[](0)
        );

        // Then: Both underlying amounts are zero and no rates are returned.
        assertEq(underlyingAssetsAmounts[0], 0);
        assertEq(underlyingAssetsAmounts[1], 0);
        assertEq(rateUnderlyingAssetsToUsd.length, 0);
    }

    function testFuzz_Success_getUnderlyingAssetsAmounts(
        uint96 tokenId,
        int24 tickCurrent,
        UnderlyingAssetState memory asset0,
        UnderlyingAssetState memory asset1,
        NonfungiblePositionManagerMock.Position memory position
    ) public {
        // Given: Two underlying tokens, sorted the way the pool sorts them.
        asset0.decimals = bound(asset0.decimals, 0, 18);
        asset1.decimals = bound(asset1.decimals, 0, 18);
        ERC20Mock token0 = new ERC20Mock("Token 0", "TOK0", uint8(asset0.decimals));
        ERC20Mock token1 = new ERC20Mock("Token 1", "TOK1", uint8(asset1.decimals));
        if (address(token0) > address(token1)) {
            (token0, token1) = (token1, token0);
            (asset0, asset1) = (asset1, asset0);
        }

        // And: Both usd rates convert into a relative price that fits a sqrtPriceX96.
        asset0.usdValue = bound(asset0.usdValue, 0, type(uint256).max / 10 ** (46 - asset0.decimals));
        asset1.usdValue = bound(asset1.usdValue, 0, type(uint256).max / 10 ** 18);
        if (asset1.usdValue > 0) {
            vm.assume(asset0.usdValue / asset1.usdValue / 10 ** asset0.decimals < 2 ** 128 / 10 ** asset1.decimals);
        }

        // And: Both underlying tokens are allowed assets with that usd rate.
        addAssetToArcadia(address(token0), int256(asset0.usdValue));
        addAssetToArcadia(address(token1), int256(asset1.usdValue));

        // And: A valid position without fees, in an initialised pool of both tokens.
        position = givenValidPosition(position);
        position.feeGrowthInside0LastX128 = 0;
        position.feeGrowthInside1LastX128 = 0;
        position.tokensOwed0 = 0;
        position.tokensOwed1 = 0;
        tickCurrent = int24(bound(tickCurrent, TickMath.MIN_TICK, TickMath.MAX_TICK - 1));
        ICLPoolExtension pool =
            createPoolMetadex03CL(address(token0), address(token1), 1, TickMath.getSqrtRatioAtTick(tickCurrent), 300);
        nonfungiblePositionManagerMock.setPosition(address(pool), tokenId, position);

        // When: The underlying asset amounts of the position are calculated.
        uint256[] memory underlyingAssetsAmounts;
        AssetValueAndRiskFactors[] memory rateUnderlyingAssetsToUsd;
        (underlyingAssetsAmounts, rateUnderlyingAssetsToUsd) = metadex03CLAM.getUnderlyingAssetsAmounts(
            address(creditorUsd),
            bytes32(abi.encodePacked(tokenId, address(nonfungiblePositionManagerMock))),
            1,
            new bytes32[](0)
        );

        // Then: Both usd rates are corrected to 18 decimals.
        uint256 expectedRate0 = asset0.usdValue * 10 ** (18 - asset0.decimals);
        uint256 expectedRate1 = asset1.usdValue * 10 ** (18 - asset1.decimals);
        assertEq(rateUnderlyingAssetsToUsd[0].assetValue, expectedRate0);
        assertEq(rateUnderlyingAssetsToUsd[1].assetValue, expectedRate1);

        // And: Both amounts are the position's liquidity valued at the relative price of both rates.
        (uint256 expectedAmount0, uint256 expectedAmount1) = LiquidityAmounts.getAmountsForLiquidity(
            metadex03CLAM.getSqrtPriceX96(expectedRate0, expectedRate1),
            TickMath.getSqrtRatioAtTick(position.tickLower),
            TickMath.getSqrtRatioAtTick(position.tickUpper),
            position.liquidity
        );
        assertEq(underlyingAssetsAmounts[0], expectedAmount0);
        assertEq(underlyingAssetsAmounts[1], expectedAmount1);
    }

    function testFuzz_Success_getUnderlyingAssetsAmounts_ZeroLiquidity(
        uint96 tokenId,
        int24 tickCurrent,
        uint256 priceToken0,
        uint256 priceToken1,
        NonfungiblePositionManagerMock.Position memory position
    ) public {
        // Given: A position in a pool of two tokens with a trusted usd price.
        (priceToken0, priceToken1) = givenValidPrices(priceToken0, priceToken1);
        ICLPoolExtension pool = deployPoolAtPrices(tickCurrent, priceToken0, priceToken1);
        position = givenValidPosition(position);
        (position.tickLower, position.tickUpper) = givenValidTicks(position.tickLower, position.tickUpper);

        // And: The position has no liquidity, tokens can still be owed to it.
        position.liquidity = 0;
        nonfungiblePositionManagerMock.setPosition(address(pool), tokenId, position);

        // When: The underlying amounts of the position are calculated.
        bytes32 assetKey = bytes32(abi.encodePacked(tokenId, address(nonfungiblePositionManagerMock)));
        (uint256[] memory underlyingAssetsAmounts, AssetValueAndRiskFactors[] memory rateUnderlyingAssetsToUsd) =
            metadex03CLAM.getUnderlyingAssetsAmounts(address(creditorUsd), assetKey, 1, new bytes32[](0));

        // Then: Both amounts are zero, the owed tokens are capped at the principal.
        assertEq(underlyingAssetsAmounts[0], 0);
        assertEq(underlyingAssetsAmounts[1], 0);

        // And: The rates of both tokens are returned.
        assertEq(rateUnderlyingAssetsToUsd[0].assetValue, priceToken0);
        assertEq(rateUnderlyingAssetsToUsd[1].assetValue, priceToken1);
    }

    function testFuzz_Success_getUnderlyingAssetsAmounts_FeeToken0Capped(
        uint96 tokenId,
        int24 tickCurrent,
        uint256 priceToken0,
        uint256 priceToken1,
        NonfungiblePositionManagerMock.Position memory position
    ) public {
        // Given: A position in a pool of two tokens with a trusted usd price.
        (priceToken0, priceToken1) = givenValidPrices(priceToken0, priceToken1);
        ICLPoolExtension pool = deployPoolAtPrices(tickCurrent, priceToken0, priceToken1);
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
            metadex03CLAM.getUnderlyingAssetsAmounts(address(creditorUsd), assetKey, 1, new bytes32[](0));

        // Then: The fees of token 0 are capped at its principal, those of token 1 are not capped.
        assertEq(underlyingAssetsAmounts[0], 2 * principal0);
        assertEq(underlyingAssetsAmounts[1], principal1 + position.tokensOwed1);
    }

    function testFuzz_Success_getUnderlyingAssetsAmounts_FeeToken1Capped(
        uint96 tokenId,
        int24 tickCurrent,
        uint256 priceToken0,
        uint256 priceToken1,
        NonfungiblePositionManagerMock.Position memory position
    ) public {
        // Given: A position in a pool of two tokens with a trusted usd price.
        (priceToken0, priceToken1) = givenValidPrices(priceToken0, priceToken1);
        ICLPoolExtension pool = deployPoolAtPrices(tickCurrent, priceToken0, priceToken1);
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
            metadex03CLAM.getUnderlyingAssetsAmounts(address(creditorUsd), assetKey, 1, new bytes32[](0));

        // Then: The fees of token 1 are capped at its principal, those of token 0 are not capped.
        assertEq(underlyingAssetsAmounts[0], principal0 + position.tokensOwed0);
        assertEq(underlyingAssetsAmounts[1], 2 * principal1);
    }

    function testFuzz_Success_getUnderlyingAssetsAmounts_BothFeesCapped(
        uint96 tokenId,
        int24 tickCurrent,
        uint256 priceToken0,
        uint256 priceToken1,
        NonfungiblePositionManagerMock.Position memory position
    ) public {
        // Given: A position in a pool of two tokens with a trusted usd price.
        (priceToken0, priceToken1) = givenValidPrices(priceToken0, priceToken1);
        ICLPoolExtension pool = deployPoolAtPrices(tickCurrent, priceToken0, priceToken1);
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
            metadex03CLAM.getUnderlyingAssetsAmounts(address(creditorUsd), assetKey, 1, new bytes32[](0));

        // Then: The fees of both tokens are capped at their principal.
        assertEq(underlyingAssetsAmounts[0], 2 * principal0);
        assertEq(underlyingAssetsAmounts[1], 2 * principal1);
    }

    function testFuzz_Success_getUnderlyingAssetsAmounts_NoFeesCapped(
        uint96 tokenId,
        int24 tickCurrent,
        uint256 priceToken0,
        uint256 priceToken1,
        NonfungiblePositionManagerMock.Position memory position
    ) public {
        // Given: A position in a pool of two tokens with a trusted usd price.
        (priceToken0, priceToken1) = givenValidPrices(priceToken0, priceToken1);
        ICLPoolExtension pool = deployPoolAtPrices(tickCurrent, priceToken0, priceToken1);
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
            metadex03CLAM.getUnderlyingAssetsAmounts(address(creditorUsd), assetKey, 1, new bytes32[](0));

        // Then: The fees of both tokens are counted in full.
        assertEq(underlyingAssetsAmounts[0], principal0 + position.tokensOwed0);
        assertEq(underlyingAssetsAmounts[1], principal1 + position.tokensOwed1);
    }

    function testFuzz_Success_getUnderlyingAssetsAmounts_ZeroPriceToken0(
        uint96 tokenId,
        int24 tickCurrent,
        uint256 priceToken1,
        NonfungiblePositionManagerMock.Position memory position
    ) public {
        // Given: A position in a pool where the trusted usd price of token 0 is zero.
        priceToken1 = bound(priceToken1, 1, type(uint256).max / 10 ** 18);
        ICLPoolExtension pool = deployPoolAtPrices(tickCurrent, 0, priceToken1);
        position = givenValidPosition(position);
        (position.tickLower, position.tickUpper) = givenValidTicks(position.tickLower, position.tickUpper);
        position.feeGrowthInside0LastX128 = 0;
        position.feeGrowthInside1LastX128 = 0;
        nonfungiblePositionManagerMock.setPosition(address(pool), tokenId, position);

        // When: The underlying amounts of the position are calculated.
        bytes32 assetKey = bytes32(abi.encodePacked(tokenId, address(nonfungiblePositionManagerMock)));
        (uint256[] memory underlyingAssetsAmounts, AssetValueAndRiskFactors[] memory rateUnderlyingAssetsToUsd) =
            metadex03CLAM.getUnderlyingAssetsAmounts(address(creditorUsd), assetKey, 1, new bytes32[](0));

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

    function testFuzz_Success_getUnderlyingAssetsAmounts_ZeroPriceToken1(
        uint96 tokenId,
        int24 tickCurrent,
        uint256 priceToken0,
        NonfungiblePositionManagerMock.Position memory position
    ) public {
        // Given: A position in a pool where the trusted usd price of token 1 is zero.
        priceToken0 = bound(priceToken0, 0, type(uint256).max / 10 ** 18);
        ICLPoolExtension pool = deployPoolAtPrices(tickCurrent, priceToken0, 0);
        position = givenValidPosition(position);
        (position.tickLower, position.tickUpper) = givenValidTicks(position.tickLower, position.tickUpper);
        position.feeGrowthInside0LastX128 = 0;
        position.feeGrowthInside1LastX128 = 0;
        nonfungiblePositionManagerMock.setPosition(address(pool), tokenId, position);

        // When: The underlying amounts of the position are calculated.
        bytes32 assetKey = bytes32(abi.encodePacked(tokenId, address(nonfungiblePositionManagerMock)));
        (uint256[] memory underlyingAssetsAmounts, AssetValueAndRiskFactors[] memory rateUnderlyingAssetsToUsd) =
            metadex03CLAM.getUnderlyingAssetsAmounts(address(creditorUsd), assetKey, 1, new bytes32[](0));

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

    function testFuzz_Success_getUnderlyingAssetsAmounts_PoolPriceMovedBySwap(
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
        ICLPoolExtension pool = deployPoolAtPrices(tickCurrent, priceToken0, priceToken1);
        pool.setSqrtPriceX96(sqrtPriceX96);

        // And: A position around the current tick.
        tickLower = int24(bound(tickLower, TickMath.MIN_TICK + 1, tickCurrent - 1));
        tickUpper = int24(bound(tickUpper, tickCurrent + 1, TickMath.MAX_TICK));
        liquidity = uint128(bound(liquidity, 1, pool.maxLiquidityPerTick()));
        (uint256 tokenId,,) =
            addLiquidityMetadex03CL(pool, liquidity, users.liquidityProvider, tickLower, tickUpper, false);
        deployMetadex03CLAM(address(metadex03PositionManager));

        // And: A swap moved the price of the pool away from the trusted price.
        sqrtPriceLimitX96 = zeroForOne
            ? bound(sqrtPriceLimitX96, TickMath.getSqrtRatioAtTick(tickLower), sqrtPriceX96 - 1)
            : bound(sqrtPriceLimitX96, sqrtPriceX96 + 1, TickMath.getSqrtRatioAtTick(tickUpper) - 1);
        {
            address tokenIn = zeroForOne ? pool.token0() : pool.token1();
            deal(tokenIn, users.swapper, uint256(type(int256).max), true);
            vm.startPrank(users.swapper);
            ERC20Mock(tokenIn).approve(address(metadex03CLSwapRouter), type(uint256).max);
            metadex03CLSwapRouter.exactInputSingle(
                ICLSwapRouter.ExactInputSingleParams({
                    tokenIn: tokenIn,
                    tokenOut: zeroForOne ? pool.token1() : pool.token0(),
                    tickSpacing: 1,
                    recipient: users.swapper,
                    deadline: type(uint256).max,
                    amountIn: uint256(type(int256).max),
                    amountOutMinimum: 0,
                    sqrtPriceLimitX96: uint160(sqrtPriceLimitX96)
                })
            );
            vm.stopPrank();
            (uint160 sqrtPriceMovedX96,,,,,) = pool.slot0();
            assertEq(sqrtPriceMovedX96, sqrtPriceLimitX96);
        }

        // When: The underlying amounts of the position are calculated.
        uint256[] memory underlyingAssetsAmounts;
        {
            bytes32 assetKey = bytes32(abi.encodePacked(uint96(tokenId), address(metadex03PositionManager)));
            (underlyingAssetsAmounts,) =
                metadex03CLAM.getUnderlyingAssetsAmounts(address(creditorUsd), assetKey, 1, new bytes32[](0));
        }

        // Then: The principal is the liquidity at the trusted price, plus the capped swap fees.
        (,,,,,,, liquidity,,,,) = metadex03PositionManager.positions(tokenId);
        (uint256 principal0, uint256 principal1) = LiquidityAmounts.getAmountsForLiquidity(
            sqrtPriceX96, TickMath.getSqrtRatioAtTick(tickLower), TickMath.getSqrtRatioAtTick(tickUpper), liquidity
        );
        (uint256 fee0, uint256 fee1) = getFeeAmountsMetadex03CL(tokenId);
        assertEq(underlyingAssetsAmounts[0], principal0 + (fee0 < principal0 ? fee0 : principal0));
        assertEq(underlyingAssetsAmounts[1], principal1 + (fee1 < principal1 ? fee1 : principal1));
    }
}
