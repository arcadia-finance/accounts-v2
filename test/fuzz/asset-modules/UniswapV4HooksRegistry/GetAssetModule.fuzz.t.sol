/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { Hooks } from "../../../../lib/v4-periphery/lib/v4-core/src/libraries/Hooks.sol";
import { IHooks } from "../../../../lib/v4-periphery/lib/v4-core/src/interfaces/IHooks.sol";
import { PoolKey } from "../../../../lib/v4-periphery/lib/v4-core/src/types/PoolKey.sol";
import { TickMath } from "../../../../lib/v4-periphery/lib/v4-core/src/libraries/TickMath.sol";
import { UniswapV4HooksRegistry_Fuzz_Test } from "./_UniswapV4HooksRegistry.fuzz.t.sol";

/**
 * @notice Fuzz tests for the function "getAssetModule" of contract "UniswapV4HooksRegistry".
 */
// forge-lint: disable-next-item(unsafe-typecast)
contract GetAssetModule_UniswapV4HooksRegistry_Fuzz_Test is UniswapV4HooksRegistry_Fuzz_Test {
    /* ///////////////////////////////////////////////////////////////
                              SETUP
    /////////////////////////////////////////////////////////////// */

    function setUp() public override {
        UniswapV4HooksRegistry_Fuzz_Test.setUp();
    }

    /*//////////////////////////////////////////////////////////////
                              TESTS
    //////////////////////////////////////////////////////////////*/
    function testFuzz_Success_getAssetModule_NoAM(uint96 tokenId, int24 tickLower, int24 tickUpper, uint128 liquidity)
        public
    {
        // Given : Valid ticks
        (tickLower, tickUpper) = givenValidTicks(tickLower, tickUpper);

        // And: A pool with hooks that are not allowed.
        randomPoolKey = initializePoolV4(
            address(mockERC20.stable1),
            address(mockERC20.stable2),
            TickMath.getSqrtPriceAtTick(0),
            address(unvalidHook),
            500,
            10
        );

        // And : Liquidity is not-zero
        liquidity = uint128(bound(liquidity, 1, type(uint128).max));
        bytes32 positionKey =
            keccak256(abi.encodePacked(address(positionManagerV4), tickLower, tickUpper, bytes32(uint256(tokenId))));
        poolManager.setPositionLiquidity(stablePoolKey.toId(), positionKey, liquidity);
        positionManagerV4.setPosition(users.owner, randomPoolKey, tickLower, tickUpper, tokenId);

        // When: Calling getAssetModule()
        address assetModule = v4HooksRegistry.getAssetModule(tokenId);

        // Then: It should return the zero address.
        assertEq(assetModule, address(0));
    }

    function testFuzz_Success_getAssetModule_NoAM_OnlyBeforeRemoveLiquidityFlag(
        address hooks,
        uint96 tokenId,
        int24 tickLower,
        int24 tickUpper,
        uint128 liquidity
    ) public {
        // Given: Hooks with the before and without the after remove liquidity flag.
        hooks = address(uint160(hooks) & ~Hooks.AFTER_REMOVE_LIQUIDITY_FLAG | Hooks.BEFORE_REMOVE_LIQUIDITY_FLAG);

        // And: A position in a pool with those hooks.
        setPositionWithHooks(hooks, tokenId, tickLower, tickUpper, liquidity);

        // When: The asset module of the position is read.
        // Then: It is the zero address.
        assertEq(v4HooksRegistry.getAssetModule(tokenId), address(0));
    }

    function testFuzz_Success_getAssetModule_NoAM_OnlyAfterRemoveLiquidityFlag(
        address hooks,
        uint96 tokenId,
        int24 tickLower,
        int24 tickUpper,
        uint128 liquidity
    ) public {
        // Given: Hooks with the after and without the before remove liquidity flag.
        hooks = address(uint160(hooks) & ~Hooks.BEFORE_REMOVE_LIQUIDITY_FLAG | Hooks.AFTER_REMOVE_LIQUIDITY_FLAG);

        // And: A position in a pool with those hooks.
        setPositionWithHooks(hooks, tokenId, tickLower, tickUpper, liquidity);

        // When: The asset module of the position is read.
        // Then: It is the zero address.
        assertEq(v4HooksRegistry.getAssetModule(tokenId), address(0));
    }

    function testFuzz_Success_getAssetModule_InvalidTokenId(uint96 tokenId) public view {
        // Given : tokenId is invalid as no positions are previously minted
        // When : Calling getAssetModule()
        address assetModule = v4HooksRegistry.getAssetModule(tokenId);

        // Then : It should return the zero address
        assertEq(assetModule, address(0));
    }

    function testFuzz_Success_getAssetModule_BurnedId(int24 tickLower, int24 tickUpper, uint256 liquidity) public {
        // Given: A position that is burned.
        uint256 tokenId = mintAndBurnPosition(tickLower, tickUpper, liquidity);

        // When: The asset module of the position is read.
        // Then: It is the zero address.
        assertEq(v4HooksRegistry.getAssetModule(tokenId), address(0));
    }

    function testFuzz_Success_getAssetModule_SpecificV4AM(
        address assetModule,
        uint96 tokenId,
        int24 tickLower,
        int24 tickUpper,
        uint128 liquidity
    ) public {
        // Given : Valid ticks
        (tickLower, tickUpper) = givenValidTicks(tickLower, tickUpper);

        // And: A pool with hooks that are not allowed.
        randomPoolKey = initializePoolV4(
            address(mockERC20.stable1),
            address(mockERC20.stable2),
            TickMath.getSqrtPriceAtTick(0),
            address(unvalidHook),
            500,
            10
        );

        // And : Liquidity is not-zero
        liquidity = uint128(bound(liquidity, 1, type(uint128).max));
        bytes32 positionKey =
            keccak256(abi.encodePacked(address(positionManagerV4), tickLower, tickUpper, bytes32(uint256(tokenId))));
        poolManager.setPositionLiquidity(stablePoolKey.toId(), positionKey, liquidity);
        positionManagerV4.setPosition(users.owner, randomPoolKey, tickLower, tickUpper, tokenId);

        // And: Hooks is added to the Registry.
        v4HooksRegistry.setHooksToAssetModule(address(unvalidHook), assetModule);

        // When: Calling getAssetModule()
        address assetModule_ = v4HooksRegistry.getAssetModule(tokenId);

        // Then: It should return the correct asset module.
        assertEq(assetModule, assetModule_);
    }

    function testFuzz_Success_getAssetModule_SpecificV4AM_OnlyBeforeRemoveLiquidityFlag(
        address hooks,
        address assetModule,
        uint96 tokenId,
        int24 tickLower,
        int24 tickUpper,
        uint128 liquidity
    ) public {
        // Given: Hooks with the before and without the after remove liquidity flag.
        hooks = address(uint160(hooks) & ~Hooks.AFTER_REMOVE_LIQUIDITY_FLAG | Hooks.BEFORE_REMOVE_LIQUIDITY_FLAG);

        // And: The hooks have their own asset module.
        v4HooksRegistry.setHooksToAssetModule(hooks, assetModule);

        // And: A position in a pool with those hooks.
        setPositionWithHooks(hooks, tokenId, tickLower, tickUpper, liquidity);

        // When: The asset module of the position is read.
        // Then: It is the asset module of the hooks.
        assertEq(v4HooksRegistry.getAssetModule(tokenId), assetModule);
    }

    function testFuzz_Success_getAssetModule_SpecificV4AM_OnlyAfterRemoveLiquidityFlag(
        address hooks,
        address assetModule,
        uint96 tokenId,
        int24 tickLower,
        int24 tickUpper,
        uint128 liquidity
    ) public {
        // Given: Hooks with the after and without the before remove liquidity flag.
        hooks = address(uint160(hooks) & ~Hooks.BEFORE_REMOVE_LIQUIDITY_FLAG | Hooks.AFTER_REMOVE_LIQUIDITY_FLAG);

        // And: The hooks have their own asset module.
        v4HooksRegistry.setHooksToAssetModule(hooks, assetModule);

        // And: A position in a pool with those hooks.
        setPositionWithHooks(hooks, tokenId, tickLower, tickUpper, liquidity);

        // When: The asset module of the position is read.
        // Then: It is the asset module of the hooks.
        assertEq(v4HooksRegistry.getAssetModule(tokenId), assetModule);
    }

    function testFuzz_Success_getAssetModule_DefaultV4AM_NoHooks(
        uint96 tokenId,
        int24 tickLower,
        int24 tickUpper,
        uint128 liquidity
    ) public {
        // Given: A position in a pool without hooks.
        setPositionWithHooks(address(0), tokenId, tickLower, tickUpper, liquidity);

        // When: The asset module of the position is read.
        // Then: It is the default asset module.
        assertEq(v4HooksRegistry.getAssetModule(tokenId), address(uniswapV4AM));
    }

    function testFuzz_Success_getAssetModule_DefaultV4AM(
        uint96 tokenId,
        int24 tickLower,
        int24 tickUpper,
        uint128 liquidity
    ) public {
        // Given : Valid ticks
        (tickLower, tickUpper) = givenValidTicks(tickLower, tickUpper);

        // And : Liquidity is not-zero
        liquidity = uint128(bound(liquidity, 1, type(uint128).max));
        bytes32 positionKey =
            keccak256(abi.encodePacked(address(positionManagerV4), tickLower, tickUpper, bytes32(uint256(tokenId))));
        poolManager.setPositionLiquidity(stablePoolKey.toId(), positionKey, liquidity);
        positionManagerV4.setPosition(users.owner, stablePoolKey, tickLower, tickUpper, tokenId);

        // When: Calling getAssetModule()
        address assetModule = v4HooksRegistry.getAssetModule(tokenId);

        // Then: It should return the correct asset module.
        assertEq(assetModule, address(uniswapV4AM));
    }
}
