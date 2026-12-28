/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { BaseHandler } from "./BaseHandler.sol";
import { ERC20Mock } from "../../utils/mocks/tokens/ERC20Mock.sol";
import { FixedPointMathLib } from "../../../lib/solmate/src/utils/FixedPointMathLib.sol";
import { IMetadex03V2Pool } from "../../utils/fixtures/metadex03/interfaces/IMetadex03V2Pool.sol";

/**
 * @notice Common logic needed by all handlers that hold liquidity of Metadex03 pools.
 */
abstract contract Metadex03LiquidityHandler is BaseHandler {
    using FixedPointMathLib for uint256;

    /* //////////////////////////////////////////////////////////////
                                CONSTANTS
    ////////////////////////////////////////////////////////////// */

    uint256 internal constant MAX_STABLE_RESERVE = 15_511_800_964;

    /* //////////////////////////////////////////////////////////////
                                VARIABLES
    ////////////////////////////////////////////////////////////// */

    IMetadex03V2Pool[] internal pools;

    /* //////////////////////////////////////////////////////////////
                               CONSTRUCTOR
    ////////////////////////////////////////////////////////////// */

    constructor(IMetadex03V2Pool[] memory pools_) {
        pools = pools_;
    }

    /* //////////////////////////////////////////////////////////////
                             HELPER FUNCTIONS
    ////////////////////////////////////////////////////////////// */

    function _poolAt(uint256 seed) internal view returns (IMetadex03V2Pool pool) {
        pool = pools[seed % pools.length];
    }

    function _maxReserve(IMetadex03V2Pool pool, address token) internal view returns (uint256 maxReserve) {
        // A pool holds at most what an exposure can count, a stable pool what its invariant can.
        maxReserve = type(uint112).max;
        if (pool.POOL_TYPE() == "V2_STABLE") maxReserve = MAX_STABLE_RESERVE * 10 ** ERC20Mock(token).decimals();
    }

    function _addLiquidity(IMetadex03V2Pool pool, address to, uint256 seed) internal returns (uint256 liquidity) {
        // Liquidity of any magnitude in the proportion of the reserves, at most what the pool can still take.
        (address token0, address token1) = pool.tokens();
        uint256 totalSupply = pool.totalSupply();
        (uint256 reserve0, uint256 reserve1,) = pool.getReserves();
        liquidity = totalSupply.mulDivDown(_maxReserve(pool, token0) - reserve0, reserve0);
        uint256 maxLiquidity = totalSupply.mulDivDown(_maxReserve(pool, token1) - reserve1, reserve1);
        if (maxLiquidity < liquidity) liquidity = maxLiquidity;
        liquidity = bound(seed, 0, liquidity >> (_nextSeed(seed) % 112));
        if (liquidity == 0) return 0;

        ERC20Mock(token0).mint(address(pool), liquidity.mulDivUp(reserve0, totalSupply));
        ERC20Mock(token1).mint(address(pool), liquidity.mulDivUp(reserve1, totalSupply));
        liquidity = pool.mint(to);
    }
}
