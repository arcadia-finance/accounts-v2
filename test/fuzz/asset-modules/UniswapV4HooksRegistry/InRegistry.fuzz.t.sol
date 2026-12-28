/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { Hooks } from "../../../../lib/v4-periphery/lib/v4-core/src/libraries/Hooks.sol";
import { UniswapV4HooksRegistry_Fuzz_Test } from "./_UniswapV4HooksRegistry.fuzz.t.sol";

/**
 * @notice Fuzz tests for the function "InRegistry" of contract "UniswapV4HooksRegistry".
 */
contract InRegistry_UniswapV4HooksRegistry_Fuzz_Test is UniswapV4HooksRegistry_Fuzz_Test {
    /* ///////////////////////////////////////////////////////////////
                              SETUP
    /////////////////////////////////////////////////////////////// */

    function setUp() public override {
        UniswapV4HooksRegistry_Fuzz_Test.setUp();
    }

    /*//////////////////////////////////////////////////////////////
                              TESTS
    //////////////////////////////////////////////////////////////*/
    function testFuzz_Success_inRegistry_False() public view {
        // Given: A hook contract that has the BEFORE and AFTER_REMOVE_LIQUIDITY_FLAG and is not added yet
        address hook = address(unvalidHook);
        // When: Calling inRegistry()
        // Then: It should return "false"
        assertEq(v4HooksRegistry.inRegistry(hook), false);
    }

    function testFuzz_Success_inRegistry_False_OnlyBeforeRemoveLiquidityFlag(address hooks) public view {
        // Given: Hooks with the before and without the after remove liquidity flag.
        hooks = address(uint160(hooks) & ~Hooks.AFTER_REMOVE_LIQUIDITY_FLAG | Hooks.BEFORE_REMOVE_LIQUIDITY_FLAG);

        // When: The hooks are looked up before they are added.
        // Then: They are not in the registry.
        assertFalse(v4HooksRegistry.inRegistry(hooks));
    }

    function testFuzz_Success_inRegistry_False_OnlyAfterRemoveLiquidityFlag(address hooks) public view {
        // Given: Hooks with the after and without the before remove liquidity flag.
        hooks = address(uint160(hooks) & ~Hooks.BEFORE_REMOVE_LIQUIDITY_FLAG | Hooks.AFTER_REMOVE_LIQUIDITY_FLAG);

        // When: The hooks are looked up before they are added.
        // Then: They are not in the registry.
        assertFalse(v4HooksRegistry.inRegistry(hooks));
    }

    function testFuzz_Success_inRegistry_WithFlags() public {
        // Given: A hook contract that has the BEFORE and AFTER_REMOVE_LIQUIDITY_FLAG
        address hook = address(unvalidHook);
        // And: Hook is added to the Registry
        vm.prank(address(uniswapV4AM));
        v4HooksRegistry.addHooks(2, hook);
        // When: Calling inRegistry()
        // Then: It should return "true"
        assertEq(v4HooksRegistry.inRegistry(hook), true);
    }

    function testFuzz_Success_inRegistry_OnlyBeforeRemoveLiquidityFlag(address hooks) public {
        // Given: Hooks with the before and without the after remove liquidity flag.
        hooks = address(uint160(hooks) & ~Hooks.AFTER_REMOVE_LIQUIDITY_FLAG | Hooks.BEFORE_REMOVE_LIQUIDITY_FLAG);

        // And: The hooks are added to the registry.
        vm.prank(address(uniswapV4AM));
        v4HooksRegistry.addHooks(2, hooks);

        // When: The hooks are looked up.
        // Then: They are in the registry.
        assertTrue(v4HooksRegistry.inRegistry(hooks));
    }

    function testFuzz_Success_inRegistry_OnlyAfterRemoveLiquidityFlag(address hooks) public {
        // Given: Hooks with the after and without the before remove liquidity flag.
        hooks = address(uint160(hooks) & ~Hooks.BEFORE_REMOVE_LIQUIDITY_FLAG | Hooks.AFTER_REMOVE_LIQUIDITY_FLAG);

        // And: The hooks are added to the registry.
        vm.prank(address(uniswapV4AM));
        v4HooksRegistry.addHooks(2, hooks);

        // When: The hooks are looked up.
        // Then: They are in the registry.
        assertTrue(v4HooksRegistry.inRegistry(hooks));
    }

    function testFuzz_Success_inRegistry_DefaultV4AM() public view {
        // Given: A hook contract that does not include BEFORE and AFTER_REMOVE_LIQUIDITY_FLAG
        address hook = address(validHook);
        // When: Calling inRegistry()
        // Then: It should return "true"
        assertEq(v4HooksRegistry.inRegistry(hook), true);
    }

    function testFuzz_Success_inRegistry_NoRemoveLiquidityFlag(address hooks) public view {
        // Given: Hooks without a remove liquidity flag.
        hooks = address(uint160(hooks) & ~(Hooks.BEFORE_REMOVE_LIQUIDITY_FLAG | Hooks.AFTER_REMOVE_LIQUIDITY_FLAG));

        // When: The hooks are looked up.
        // Then: They are in the registry.
        assertTrue(v4HooksRegistry.inRegistry(hooks));
    }

    function testFuzz_Success_inRegistry_ZeroAddress(address caller) public {
        // Given: No hooks, the zero address.

        // When: Any caller looks up the zero address.
        // Then: It is in the registry.
        vm.prank(caller);
        assertTrue(v4HooksRegistry.inRegistry(address(0)));
    }
}
