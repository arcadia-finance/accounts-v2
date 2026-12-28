/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { Hooks } from "../../../../lib/v4-periphery/lib/v4-core/src/libraries/Hooks.sol";
import { RegistryErrors } from "../../../../src/libraries/Errors.sol";
import { UniswapV4HooksRegistry } from "../../../../src/asset-modules/UniswapV4/UniswapV4HooksRegistry.sol";
import { UniswapV4HooksRegistry_Fuzz_Test } from "./_UniswapV4HooksRegistry.fuzz.t.sol";

/**
 * @notice Fuzz tests for the function "AddHooks" of contract "UniswapV4HooksRegistry".
 */
// forge-lint: disable-next-item(unsafe-typecast)
contract AddHooks_UniswapV4HooksRegistry_Fuzz_Test is UniswapV4HooksRegistry_Fuzz_Test {
    /* ///////////////////////////////////////////////////////////////
                              SETUP
    /////////////////////////////////////////////////////////////// */

    function setUp() public override {
        UniswapV4HooksRegistry_Fuzz_Test.setUp();
    }

    /*//////////////////////////////////////////////////////////////
                              TESTS
    //////////////////////////////////////////////////////////////*/
    function testFuzz_Revert_addHooks_OnlyAssetModule(address caller, uint96 assetType, address hooks) public {
        // Given: caller is not an Asset Module.
        vm.assume(!v4HooksRegistry.isAssetModule(caller));

        // When: Calling addHooks
        // Then: It should revert
        vm.prank(caller);
        vm.expectRevert(RegistryErrors.OnlyAssetModule.selector);
        v4HooksRegistry.addHooks(assetType, hooks);
    }

    function testFuzz_Revert_addHooks_InvalidAssetType(uint96 assetType, address hooks) public {
        // Given: Asset type != 2
        vm.assume(assetType != 2);

        // When: Calling addHooks
        // Then: It should revert
        vm.prank(address(uniswapV4AM));
        vm.expectRevert(RegistryErrors.InvalidAssetType.selector);
        v4HooksRegistry.addHooks(assetType, hooks);
    }

    function testFuzz_revert_addHooks_AssetAlreadyInRegistry() public {
        // When: Calling addHooks
        // Then: It should revert
        vm.prank(address(uniswapV4AM));
        vm.expectRevert(RegistryErrors.AssetAlreadyInRegistry.selector);
        v4HooksRegistry.addHooks(2, address(validHook));
    }

    function testFuzz_Revert_addHooks_AssetAlreadyInRegistry_RemoveLiquidityFlag(address hooks, uint8 flags) public {
        // Given: Hooks with a remove liquidity flag that are already added.
        hooks = address(
            uint160(hooks) & ~(Hooks.BEFORE_REMOVE_LIQUIDITY_FLAG | Hooks.AFTER_REMOVE_LIQUIDITY_FLAG)
                | uint160(bound(flags, 1, 3)) * Hooks.AFTER_REMOVE_LIQUIDITY_FLAG
        );
        vm.prank(address(uniswapV4AM));
        v4HooksRegistry.addHooks(2, hooks);

        // When: The hooks are added again.
        // Then: It reverts.
        vm.prank(address(uniswapV4AM));
        vm.expectRevert(RegistryErrors.AssetAlreadyInRegistry.selector);
        v4HooksRegistry.addHooks(2, hooks);
    }

    function testFuzz_success_addHooks() public {
        // Given: Hook address that has not been added yet
        address newHook = address(unvalidHook);

        // When: Calling addHooks
        // Then: It should revert
        vm.prank(address(uniswapV4AM));
        vm.expectEmit();
        emit UniswapV4HooksRegistry.HooksAdded(newHook, address(uniswapV4AM));
        v4HooksRegistry.addHooks(2, address(newHook));

        // And: Values should be set
        assertTrue(v4HooksRegistry.inRegistry(newHook));
        assertEq(v4HooksRegistry.hooksToAssetModule(newHook), address(uniswapV4AM));
    }

    function testFuzz_Success_addHooks_OnlyBeforeRemoveLiquidityFlag(address assetModule, address hooks) public {
        // Given: Hooks with the before and without the after remove liquidity flag.
        hooks = address(uint160(hooks) & ~Hooks.AFTER_REMOVE_LIQUIDITY_FLAG | Hooks.BEFORE_REMOVE_LIQUIDITY_FLAG);

        // And: The caller is an asset module.
        v4HooksRegistry.setAssetModule(assetModule);

        // When: The hooks are added.
        vm.prank(assetModule);
        vm.expectEmit(address(v4HooksRegistry));
        emit UniswapV4HooksRegistry.HooksAdded(hooks, assetModule);
        v4HooksRegistry.addHooks(2, hooks);

        // Then: The hooks are in the registry with the caller as asset module.
        assertTrue(v4HooksRegistry.inRegistry(hooks));
        assertEq(v4HooksRegistry.hooksToAssetModule(hooks), assetModule);
    }
}
