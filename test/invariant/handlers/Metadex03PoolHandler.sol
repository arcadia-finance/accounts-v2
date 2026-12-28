/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { ERC20Mock } from "../../utils/mocks/tokens/ERC20Mock.sol";
import { IMetadex03V2Pool } from "../../utils/fixtures/metadex03/interfaces/IMetadex03V2Pool.sol";
import { Metadex03LiquidityHandler } from "./Metadex03LiquidityHandler.sol";

/**
 * @notice Swaps in Metadex03 pools, adds and removes the liquidity of others, and sends tokens to an asset module.
 */
contract Metadex03PoolHandler is Metadex03LiquidityHandler {
    /* //////////////////////////////////////////////////////////////
                                VARIABLES
    ////////////////////////////////////////////////////////////// */

    address internal immutable ASSET_MODULE;
    address internal immutable LIQUIDITY_PROVIDER;

    /* //////////////////////////////////////////////////////////////
                               CONSTRUCTOR
    ////////////////////////////////////////////////////////////// */

    constructor(IMetadex03V2Pool[] memory pools_, address assetModule, address liquidityProvider)
        Metadex03LiquidityHandler(pools_)
    {
        ASSET_MODULE = assetModule;
        LIQUIDITY_PROVIDER = liquidityProvider;
    }

    /* //////////////////////////////////////////////////////////////
                                 ACTIONS
    ////////////////////////////////////////////////////////////// */

    function swap(uint256 poolSeed, uint256 amountIn, bool isToken0In)
        external
        countCall(this.swap.selector)
        advanceBlock
    {
        IMetadex03V2Pool pool = _poolAt(poolSeed);
        address tokenIn = isToken0In ? pool.token0() : pool.token1();
        uint256 reserveIn = isToken0In ? pool.reserve0() : pool.reserve1();
        amountIn = bound(amountIn, 0, _maxReserve(pool, tokenIn) - reserveIn);
        uint256 amountOut;
        try pool.getAmountOut(amountIn, tokenIn) returns (uint256 amountOut_) {
            amountOut = amountOut_;
        } catch { }
        if (amountOut == 0) return;

        ERC20Mock(tokenIn).mint(address(pool), amountIn);
        (uint256 amount0Out, uint256 amount1Out) = isToken0In ? (uint256(0), amountOut) : (amountOut, uint256(0));
        bytes memory data = abi.encodeCall(IMetadex03V2Pool.swap, (amount0Out, amount1Out, LIQUIDITY_PROVIDER, ""));
        _call(this.swap.selector, LIQUIDITY_PROVIDER, address(pool), data, bytes4(0));
    }

    function addLiquidity(uint256 poolSeed, uint256 liquidity)
        external
        countCall(this.addLiquidity.selector)
        advanceBlock
    {
        liquidity = _addLiquidity(_poolAt(poolSeed), LIQUIDITY_PROVIDER, liquidity);
        if (liquidity > 0) successes[this.addLiquidity.selector]++;
    }

    function removeLiquidity(uint256 poolSeed, uint256 liquidity)
        external
        countCall(this.removeLiquidity.selector)
        advanceBlock
    {
        IMetadex03V2Pool pool = _poolAt(poolSeed);
        liquidity = bound(liquidity, 0, pool.balanceOf(LIQUIDITY_PROVIDER));
        (uint256 reserve0, uint256 reserve1,) = pool.getReserves();
        uint256 totalSupply = pool.totalSupply();
        (uint256 amount0, uint256 amount1) = (liquidity * reserve0 / totalSupply, liquidity * reserve1 / totalSupply);
        if (amount0 == 0 || amount1 == 0) return;
        if (pool.POOL_TYPE() == "V2_STABLE") {
            uint256 left0 = (reserve0 - amount0) * 1e18 / 10 ** ERC20Mock(pool.token0()).decimals();
            uint256 left1 = (reserve1 - amount1) * 1e18 / 10 ** ERC20Mock(pool.token1()).decimals();
            if ((left0 * left1 / 1e18) * (left0 * left0 / 1e18 + left1 * left1 / 1e18) / 1e18 == 0) return;
        }

        vm.prank(LIQUIDITY_PROVIDER);
        pool.transfer(address(pool), liquidity);
        bytes memory data = abi.encodeCall(IMetadex03V2Pool.burn, (LIQUIDITY_PROVIDER));
        _call(this.removeLiquidity.selector, LIQUIDITY_PROVIDER, address(pool), data, bytes4(0));
    }

    function donateLiquidity(uint256 poolSeed, uint256 liquidity)
        external
        countCall(this.donateLiquidity.selector)
        advanceBlock
    {
        IMetadex03V2Pool pool = _poolAt(poolSeed);
        liquidity = bound(liquidity, 0, pool.balanceOf(LIQUIDITY_PROVIDER));
        bytes memory data = abi.encodeCall(IMetadex03V2Pool.transfer, (ASSET_MODULE, liquidity));
        _call(this.donateLiquidity.selector, LIQUIDITY_PROVIDER, address(pool), data, bytes4(0));
    }

    function donateToken(uint256 poolSeed, uint256 amount, bool isToken0)
        external
        countCall(this.donateToken.selector)
        advanceBlock
    {
        IMetadex03V2Pool pool = _poolAt(poolSeed);
        ERC20Mock(isToken0 ? pool.token0() : pool.token1()).mint(ASSET_MODULE, bound(amount, 0, type(uint112).max));
        successes[this.donateToken.selector]++;
    }
}
