/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { Actions } from "../../../../lib/v4-periphery/src/libraries/Actions.sol";
import { DefaultUniswapV4AMExtension } from "../../../../test/utils/extensions/DefaultUniswapV4AMExtension.sol";
import { ERC20 } from "../../../../lib/solmate/src/tokens/ERC20.sol";
import { FixedPointMathLib } from "../../../../lib/solmate/src/utils/FixedPointMathLib.sol";
import { Fuzz_Test } from "../../Fuzz.t.sol";
import { IHooks } from "../../../../lib/v4-periphery/lib/v4-core/src/interfaces/IHooks.sol";
import { LiquidityAmounts } from "../../../../src/asset-modules/UniswapV3/libraries/LiquidityAmounts.sol";
import {
    LiquidityAmountsExtension
} from "../../../utils/fixtures/uniswap-v3/extensions/libraries/LiquidityAmountsExtension.sol";
import { PoolKey } from "../../../../lib/v4-periphery/lib/v4-core/src/types/PoolKey.sol";
import { TickMath } from "../../../../lib/v4-periphery/lib/v4-core/src/libraries/TickMath.sol";
import { UniswapV4Fixture } from "../../../utils/fixtures/uniswap-v4/UniswapV4Fixture.f.sol";
import { UniswapV4HooksRegistryExtension } from "../../../../test/utils/extensions/UniswapV4HooksRegistryExtension.sol";

/**
 * @notice Common logic needed by all "DefaultUniswapV4AM" fuzz tests.
 */
// forge-lint: disable-next-item(unsafe-typecast)
abstract contract DefaultUniswapV4AM_Fuzz_Test is Fuzz_Test, UniswapV4Fixture {
    /* ///////////////////////////////////////////////////////////////
                              CONSTANTS
    /////////////////////////////////////////////////////////////// */

    // forge-lint: disable-next-line(mixed-case-variable)
    DefaultUniswapV4AMExtension internal uniswapV4AM;
    UniswapV4HooksRegistryExtension internal v4HooksRegistry;
    PoolKey internal stablePoolKey;
    PoolKey internal randomPoolKey;
    PoolKey internal nativeTokenPoolKey;

    ERC20 token0;
    ERC20 token1;

    uint256 internal constant INT256_MAX = 2 ** 255 - 1;
    // Negating the true minimum of 2 ** 255 overflows, so this stops one below it.
    uint256 internal constant INT256_MIN = 2 ** 255 - 1;

    /* ///////////////////////////////////////////////////////////////
                              VARIABLES
    /////////////////////////////////////////////////////////////// */

    struct TestVariables {
        uint256 decimals0;
        uint256 decimals1;
        uint256 amount0;
        uint256 amount1;
        int24 tickLower;
        int24 tickUpper;
        uint64 priceToken0;
        uint64 priceToken1;
        uint80 liquidity;
    }

    struct UnderlyingAssetState {
        uint256 decimals;
        uint256 usdValue;
    }

    struct FeeGrowth {
        uint256 desiredFee0;
        uint256 desiredFee1;
        uint256 lowerFeeGrowthOutside0X128;
        uint256 upperFeeGrowthOutside0X128;
        uint256 lowerFeeGrowthOutside1X128;
        uint256 upperFeeGrowthOutside1X128;
        uint256 feeGrowthGlobal0X128;
        uint256 feeGrowthGlobal1X128;
    }

    /* ///////////////////////////////////////////////////////////////
                              SETUP
    /////////////////////////////////////////////////////////////// */

    function setUp() public virtual override(Fuzz_Test, UniswapV4Fixture) {
        Fuzz_Test.setUp();
        // Deploy fixture for UniswapV4
        vm.startPrank(users.owner);
        UniswapV4Fixture.setUp();
        vm.stopPrank();

        // Initializes a pool
        stablePoolKey = initializePoolV4(
            address(mockERC20.stable1),
            address(mockERC20.stable2),
            TickMath.getSqrtPriceAtTick(0),
            address(validHook),
            500,
            1
        );

        nativeTokenPoolKey = initializePoolV4(
            address(0), address(mockERC20.stable2), TickMath.getSqrtPriceAtTick(0), address(validHook), 500, 1
        );

        // Deploy Asset-Module and HooksRegistry
        vm.startPrank(users.owner);
        v4HooksRegistry =
            new UniswapV4HooksRegistryExtension(users.owner, address(registry), address(positionManagerV4));
        registry.addAssetModule(address(v4HooksRegistry));
        v4HooksRegistry.setProtocol();
        vm.stopPrank();

        uniswapV4AM = DefaultUniswapV4AMExtension(v4HooksRegistry.DEFAULT_UNISWAP_V4_AM());

        // Set Extension contract for uniswapV4AM.
        bytes memory args = abi.encode(users.owner, address(v4HooksRegistry), address(positionManagerV4));
        vm.startPrank(address(v4HooksRegistry));
        deployCodeTo("DefaultUniswapV4AMExtension.sol", args, address(uniswapV4AM));
        vm.stopPrank();
    }

    /*////////////////////////////////////////////////////////////////
                        HELPER FUNCTIONS
    ////////////////////////////////////////////////////////////////*/

    function calculateAndValidateRangeTickCurrent(uint256 priceToken0, uint256 priceToken1)
        internal
        pure
        returns (uint256 sqrtPriceX96)
    {
        uint256 priceXd28 = priceToken0 * 1e28 / priceToken1;
        uint256 sqrtPriceXd14 = FixedPointMathLib.sqrt(priceXd28);
        sqrtPriceX96 = sqrtPriceXd14 * 2 ** 96 / 1e14;
    }

    // From UniV4-core tests
    function getLiquidityDeltaFromAmounts(int24 tickLower, int24 tickUpper, uint160 sqrtPriceX96)
        public
        pure
        returns (uint256 liquidityMaxByAmount)
    {
        // First get the maximum amount0 and maximum amount1 that can be deposited at this range.
        (uint256 maxAmount0, uint256 maxAmount1) = LiquidityAmounts.getAmountsForLiquidity(
            sqrtPriceX96,
            TickMath.getSqrtPriceAtTick(tickLower),
            TickMath.getSqrtPriceAtTick(tickUpper),
            uint128(type(int128).max)
        );

        // Compare the max amounts (defined by the range of the position) to the max amount constrained by the type container.
        // The true maximum should be the minimum of the two.
        // (ie If the position range allows a deposit of more then int128.max in any token, then here we cap it at int128.max.)
        uint256 amount0 = uint256(type(uint128).max / 2);
        uint256 amount1 = uint256(type(uint128).max / 2);

        maxAmount0 = maxAmount0 > amount0 ? amount0 : maxAmount0;
        maxAmount1 = maxAmount1 > amount1 ? amount1 : maxAmount1;

        liquidityMaxByAmount = LiquidityAmountsExtension.getLiquidityForAmounts(
            sqrtPriceX96,
            TickMath.getSqrtPriceAtTick(tickLower),
            TickMath.getSqrtPriceAtTick(tickUpper),
            maxAmount0,
            maxAmount1
        );
    }

    function setPositionWithHooks(address hooks, uint96 tokenId, int24 tickLower, int24 tickUpper, uint128 liquidity)
        internal
    {
        // Stages a position with liquidity in a pool of two allowed tokens with the given hooks.
        PoolKey memory poolKey = stablePoolKey;
        poolKey.hooks = IHooks(hooks);
        (tickLower, tickUpper) = givenValidTicks(tickLower, tickUpper);
        liquidity = uint128(bound(liquidity, 1, type(uint128).max));
        bytes32 positionKey =
            keccak256(abi.encodePacked(address(positionManagerV4), tickLower, tickUpper, bytes32(uint256(tokenId))));
        poolManager.setPositionLiquidity(poolKey.toId(), positionKey, liquidity);
        positionManagerV4.setPosition(users.owner, poolKey, tickLower, tickUpper, tokenId);
    }

    function mintAndBurnPosition(int24 tickLower, int24 tickUpper, uint256 liquidity)
        internal
        returns (uint256 tokenId)
    {
        // Mints a position with liquidity in a pool of two allowed tokens and burns it.
        (tickLower, tickUpper) = givenValidTicks(tickLower, tickUpper);
        liquidity = bound(liquidity, 1, poolManager.getTickSpacingToMaxLiquidityPerTick(1));
        tokenId = mintPositionV4(
            stablePoolKey,
            tickLower,
            tickUpper,
            liquidity,
            type(uint128).max,
            type(uint128).max,
            users.liquidityProvider
        );
        burnPosition(tokenId);
    }

    function burnPosition(uint256 tokenId) internal {
        // Burns a position of the liquidity provider in the pool of two allowed tokens.
        Plan memory planner = addAction(initPlan(), Actions.BURN_POSITION, abi.encode(tokenId, 0, 0, ""));
        vm.prank(users.liquidityProvider);
        positionManagerV4.modifyLiquidities(finalizeModifyLiquidityWithClose(planner, stablePoolKey), block.timestamp);
    }

    function givenValidPosition(
        uint256 liquidity,
        int24 tickLower,
        int24 tickUpper,
        uint256 priceToken0,
        uint256 priceToken1,
        uint8 outOfRange
    ) public returns (uint256 tokenId, uint256 amount0, uint256 amount1, bytes32 positionKey) {
        // Given : Calculate and check that tick current is within allowed ranges.
        uint160 sqrtPriceX96 = uint160(calculateAndValidateRangeTickCurrent(priceToken0, priceToken1));
        int24 currentTick = TickMath.getTickAtSqrtPrice(sqrtPriceX96);

        // And : Valid ticks
        if (outOfRange == 1) {
            // Position should be fully in token 1
            vm.assume(currentTick > TickMath.MIN_TICK + 2);
            tickUpper = int24(bound(tickUpper, TickMath.MIN_TICK + 2, currentTick));
            tickLower = int24(bound(tickLower, TickMath.MIN_TICK, tickUpper - 1));
        } else if (outOfRange == 2) {
            // Position should be fully in token 0
            vm.assume(currentTick < TickMath.MAX_TICK - 2);
            tickLower = int24(bound(tickLower, currentTick + 1, TickMath.MAX_TICK - 2));
            tickUpper = int24(bound(tickUpper, tickLower + 1, TickMath.MAX_TICK));
        } else {
            // Ticks between min and max tick
            (tickLower, tickUpper) = givenValidTicks(tickLower, tickUpper);
        }

        {
            // And : Liquidity is within range
            uint256 maxLiquidity = getLiquidityDeltaFromAmounts(tickLower, tickUpper, sqrtPriceX96);
            uint256 maxTickLiquidity = poolManager.getTickSpacingToMaxLiquidityPerTick(1);
            if (maxLiquidity > maxTickLiquidity) maxLiquidity = maxTickLiquidity;
            vm.assume(maxLiquidity > 0);
            liquidity = bound(liquidity, 1, maxLiquidity);
        }

        // Create Uniswap V4 pool initiated at tickCurrent with fee 500 and tickSpacing 1.
        randomPoolKey = initializePoolV4(address(token0), address(token1), sqrtPriceX96, address(validHook), 500, 1);

        // And : Liquidity position is minted.
        tokenId = mintPositionV4(
            randomPoolKey,
            tickLower,
            tickUpper,
            liquidity,
            type(uint128).max,
            type(uint128).max,
            users.liquidityProvider
        );

        // Calculate amounts of underlying tokens.
        // We do not use the fuzzed liquidity, but fetch liquidity from the contract.
        // This is because there might be some small differences due to rounding errors.
        positionKey = keccak256(abi.encodePacked(address(positionManagerV4), tickLower, tickUpper, bytes32(tokenId)));
        uint128 liquidity_ = stateView.getPositionLiquidity(randomPoolKey.toId(), positionKey);

        (amount0, amount1) = LiquidityAmounts.getAmountsForLiquidity(
            sqrtPriceX96, TickMath.getSqrtPriceAtTick(tickLower), TickMath.getSqrtPriceAtTick(tickUpper), liquidity_
        );

        // Value principal should not overflow.
        vm.assume(amount0 < type(uint256).max / priceToken0);
        vm.assume(amount1 < type(uint256).max / priceToken1);
    }
}
