/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { ERC20 } from "../../../../lib/solmate/src/tokens/ERC20.sol";
import { ERC20Mock } from "../../../utils/mocks/tokens/ERC20Mock.sol";
import {
    INonfungiblePositionManagerExtension
} from "../../../utils/fixtures/uniswap-v3/extensions/interfaces/INonfungiblePositionManagerExtension.sol";
import {
    IUniswapV3PoolExtension
} from "../../../utils/fixtures/uniswap-v3/extensions/interfaces/IUniswapV3PoolExtension.sol";
import { TickMath } from "../../../../src/asset-modules/UniswapV3/libraries/TickMath.sol";
import { UniswapV3AM_Fuzz_Test } from "./_UniswapV3AM.fuzz.t.sol";

/**
 * @notice Fuzz tests for the function "isAllowed" of contract "UniswapV3AM".
 */
// forge-lint: disable-next-item(unsafe-typecast)
contract IsAllowed_UniswapV3AM_Fuzz_Test is UniswapV3AM_Fuzz_Test {
    /* ///////////////////////////////////////////////////////////////
                              SETUP
    /////////////////////////////////////////////////////////////// */

    function setUp() public override {
        UniswapV3AM_Fuzz_Test.setUp();

        deployUniswapV3AM(address(nonfungiblePositionManager));
    }

    /*//////////////////////////////////////////////////////////////
                              TESTS
    //////////////////////////////////////////////////////////////*/
    function testFuzz_Success_isAllowed_Negative_UnknownAsset(address asset, uint256 assetId) public view {
        vm.assume(asset != address(nonfungiblePositionManager));

        assertFalse(uniV3AM.isAllowed(asset, assetId));
    }

    function testFuzz_Success_isAllowed_Negative_UnknownAssetIdOfPosition(
        address asset,
        uint128 liquidity,
        int24 tickLower,
        int24 tickUpper
    ) public {
        // Given: A position of two allowed tokens.
        (tickLower, tickUpper) = givenValidTicks(tickLower, tickUpper);
        liquidity = uint128(bound(liquidity, 1, poolStable1Stable2.maxLiquidityPerTick()));
        (uint256 tokenId,,) =
            addLiquidityUniV3(poolStable1Stable2, liquidity, users.liquidityProvider, tickLower, tickUpper, false);

        // And: The asset is not the position manager.
        vm.assume(asset != address(nonfungiblePositionManager));

        // When: The asset is checked with the id of the position.
        bool allowed = uniV3AM.isAllowed(asset, tokenId);

        // Then: It is not allowed.
        assertFalse(allowed);
    }

    function testFuzz_Success_isAllowed_Negative_UnknownId(uint256 assetId) public view {
        assertFalse(uniV3AM.isAllowed(address(nonfungiblePositionManager), assetId));
    }

    function testFuzz_Success_isAllowed_Negative_BurnedId(uint128 liquidity, int24 tickLower, int24 tickUpper) public {
        // Given: A position of two allowed tokens.
        (tickLower, tickUpper) = givenValidTicks(tickLower, tickUpper);
        liquidity = uint128(bound(liquidity, 1, poolStable1Stable2.maxLiquidityPerTick()));
        (uint256 tokenId,,) =
            addLiquidityUniV3(poolStable1Stable2, liquidity, users.liquidityProvider, tickLower, tickUpper, false);
        assertTrue(uniV3AM.isAllowed(address(nonfungiblePositionManager), tokenId));

        // And: The position is burned.
        burnPosition(tokenId);

        // When: The position is checked.
        bool allowed = uniV3AM.isAllowed(address(nonfungiblePositionManager), tokenId);

        // Then: It is not allowed.
        assertFalse(allowed);
    }

    function testFuzz_Success_isAllowed_Negative_BothUnderlyingAssetsNonAllowed(
        uint128 liquidity,
        int24 tickCurrent,
        int24 tickLower,
        int24 tickUpper
    ) public {
        // Given: A pool of two tokens that are not added to an asset module.
        ERC20Mock token0 = new ERC20Mock("Token 0", "TOK0", 18);
        ERC20Mock token1 = new ERC20Mock("Token 1", "TOK1", 18);
        tickCurrent = int24(bound(tickCurrent, TickMath.MIN_TICK, TickMath.MAX_TICK - 1));
        IUniswapV3PoolExtension pool =
            createPoolUniV3(address(token0), address(token1), 100, TickMath.getSqrtRatioAtTick(tickCurrent), 300);

        // And: A position with liquidity.
        (tickLower, tickUpper) = givenValidTicks(tickLower, tickUpper);
        liquidity = uint128(bound(liquidity, 1, pool.maxLiquidityPerTick()));
        (uint256 tokenId,,) = addLiquidityUniV3(pool, liquidity, users.liquidityProvider, tickLower, tickUpper, false);

        // When: The position is checked.
        bool allowed = uniV3AM.isAllowed(address(nonfungiblePositionManager), tokenId);

        // Then: It is not allowed.
        assertFalse(allowed);
    }

    function testFuzz_Success_isAllowed_Negative_NonAllowedUnderlyingAssetAndZeroLiquidity(
        bool token0Allowed,
        uint128 liquidity,
        int24 tickCurrent,
        int24 tickLower,
        int24 tickUpper
    ) public {
        // Given: A pool with one token that is not added to an asset module.
        ERC20Mock tokenA = new ERC20Mock("Token A", "TOKA", 18);
        ERC20Mock tokenB = new ERC20Mock("Token B", "TOKB", 18);
        tickCurrent = int24(bound(tickCurrent, TickMath.MIN_TICK, TickMath.MAX_TICK - 1));
        IUniswapV3PoolExtension pool =
            createPoolUniV3(address(tokenA), address(tokenB), 100, TickMath.getSqrtRatioAtTick(tickCurrent), 300);
        addAssetToArcadia(token0Allowed ? pool.token0() : pool.token1(), 1e18);

        // And: A position without liquidity.
        (tickLower, tickUpper) = givenValidTicks(tickLower, tickUpper);
        liquidity = uint128(bound(liquidity, 1, pool.maxLiquidityPerTick()));
        (uint256 tokenId,,) = addLiquidityUniV3(pool, liquidity, users.liquidityProvider, tickLower, tickUpper, false);
        removeLiquidity(tokenId);

        // When: The position is checked.
        bool allowed = uniV3AM.isAllowed(address(nonfungiblePositionManager), tokenId);

        // Then: It is not allowed.
        assertFalse(allowed);
    }

    function testFuzz_Success_isAllowListed_Negative_NonAllowedUnderlyingAsset(address lp) public {
        vm.assume(lp != address(0));

        // Create a LP-position of two underlying assets: token1 and token4.
        // Token 4 has no exposure set
        ERC20 tokenA = ERC20(address(mockERC20.token1));
        ERC20 tokenB = ERC20(address(mockERC20.token4));
        (tokenA, tokenB) = address(tokenA) < address(tokenB) ? (tokenA, tokenB) : (tokenB, tokenA);
        address pool = nonfungiblePositionManager.createAndInitializePoolIfNecessary(
            address(tokenA), address(tokenB), 100, 1 << 96
        );

        vm.assume(lp != pool);

        deal(address(tokenA), lp, 1e8);
        deal(address(tokenB), lp, 1e8);
        vm.startPrank(lp);
        tokenA.approve(address(nonfungiblePositionManager), type(uint256).max);
        tokenB.approve(address(nonfungiblePositionManager), type(uint256).max);
        (uint256 tokenId,,,) = nonfungiblePositionManager.mint(
            INonfungiblePositionManagerExtension.MintParams({
                token0: address(tokenA),
                token1: address(tokenB),
                fee: 100,
                tickLower: -1,
                tickUpper: 1,
                amount0Desired: 1e8,
                amount1Desired: 1e8,
                amount0Min: 0,
                amount1Min: 0,
                recipient: lp,
                deadline: type(uint256).max
            })
        );
        vm.stopPrank();

        // No maxExposures for tokenA and tokenB are set.
        assertFalse(uniV3AM.isAllowed(address(nonfungiblePositionManager), tokenId));
    }

    function testFuzz_Success_isAllowed_Negative_ZeroLiquidity(address lp, uint128 maxExposureA, uint128 maxExposureB)
        public
    {
        vm.assume(lp != address(0));
        maxExposureA = uint128(bound(maxExposureA, 1, type(uint128).max));
        maxExposureB = uint128(bound(maxExposureB, 1, type(uint128).max));

        // Create a LP-position of two underlying assets: token1 and token2.
        ERC20 tokenA = ERC20(address(mockERC20.token1));
        ERC20 tokenB = ERC20(address(mockERC20.token2));
        (tokenA, tokenB) = address(tokenA) < address(tokenB) ? (tokenA, tokenB) : (tokenB, tokenA);
        address pool = nonfungiblePositionManager.createAndInitializePoolIfNecessary(
            address(tokenA), address(tokenB), 100, 1 << 96
        );

        vm.assume(lp != pool);

        deal(address(tokenA), lp, 1e8);
        deal(address(tokenB), lp, 1e8);
        vm.startPrank(lp);
        tokenA.approve(address(nonfungiblePositionManager), type(uint256).max);
        tokenB.approve(address(nonfungiblePositionManager), type(uint256).max);
        (uint256 tokenId,,,) = nonfungiblePositionManager.mint(
            INonfungiblePositionManagerExtension.MintParams({
                token0: address(tokenA),
                token1: address(tokenB),
                fee: 100,
                tickLower: -1,
                tickUpper: 1,
                amount0Desired: 1e8,
                amount1Desired: 1e8,
                amount0Min: 0,
                amount1Min: 0,
                recipient: lp,
                deadline: type(uint256).max
            })
        );

        // Set liquidity to 0
        (,,,,,,, uint128 liquidity,,,,) = nonfungiblePositionManager.positions(tokenId);
        nonfungiblePositionManager.decreaseLiquidity(
            INonfungiblePositionManagerExtension.DecreaseLiquidityParams({
                tokenId: tokenId, liquidity: liquidity, amount0Min: 0, amount1Min: 0, deadline: type(uint256).max
            })
        );
        vm.stopPrank();

        // Exposures are greater than 0 for both token 1 and token 2, see Fuzz.t.sol

        // Test that Uni V3 LP token with allowed exposure to the underlying assets but with 0 liquidity is not allowed.
        assertFalse(uniV3AM.isAllowed(address(nonfungiblePositionManager), tokenId));
    }

    function testFuzz_Success_isAllowed_Positive(address lp, uint128 maxExposureA, uint128 maxExposureB) public {
        vm.assume(lp != address(0));
        maxExposureA = uint128(bound(maxExposureA, 1, type(uint128).max));
        maxExposureB = uint128(bound(maxExposureB, 1, type(uint128).max));

        // Create a LP-position of two underlying assets: token1 and token2.
        ERC20 tokenA = ERC20(address(mockERC20.token1));
        ERC20 tokenB = ERC20(address(mockERC20.token2));
        (tokenA, tokenB) = address(tokenA) < address(tokenB) ? (tokenA, tokenB) : (tokenB, tokenA);
        address pool = nonfungiblePositionManager.createAndInitializePoolIfNecessary(
            address(tokenA), address(tokenB), 100, 1 << 96
        );

        vm.assume(lp != pool);

        deal(address(tokenA), lp, 1e8);
        deal(address(tokenB), lp, 1e8);
        vm.startPrank(lp);
        tokenA.approve(address(nonfungiblePositionManager), type(uint256).max);
        tokenB.approve(address(nonfungiblePositionManager), type(uint256).max);
        (uint256 tokenId,,,) = nonfungiblePositionManager.mint(
            INonfungiblePositionManagerExtension.MintParams({
                token0: address(tokenA),
                token1: address(tokenB),
                fee: 100,
                tickLower: -1,
                tickUpper: 1,
                amount0Desired: 1e8,
                amount1Desired: 1e8,
                amount0Min: 0,
                amount1Min: 0,
                recipient: lp,
                deadline: type(uint256).max
            })
        );
        vm.stopPrank();

        // Exposures are greater than 0 for both token 1 and token 2, see Fuzz.t.sol

        // Test that Uni V3 LP token with allowed exposure to the underlying assets is allowlisted.
        assertTrue(uniV3AM.isAllowed(address(nonfungiblePositionManager), tokenId));
    }
}
