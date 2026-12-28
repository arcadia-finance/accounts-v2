/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { BaseHandler } from "./BaseHandler.sol";
import { ERC20 } from "../../../lib/solmate/src/tokens/ERC20.sol";
import { ICLPoolExtension } from "../../utils/fixtures/slipstream/extensions/interfaces/ICLPoolExtension.sol";
import {
    INonfungiblePositionManagerExtension
} from "../../utils/fixtures/slipstream/extensions/interfaces/INonfungiblePositionManagerExtension.sol";
import { LiquidityAmounts } from "../../../src/asset-modules/UniswapV3/libraries/LiquidityAmounts.sol";
import { TickMath } from "../../../src/asset-modules/UniswapV3/libraries/TickMath.sol";

/**
 * @notice Common logic needed by all handlers that swap in concentrated liquidity pools or hold positions in them.
 */
// forge-lint: disable-next-item(unsafe-typecast)
abstract contract ConcentratedLiquidityHandler is BaseHandler {
    /* //////////////////////////////////////////////////////////////
                                CONSTANTS
    ////////////////////////////////////////////////////////////// */

    bytes4 internal constant METADEX03_MINT = INonfungiblePositionManagerExtension.mint.selector;
    bytes4 internal constant UNISWAP_V3_MINT = bytes4(
        keccak256("mint((address,address,uint24,int24,int24,uint256,uint256,uint256,uint256,address,uint256))")
    );

    /* //////////////////////////////////////////////////////////////
                             POOL CALLBACKS
    ////////////////////////////////////////////////////////////// */

    function uniswapV3SwapCallback(int256 amount0Delta, int256 amount1Delta, bytes calldata) external {
        ICLPoolExtension pool = ICLPoolExtension(msg.sender);
        if (amount0Delta > 0) _fund(pool.token0(), msg.sender, uint256(amount0Delta));
        if (amount1Delta > 0) _fund(pool.token1(), msg.sender, uint256(amount1Delta));
    }

    /* //////////////////////////////////////////////////////////////
                             HELPER FUNCTIONS
    ////////////////////////////////////////////////////////////// */

    function _fund(address token, address to, uint256 amount) internal virtual {
        if (token == address(0)) deal(to, to.balance + amount);
        else deal(token, to, ERC20(token).balanceOf(to) + amount, true);
    }

    function _swapTo(bytes4 selector, address pool, uint256 seed) internal {
        // A swap that ends at a price any number of ticks away.
        (uint160 sqrtPriceX96, int24 tick,,,,) = ICLPoolExtension(pool).slot0();
        uint160 sqrtPriceLimitX96 = TickMath.getSqrtRatioAtTick(_tickNear(tick, seed));
        if (sqrtPriceLimitX96 == sqrtPriceX96) return;
        bytes memory data = abi.encodeWithSignature(
            "swap(address,bool,int256,uint160,bytes)",
            address(this),
            sqrtPriceLimitX96 < sqrtPriceX96,
            type(int256).max,
            sqrtPriceLimitX96,
            ""
        );
        _call(selector, address(this), pool, data, bytes4(0));
    }

    function _tickNear(int24 tick, uint256 seed) internal pure returns (int24 tickNear) {
        // A tick at any distance, at which a pool can have its price.
        int256 distance = int256(bound(seed, 1, uint24(TickMath.MAX_TICK)) >> (_nextSeed(seed) % 20));
        int256 target = seed % 2 == 0 ? tick + distance : tick - distance;
        tickNear = int24(bound(target, TickMath.MIN_TICK + 1, TickMath.MAX_TICK - 1));
    }

    function _drawRange(int24 tick, int24 tickSpacing, uint256 seed)
        internal
        pure
        returns (int24 tickLower, int24 tickUpper)
    {
        // A range of any width that is below, around or above a tick.
        int24 maxTick = TickMath.MAX_TICK / tickSpacing;
        int24 current = tick / tickSpacing;
        uint256 kind = _nextSeed(seed) % 3;
        int24 width = int24(int256(bound(seed, 1, uint24(maxTick)) >> (_nextSeed(_nextSeed(seed)) % 20))) + 1;
        if (kind == 0) (tickLower, tickUpper) = (current - width, current);
        else if (kind == 1) (tickLower, tickUpper) = (current - width, current + width);
        else (tickLower, tickUpper) = (current + 1, current + 1 + width);
        tickLower = int24(bound(tickLower, -maxTick, maxTick - 1));
        tickUpper = int24(bound(tickUpper, tickLower + 1, maxTick));
        (tickLower, tickUpper) = (tickLower * tickSpacing, tickUpper * tickSpacing);
    }

    function _drawLiquidity(address pool, int24 tickLower, int24 tickUpper, uint256 seed)
        internal
        view
        returns (uint128 liquidity)
    {
        // Liquidity of any magnitude that both ticks can still take.
        uint256 gross = _liquidityGross(pool, tickLower);
        uint256 grossUpper = _liquidityGross(pool, tickUpper);
        if (grossUpper > gross) gross = grossUpper;
        uint256 maxLiquidity = ICLPoolExtension(pool).maxLiquidityPerTick() - gross;
        liquidity = uint128(bound(seed, 0, maxLiquidity >> (_nextSeed(seed) % 112)));
    }

    function _liquidityGross(address pool, int24 tick) internal view returns (uint256 liquidityGross) {
        (, bytes memory result) = pool.staticcall(abi.encodeWithSignature("ticks(int24)", tick));
        assembly {
            liquidityGross := mload(add(result, 32))
        }
    }

    function _amountsOf(address pool, int24 tickLower, int24 tickUpper, uint128 liquidity)
        internal
        view
        returns (uint256 amount0, uint256 amount1)
    {
        (uint160 sqrtPriceX96,,,,,) = ICLPoolExtension(pool).slot0();
        (amount0, amount1) = LiquidityAmounts.getAmountsForLiquidity(
            sqrtPriceX96, TickMath.getSqrtRatioAtTick(tickLower), TickMath.getSqrtRatioAtTick(tickUpper), liquidity
        );
    }

    function _mintPosition(address positionManager, bool isUniswapV3, address pool, address owner, uint256 seed)
        internal
        returns (uint256 tokenId)
    {
        // A new position of an owner, or zero if its amounts round down to no liquidity.
        INonfungiblePositionManagerExtension.MintParams memory params;
        (, int24 tick,,,,) = ICLPoolExtension(pool).slot0();
        (params.tickLower, params.tickUpper) = _drawRange(tick, ICLPoolExtension(pool).tickSpacing(), seed);
        uint128 liquidity = _drawLiquidity(pool, params.tickLower, params.tickUpper, _nextSeed(seed));
        (params.amount0Desired, params.amount1Desired) = _amountsOf(pool, params.tickLower, params.tickUpper, liquidity);
        (params.token0, params.token1) = (ICLPoolExtension(pool).token0(), ICLPoolExtension(pool).token1());
        (params.recipient, params.deadline) = (owner, type(uint256).max);
        _fundAndApprove(params.token0, positionManager, params.amount0Desired);
        _fundAndApprove(params.token1, positionManager, params.amount1Desired);

        params.tickSpacing = isUniswapV3 ? int24(ICLPoolExtension(pool).fee()) : ICLPoolExtension(pool).tickSpacing();
        (bool success, bytes memory result) =
            positionManager.call(abi.encodeWithSelector(isUniswapV3 ? UNISWAP_V3_MINT : METADEX03_MINT, params));
        if (success) (tokenId,,,) = abi.decode(result, (uint256, uint128, uint256, uint256));
    }

    function _fundAndApprove(address token, address spender, uint256 amount) internal {
        _fund(token, address(this), amount);
        ERC20(token).approve(spender, type(uint256).max);
    }
}
