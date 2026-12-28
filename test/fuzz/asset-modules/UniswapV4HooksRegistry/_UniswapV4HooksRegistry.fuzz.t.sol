/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { DefaultUniswapV4AM_Fuzz_Test } from "../DefaultUniswapV4AM/_DefaultUniswapV4AM.fuzz.t.sol";
import { Hooks } from "../../../../lib/v4-periphery/lib/v4-core/src/libraries/Hooks.sol";
import { IHooks } from "../../../../lib/v4-periphery/lib/v4-core/src/interfaces/IHooks.sol";
import { PoolKey } from "../../../../lib/v4-periphery/lib/v4-core/src/types/PoolKey.sol";

/**
 * @notice Common logic needed by all "DefaultUniswapV4AM" fuzz tests.
 */
// forge-lint: disable-next-item(unsafe-typecast)
abstract contract UniswapV4HooksRegistry_Fuzz_Test is DefaultUniswapV4AM_Fuzz_Test {
    /* ///////////////////////////////////////////////////////////////
                              CONSTANTS
    /////////////////////////////////////////////////////////////// */

    /* ///////////////////////////////////////////////////////////////
                              VARIABLES
    /////////////////////////////////////////////////////////////// */

    /* ///////////////////////////////////////////////////////////////
                              SETUP
    /////////////////////////////////////////////////////////////// */

    function setUp() public virtual override(DefaultUniswapV4AM_Fuzz_Test) {
        DefaultUniswapV4AM_Fuzz_Test.setUp();
    }

    /*////////////////////////////////////////////////////////////////
                        HELPER FUNCTIONS
    ////////////////////////////////////////////////////////////////*/

    function setPositionWithoutAssetModule(
        uint96 tokenId,
        int24 tickLower,
        int24 tickUpper,
        uint128 liquidity,
        address hooks,
        uint8 flags
    ) internal returns (address) {
        // Stages a position in a pool whose hooks have a remove liquidity flag and no asset module.
        hooks = address(
            uint160(hooks) & ~(Hooks.BEFORE_REMOVE_LIQUIDITY_FLAG | Hooks.AFTER_REMOVE_LIQUIDITY_FLAG)
                | uint160(bound(flags, 1, 3)) * Hooks.AFTER_REMOVE_LIQUIDITY_FLAG
        );
        setPositionWithHooks(hooks, tokenId, tickLower, tickUpper, liquidity);

        return hooks;
    }
}
