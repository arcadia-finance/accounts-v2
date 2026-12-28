/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { BalanceDelta } from "../../../lib/v4-periphery/lib/v4-core/src/types/BalanceDelta.sol";
import { ConcentratedLiquidityHandler } from "./ConcentratedLiquidityHandler.sol";
import { Currency } from "../../../lib/v4-periphery/lib/v4-core/src/types/Currency.sol";
import { Hooks } from "../../../src/asset-modules/UniswapV4/libraries/Hooks.sol";
import { ICLPoolExtension } from "../../utils/fixtures/slipstream/extensions/interfaces/ICLPoolExtension.sol";
import {
    INonfungiblePositionManagerExtension
} from "../../utils/fixtures/slipstream/extensions/interfaces/INonfungiblePositionManagerExtension.sol";
import { IPoolManager } from "../../../lib/v4-periphery/lib/v4-core/src/interfaces/IPoolManager.sol";
import { IPoolManagerExtension } from "../../utils/fixtures/uniswap-v4/interfaces/IPoolManagerExtension.sol";
import { Pool, Position, PositionLedger, Protocol } from "./PositionLedger.sol";
import { PoolKey } from "../../../lib/v4-periphery/lib/v4-core/src/types/PoolKey.sol";
import { RegistryErrors } from "../../../src/libraries/Errors.sol";
import { StateLibrary } from "../../../lib/v4-periphery/lib/v4-core/src/libraries/StateLibrary.sol";
import { SwapParams } from "../../../lib/v4-periphery/lib/v4-core/src/types/PoolOperation.sol";
import { TickMath } from "../../../src/asset-modules/UniswapV3/libraries/TickMath.sol";
import { UniswapV4HooksRegistry } from "../../../src/asset-modules/UniswapV4/UniswapV4HooksRegistry.sol";

/**
 * @notice Swaps in the pools with concentrated liquidity, grows their fees and adds liquidity to positions of others.
 */
// forge-lint: disable-next-item(unsafe-typecast)
contract PositionPoolHandler is ConcentratedLiquidityHandler {
    using StateLibrary for IPoolManagerExtension;

    /* //////////////////////////////////////////////////////////////
                                VARIABLES
    ////////////////////////////////////////////////////////////// */

    UniswapV4HooksRegistry internal immutable HOOKS_REGISTRY;
    PositionLedger internal immutable LEDGER;
    IPoolManagerExtension internal immutable POOL_MANAGER;

    uint256[] internal poolIndexes;

    /* //////////////////////////////////////////////////////////////
                               CONSTRUCTOR
    ////////////////////////////////////////////////////////////// */

    constructor(PositionLedger ledger, UniswapV4HooksRegistry hooksRegistry, IPoolManagerExtension poolManager) {
        LEDGER = ledger;
        HOOKS_REGISTRY = hooksRegistry;
        POOL_MANAGER = poolManager;
        for (uint256 i; i < ledger.poolsLength(); ++i) {
            Protocol protocol = ledger.getPool(i).protocol;
            if (protocol == Protocol.UniswapV3 || protocol == Protocol.UniswapV4 || protocol == Protocol.Metadex03CL) {
                poolIndexes.push(i);
            }
        }
    }

    /* //////////////////////////////////////////////////////////////
                             POOL CALLBACKS
    ////////////////////////////////////////////////////////////// */

    receive() external payable { }

    function uniswapV3FlashCallback(uint256, uint256, bytes calldata data) external {
        (uint256 amount0, uint256 amount1) = abi.decode(data, (uint256, uint256));
        _fund(ICLPoolExtension(msg.sender).token0(), msg.sender, amount0);
        _fund(ICLPoolExtension(msg.sender).token1(), msg.sender, amount1);
    }

    function unlockCallback(bytes calldata data) external returns (bytes memory result) {
        (PoolKey memory poolKey, bytes memory callData) = abi.decode(data, (PoolKey, bytes));
        (, result) = address(POOL_MANAGER).call(callData);
        BalanceDelta delta = abi.decode(result, (BalanceDelta));
        _settle(poolKey.currency0, delta.amount0());
        _settle(poolKey.currency1, delta.amount1());
    }

    /* //////////////////////////////////////////////////////////////
                                 ACTIONS
    ////////////////////////////////////////////////////////////// */

    function swap(uint256 poolSeed, uint256 tickSeed) external countCall(this.swap.selector) advanceBlock {
        Pool memory pool = LEDGER.getPool(poolIndexes[poolSeed % poolIndexes.length]);
        if (pool.protocol != Protocol.UniswapV4) {
            _swapTo(this.swap.selector, pool.pool, tickSeed);
            return;
        }
        (uint160 sqrtPriceX96, int24 tick,,) = POOL_MANAGER.getSlot0(pool.poolKey.toId());
        uint160 sqrtPriceLimitX96 = TickMath.getSqrtRatioAtTick(_tickNear(tick, tickSeed));
        if (sqrtPriceLimitX96 == sqrtPriceX96) return;
        SwapParams memory params = SwapParams({
            zeroForOne: sqrtPriceLimitX96 < sqrtPriceX96,
            amountSpecified: -int256(type(int128).max),
            sqrtPriceLimitX96: sqrtPriceLimitX96
        });
        _unlock(this.swap.selector, pool.poolKey, abi.encodeCall(IPoolManager.swap, (pool.poolKey, params, "")));
    }

    function growFees(uint256 poolSeed, uint256 amount0, uint256 amount1)
        external
        countCall(this.growFees.selector)
        advanceBlock
    {
        // Fees of any magnitude for the positions around the pool price.
        Pool memory pool = LEDGER.getPool(poolIndexes[poolSeed % poolIndexes.length]);
        amount0 = bound(amount0, 0, type(uint112).max >> (_nextSeed(amount0) % 112));
        amount1 = bound(amount1, 0, type(uint112).max >> (_nextSeed(amount1) % 112));
        if (pool.protocol != Protocol.UniswapV4) {
            if (ICLPoolExtension(pool.pool).liquidity() == 0) return;
            bytes memory data = abi.encodeWithSignature(
                "flash(address,uint256,uint256,bytes)", address(this), 0, 0, abi.encode(amount0, amount1)
            );
            _call(this.growFees.selector, address(this), pool.pool, data, bytes4(0));
            return;
        }
        if (POOL_MANAGER.getLiquidity(pool.poolKey.toId()) == 0) return;
        bytes memory callData = abi.encodeCall(IPoolManager.donate, (pool.poolKey, amount0, amount1, ""));
        _unlock(this.growFees.selector, pool.poolKey, callData);
    }

    function increaseLiquidity(uint256 positionSeed, uint256 amount0, uint256 amount1)
        external
        countCall(this.increaseLiquidity.selector)
        advanceBlock
    {
        // Anyone can add liquidity to a position of Uniswap V3 or Metadex03, also while an account holds it.
        if (LEDGER.positionsLength() == 0) return;
        (Position memory position, Pool memory pool) = LEDGER.getPosition(positionSeed % LEDGER.positionsLength());
        if (pool.protocol != Protocol.UniswapV3 && pool.protocol != Protocol.Metadex03CL) return;
        INonfungiblePositionManagerExtension.IncreaseLiquidityParams memory params;
        (params.tokenId, params.deadline) = (position.id, type(uint256).max);
        params.amount0Desired = bound(amount0, 0, type(uint112).max >> (_nextSeed(amount0) % 112));
        params.amount1Desired = bound(amount1, 0, type(uint112).max >> (_nextSeed(amount1) % 112));
        _fundAndApprove(pool.underlyingAssets[0], pool.asset, params.amount0Desired);
        _fundAndApprove(pool.underlyingAssets[1], pool.asset, params.amount1Desired);
        bytes memory data = abi.encodeCall(INonfungiblePositionManagerExtension.increaseLiquidity, (params));
        (bool success,) = pool.asset.call(data);
        if (success) successes[this.increaseLiquidity.selector]++;
    }

    function addHooks(uint256 poolSeed) external countCall(this.addHooks.selector) advanceBlock {
        // The asset module of a pool adds its hooks, which only hooks with a remove flag need.
        Pool memory pool = LEDGER.getPool(poolIndexes[poolSeed % poolIndexes.length]);
        if (pool.protocol != Protocol.UniswapV4) return;
        address hooks = address(pool.poolKey.hooks);
        bool hasRemoveFlag = Hooks.hasPermission(uint160(hooks), Hooks.BEFORE_REMOVE_LIQUIDITY_FLAG)
            || Hooks.hasPermission(uint160(hooks), Hooks.AFTER_REMOVE_LIQUIDITY_FLAG);
        bytes4 expected;
        if (!hasRemoveFlag || LEDGER.areHooksAdded(hooks)) expected = RegistryErrors.AssetAlreadyInRegistry.selector;
        bytes memory data = abi.encodeCall(UniswapV4HooksRegistry.addHooks, (2, hooks));
        (bool success,) = _call(this.addHooks.selector, pool.assetModule, address(HOOKS_REGISTRY), data, expected);
        if (success) LEDGER.addHooks(hooks);
    }

    /* //////////////////////////////////////////////////////////////
                             HELPER FUNCTIONS
    ////////////////////////////////////////////////////////////// */

    function _unlock(bytes4 selector, PoolKey memory poolKey, bytes memory callData) internal {
        // The pool manager refuses amounts that do not fit in an int128.
        (bool success,) =
            address(POOL_MANAGER).call(abi.encodeCall(IPoolManager.unlock, (abi.encode(poolKey, callData))));
        if (success) successes[selector]++;
    }

    function _settle(Currency currency, int128 amount) internal {
        address token = Currency.unwrap(currency);
        if (amount > 0) POOL_MANAGER.take(currency, address(this), uint128(amount));
        if (amount >= 0) return;
        uint256 owed = uint256(-int256(amount));
        POOL_MANAGER.sync(currency);
        _fund(token, token == address(0) ? address(this) : address(POOL_MANAGER), owed);
        POOL_MANAGER.settle{ value: token == address(0) ? owed : 0 }();
    }
}
