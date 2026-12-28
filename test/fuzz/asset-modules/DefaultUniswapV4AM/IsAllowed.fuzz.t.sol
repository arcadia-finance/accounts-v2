/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { DefaultUniswapV4AM_Fuzz_Test } from "./_DefaultUniswapV4AM.fuzz.t.sol";
import { ERC20Mock } from "../../../utils/mocks/tokens/ERC20Mock.sol";
import { Hooks } from "../../../../lib/v4-periphery/lib/v4-core/src/libraries/Hooks.sol";
import { IHooks } from "../../../../lib/v4-periphery/lib/v4-core/src/interfaces/IHooks.sol";
import { PoolKey } from "../../../../lib/v4-periphery/lib/v4-core/src/types/PoolKey.sol";
import { TickMath } from "../../../../lib/v4-periphery/lib/v4-core/src/libraries/TickMath.sol";

/**
 * @notice Fuzz tests for the function "isAllowed" of contract "DefaultUniswapV4AM".
 */
// forge-lint: disable-next-item(unsafe-typecast)
contract IsAllowed_DefaultUniswapV4AM_Fuzz_Test is DefaultUniswapV4AM_Fuzz_Test {
    /* ///////////////////////////////////////////////////////////////
                              SETUP
    /////////////////////////////////////////////////////////////// */

    function setUp() public override {
        DefaultUniswapV4AM_Fuzz_Test.setUp();
    }

    /*//////////////////////////////////////////////////////////////
                              TESTS
    //////////////////////////////////////////////////////////////*/
    function testFuzz_Success_isAllowed_Negative_UnknownAsset(address asset, uint256 assetId) public view {
        vm.assume(asset != address(positionManagerV4));

        assertFalse(uniswapV4AM.isAllowed(asset, assetId));
    }

    function testFuzz_Success_isAllowed_Negative_UnknownAssetIdOfPosition(
        address asset,
        uint96 tokenId,
        int24 tickLower,
        int24 tickUpper,
        uint128 liquidity
    ) public {
        // Given: A position of two allowed tokens.
        setPositionWithHooks(address(validHook), tokenId, tickLower, tickUpper, liquidity);

        // And: The asset is not the position manager.
        vm.assume(asset != address(positionManagerV4));

        // When: The asset is checked with the id of the position.
        // Then: It is not allowed.
        assertFalse(uniswapV4AM.isAllowed(asset, tokenId));
    }

    function testFuzz_Success_isAllowed_Negative_UnknownId(uint256 assetId) public view {
        assertFalse(uniswapV4AM.isAllowed(address(positionManagerV4), assetId));
    }

    function testFuzz_Success_isAllowed_Negative_UnknownIdNativeTokenAllowed(uint256 assetId) public {
        // Given: The native token is allowed.
        addNativeTokenToArcadia(address(0), 1e18);

        // When: An id without a position is checked.
        // Then: It is not allowed.
        assertFalse(uniswapV4AM.isAllowed(address(positionManagerV4), assetId));
    }

    function testFuzz_Success_isAllowed_Negative_BurnedId(int24 tickLower, int24 tickUpper, uint256 liquidity) public {
        // Given: A position that is burned.
        uint256 tokenId = mintAndBurnPosition(tickLower, tickUpper, liquidity);

        // And: The native token is allowed.
        addNativeTokenToArcadia(address(0), 1e18);

        // When: The position is checked.
        // Then: It is not allowed.
        assertFalse(uniswapV4AM.isAllowed(address(positionManagerV4), tokenId));
    }

    function testFuzz_Success_isAllowListed_Negative_NonAllowedHook(
        uint80 tokenId,
        int24 tickLower,
        int24 tickUpper,
        uint128 liquidity
    ) public {
        // Given: Valid ticks.
        (tickLower, tickUpper) = givenValidTicks(tickLower, tickUpper);

        // Initializes a pool with hooks that are not allowed.
        stablePoolKey = initializePoolV4(
            address(mockERC20.stable1),
            address(mockERC20.stable2),
            TickMath.getSqrtPriceAtTick(0),
            address(unvalidHook),
            500,
            10
        );

        // And: Liquidity is not-zero
        liquidity = uint128(bound(liquidity, 1, type(uint128).max));
        bytes32 positionKey =
            keccak256(abi.encodePacked(address(positionManagerV4), tickLower, tickUpper, bytes32(uint256(tokenId))));
        poolManager.setPositionLiquidity(stablePoolKey.toId(), positionKey, liquidity);
        positionManagerV4.setPosition(users.owner, stablePoolKey, tickLower, tickUpper, tokenId);

        // When: Calling isAllowed().
        // Then: It should return false.
        assertFalse(uniswapV4AM.isAllowed(address(positionManagerV4), tokenId));
    }

    function testFuzz_Success_isAllowed_Negative_OnlyBeforeRemoveLiquidityFlag(
        address hooks,
        uint96 tokenId,
        int24 tickLower,
        int24 tickUpper,
        uint128 liquidity
    ) public {
        // Given: Hooks with the before and without the after remove liquidity flag.
        hooks = address(uint160(hooks) & ~Hooks.AFTER_REMOVE_LIQUIDITY_FLAG | Hooks.BEFORE_REMOVE_LIQUIDITY_FLAG);

        // And: A position in a pool of two allowed tokens with those hooks.
        setPositionWithHooks(hooks, tokenId, tickLower, tickUpper, liquidity);

        // When: The position is checked.
        // Then: It is not allowed.
        assertFalse(uniswapV4AM.isAllowed(address(positionManagerV4), tokenId));
    }

    function testFuzz_Success_isAllowed_Negative_OnlyAfterRemoveLiquidityFlag(
        address hooks,
        uint96 tokenId,
        int24 tickLower,
        int24 tickUpper,
        uint128 liquidity
    ) public {
        // Given: Hooks with the after and without the before remove liquidity flag.
        hooks = address(uint160(hooks) & ~Hooks.BEFORE_REMOVE_LIQUIDITY_FLAG | Hooks.AFTER_REMOVE_LIQUIDITY_FLAG);

        // And: A position in a pool of two allowed tokens with those hooks.
        setPositionWithHooks(hooks, tokenId, tickLower, tickUpper, liquidity);

        // When: The position is checked.
        // Then: It is not allowed.
        assertFalse(uniswapV4AM.isAllowed(address(positionManagerV4), tokenId));
    }

    function testFuzz_Success_isAllowListed_Negative_NonAllowedUnderlyingAsset(
        uint96 tokenId,
        int24 tickLower,
        int24 tickUpper,
        uint128 liquidity
    ) public {
        // Given : Valid ticks
        (tickLower, tickUpper) = givenValidTicks(tickLower, tickUpper);

        // And : Creating a LP-position of two underlying assets: token1 and token4.
        // And : Token 4 is not added yet to Primary AM.
        stablePoolKey = initializePoolV4(
            address(mockERC20.token1),
            address(mockERC20.token4),
            TickMath.getSqrtPriceAtTick(0),
            address(validHook),
            500,
            10
        );

        // And : Liquidity is not-zero
        liquidity = uint128(bound(liquidity, 1, type(uint128).max));
        bytes32 positionKey =
            keccak256(abi.encodePacked(address(positionManagerV4), tickLower, tickUpper, bytes32(uint256(tokenId))));
        poolManager.setPositionLiquidity(stablePoolKey.toId(), positionKey, liquidity);
        positionManagerV4.setPosition(users.owner, stablePoolKey, tickLower, tickUpper, tokenId);

        // When : Calling isAllowed()
        // Then : It should return false (as Token4 not added to the Registry)
        assertFalse(uniswapV4AM.isAllowed(address(positionManagerV4), tokenId));
    }

    function testFuzz_Success_isAllowed_Negative_BothUnderlyingAssetsNonAllowed(
        uint96 tokenId,
        int24 tickLower,
        int24 tickUpper,
        uint128 liquidity
    ) public {
        // Given: A pool of two tokens that are not added to an asset module.
        token0 = new ERC20Mock("Token 0", "TOK0", 18);
        token1 = new ERC20Mock("Token 1", "TOK1", 18);
        stablePoolKey = initializePoolV4(
            address(token0), address(token1), TickMath.getSqrtPriceAtTick(0), address(validHook), 500, 1
        );

        // And: A position with liquidity.
        setPositionWithHooks(address(validHook), tokenId, tickLower, tickUpper, liquidity);

        // When: The position is checked.
        // Then: It is not allowed.
        assertFalse(uniswapV4AM.isAllowed(address(positionManagerV4), tokenId));
    }

    function testFuzz_Success_isAllowed_Negative_NonAllowedUnderlyingAssetAndZeroLiquidity(
        bool token0Allowed,
        uint96 tokenId,
        int24 tickLower,
        int24 tickUpper
    ) public {
        // Given: A pool with one token that is not added to an asset module.
        token0 = new ERC20Mock("Token 0", "TOK0", 18);
        token1 = new ERC20Mock("Token 1", "TOK1", 18);
        (token0, token1) = address(token0) < address(token1) ? (token0, token1) : (token1, token0);
        addAssetToArcadia(token0Allowed ? address(token0) : address(token1), 1e18);
        randomPoolKey = initializePoolV4(
            address(token0), address(token1), TickMath.getSqrtPriceAtTick(0), address(validHook), 500, 1
        );

        // And: A position without liquidity.
        (tickLower, tickUpper) = givenValidTicks(tickLower, tickUpper);
        positionManagerV4.setPosition(users.owner, randomPoolKey, tickLower, tickUpper, tokenId);

        // When: The position is checked.
        // Then: It is not allowed.
        assertFalse(uniswapV4AM.isAllowed(address(positionManagerV4), tokenId));
    }

    function testFuzz_Success_isAllowed_Negative_ZeroLiquidity(uint96 tokenId, int24 tickLower, int24 tickUpper)
        public
    {
        // Given : Valid ticks
        (tickLower, tickUpper) = givenValidTicks(tickLower, tickUpper);

        // And : Position is set (with 0 liquidity)
        positionManagerV4.setPosition(users.owner, stablePoolKey, tickLower, tickUpper, tokenId);

        // Test that UniV4 lp with 0 liquidity is not allowed.
        assertFalse(uniswapV4AM.isAllowed(address(positionManagerV4), tokenId));
    }

    function testFuzz_Success_isAllowed_Positive(uint96 tokenId, int24 tickLower, int24 tickUpper, uint128 liquidity)
        public
    {
        // Given : Valid ticks
        (tickLower, tickUpper) = givenValidTicks(tickLower, tickUpper);

        // And : Liquidity is not-zero
        liquidity = uint128(bound(liquidity, 1, type(uint128).max));
        bytes32 positionKey =
            keccak256(abi.encodePacked(address(positionManagerV4), tickLower, tickUpper, bytes32(uint256(tokenId))));
        poolManager.setPositionLiquidity(stablePoolKey.toId(), positionKey, liquidity);
        positionManagerV4.setPosition(users.owner, stablePoolKey, tickLower, tickUpper, tokenId);

        // Test that UniV4 LP with valid underlying tokens is allowed.
        assertTrue(uniswapV4AM.isAllowed(address(positionManagerV4), tokenId));
    }

    function testFuzz_Success_isAllowed_Positive_NoHooks(
        uint96 tokenId,
        int24 tickLower,
        int24 tickUpper,
        uint128 liquidity
    ) public {
        // Given: A position in a pool of two allowed tokens without hooks.
        setPositionWithHooks(address(0), tokenId, tickLower, tickUpper, liquidity);

        // When: The position is checked.
        // Then: It is allowed.
        assertTrue(uniswapV4AM.isAllowed(address(positionManagerV4), tokenId));
    }

    function testFuzz_Success_isAllowed_NativeToken(uint96 tokenId, int24 tickLower, int24 tickUpper, uint128 liquidity)
        public
    {
        // Given : Valid ticks
        (tickLower, tickUpper) = givenValidTicks(tickLower, tickUpper);

        // And : Liquidity is not-zero
        liquidity = uint128(bound(liquidity, 1, type(uint128).max));
        bytes32 positionKey =
            keccak256(abi.encodePacked(address(positionManagerV4), tickLower, tickUpper, bytes32(uint256(tokenId))));
        poolManager.setPositionLiquidity(nativeTokenPoolKey.toId(), positionKey, liquidity);
        positionManagerV4.setPosition(users.owner, nativeTokenPoolKey, tickLower, tickUpper, tokenId);

        // And : Native token is allowed.
        addNativeTokenToArcadia(address(0), 1e18);

        // Test that UniV4 LP with valid underlying tokens is allowed.
        assertTrue(uniswapV4AM.isAllowed(address(positionManagerV4), tokenId));
    }
}
