/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { AssetModule } from "../../../../src/asset-modules/abstracts/AbstractAM.sol";
import { DefaultUniswapV4AM } from "../../../../src/asset-modules/UniswapV4/DefaultUniswapV4AM.sol";
import { DefaultUniswapV4AM_Fuzz_Test } from "./_DefaultUniswapV4AM.fuzz.t.sol";
import { ERC20Mock } from "../../../utils/mocks/tokens/ERC20Mock.sol";

/**
 * @notice Fuzz tests for the function "processDirectDeposit" of contract "DefaultUniswapV4AM".
 */
// forge-lint: disable-next-item(unsafe-typecast)
contract ProcessDirectDeposit_DefaultUniswapV4AM_Fuzz_Test is DefaultUniswapV4AM_Fuzz_Test {
    /* ///////////////////////////////////////////////////////////////
                              SETUP
    /////////////////////////////////////////////////////////////// */

    function setUp() public override {
        DefaultUniswapV4AM_Fuzz_Test.setUp();

        token0 = new ERC20Mock("Token 0", "TOK0", 18);
        token1 = new ERC20Mock("Token 1", "TOK1", 18);
        (token0, token1) = address(token0) < address(token1) ? (token0, token1) : (token1, token0);
    }

    /*//////////////////////////////////////////////////////////////
                              TESTS
    //////////////////////////////////////////////////////////////*/
    function testFuzz_Revert_processDirectDeposit_NonRegistry(
        address creditor,
        address unprivilegedAddress,
        uint256 liquidity,
        int24 tickLower,
        int24 tickUpper,
        uint256 priceToken0,
        uint256 priceToken1
    ) public {
        (priceToken0, priceToken1) = givenValidPrices(priceToken0, priceToken1);
        vm.assume(unprivilegedAddress != address(v4HooksRegistry));

        // Given : Valid state
        (uint256 tokenId,,,) = givenValidPosition(liquidity, tickLower, tickUpper, priceToken0, priceToken1, 0);

        vm.startPrank(unprivilegedAddress);
        vm.expectRevert(AssetModule.OnlyRegistry.selector);
        uniswapV4AM.processDirectDeposit(creditor, address(positionManagerV4), tokenId, 1);
        vm.stopPrank();
    }

    function testFuzz_Revert_processDirectDeposit_ZeroLiquidity(
        address creditor,
        int24 tickLower,
        int24 tickUpper,
        uint96 tokenId
    ) public {
        // Given : Valid ticks
        (tickLower, tickUpper) = givenValidTicks(tickLower, tickUpper);

        // And : Position is set (with 0 liquidity)
        positionManagerV4.setPosition(users.owner, stablePoolKey, tickLower, tickUpper, tokenId);

        // When : Calling processDirectDeposit()
        // Then : It should revert
        vm.startPrank(address(v4HooksRegistry));
        vm.expectRevert(DefaultUniswapV4AM.ZeroLiquidity.selector);
        uniswapV4AM.processDirectDeposit(creditor, address(positionManagerV4), tokenId, 1);
        vm.stopPrank();
    }

    function testFuzz_Revert_processDirectDeposit_NonAllowedUnderlyingAsset(
        bool token0Allowed,
        uint96 tokenId,
        int24 tickLower,
        int24 tickUpper,
        uint128 liquidity
    ) public {
        // Given: A pool with one token that is not added to an asset module.
        addAssetToArcadia(token0Allowed ? address(token0) : address(token1), 1e18);
        stablePoolKey = initializePoolV4(address(token0), address(token1), 1 << 96, address(validHook), 500, 1);

        // And: A position with liquidity.
        setPositionWithHooks(address(validHook), tokenId, tickLower, tickUpper, liquidity);

        // When: The position is deposited.
        // Then: It reverts, there is no asset module for the token.
        vm.prank(address(v4HooksRegistry));
        vm.expectRevert(bytes(""));
        uniswapV4AM.processDirectDeposit(address(creditorUsd), address(positionManagerV4), tokenId, 1);
    }

    function testFuzz_Revert_processDirectDeposit_ExposureToken0ExceedingMax(
        uint128 liquidity,
        int24 tickLower,
        int24 tickUpper,
        uint256 priceToken0,
        uint256 priceToken1,
        uint112 initialExposure0,
        uint112 maxExposure0
    ) public {
        (priceToken0, priceToken1) = givenValidPrices(priceToken0, priceToken1);
        // Given : Valid state, with position fully in token0 (amount0 needed in this test case)
        (uint256 tokenId, uint256 amount0,,) =
            givenValidPosition(liquidity, tickLower, tickUpper, priceToken0, priceToken1, 2);

        // And : Condition on which the call should revert: exposure to token0 becomes bigger than maxExposure0.
        vm.assume(amount0 > 0);
        vm.assume(amount0 < type(uint112).max);
        initialExposure0 = uint112(bound(initialExposure0, 0, amount0 - 1));
        maxExposure0 = uint112(bound(maxExposure0, initialExposure0 + 1, initialExposure0 + amount0));

        // Add underlying tokens and its oracles to Arcadia.
        addAssetToArcadia(address(token0), int256(priceToken0), initialExposure0, maxExposure0);
        addAssetToArcadia(address(token1), int256(priceToken1));

        // When : Calling processDirectDeposit()
        // Then : It should revert
        vm.startPrank(address(v4HooksRegistry));
        vm.expectRevert(AssetModule.ExposureNotInLimits.selector);
        uniswapV4AM.processDirectDeposit(address(creditorUsd), address(positionManagerV4), tokenId, 1);
        vm.stopPrank();
    }

    function testFuzz_Revert_processDirectDeposit_ExposureToken1ExceedingMax(
        uint128 liquidity,
        int24 tickLower,
        int24 tickUpper,
        uint256 priceToken0,
        uint256 priceToken1,
        uint112 initialExposure1,
        uint112 maxExposure1
    ) public {
        (priceToken0, priceToken1) = givenValidPrices(priceToken0, priceToken1);
        // Given : Valid state, with position fully in token0 (amount0 needed in this test case)
        (uint256 tokenId,, uint256 amount1,) =
            givenValidPosition(liquidity, tickLower, tickUpper, priceToken0, priceToken1, 1);

        // Condition on which the call should revert: exposure to token1 becomes bigger than maxExposure1.
        vm.assume(amount1 > 0);
        vm.assume(amount1 < type(uint112).max);
        initialExposure1 = uint112(bound(initialExposure1, 0, amount1 - 1));
        maxExposure1 = uint112(bound(maxExposure1, initialExposure1 + 1, initialExposure1 + amount1));

        // Add underlying tokens and its oracles to Arcadia.
        addAssetToArcadia(address(token0), int256(priceToken0), 0, type(uint112).max);
        addAssetToArcadia(address(token1), int256(priceToken1), initialExposure1, maxExposure1);

        vm.startPrank(address(v4HooksRegistry));
        vm.expectRevert(AssetModule.ExposureNotInLimits.selector);
        uniswapV4AM.processDirectDeposit(address(creditorUsd), address(positionManagerV4), tokenId, 1);
        vm.stopPrank();
    }

    function testFuzz_Revert_processDirectDeposit_UsdExposureProtocolExceedsMax(
        uint128 liquidity,
        int24 tickLower,
        int24 tickUpper,
        uint112 maxUsdExposureProtocol,
        uint256 priceToken0,
        uint256 priceToken1,
        uint112 initialExposure0,
        uint112 initialExposure1,
        uint112 maxExposure0,
        uint112 maxExposure1
    ) public {
        (priceToken0, priceToken1) = givenValidPrices(priceToken0, priceToken1);
        // Given : Valid state
        (uint256 tokenId, uint256 amount0, uint256 amount1,) =
            givenValidPosition(liquidity, tickLower, tickUpper, priceToken0, priceToken1, 0);

        // Check that exposure to underlying tokens stays below maxExposures.
        (initialExposure0, maxExposure0) =
            givenValidExposures(amount0, initialExposure0, maxExposure0, priceToken0, type(uint112).max);
        (initialExposure1, maxExposure1) =
            givenValidExposures(amount1, initialExposure1, maxExposure1, priceToken1, type(uint112).max);

        // Add underlying tokens and its oracles to Arcadia.
        addAssetToArcadia(address(token0), int256(uint256(priceToken0)), initialExposure0, maxExposure0);
        addAssetToArcadia(address(token1), int256(uint256(priceToken1)), initialExposure1, maxExposure1);

        {
            // And: usd exposure to protocol below max usd exposure.
            (uint256 usdExposureProtocol,,) =
                uniswapV4AM.getValue(address(creditorUsd), address(positionManagerV4), tokenId, 1);
            maxUsdExposureProtocol = uint112(
                bound(
                    maxUsdExposureProtocol,
                    0,
                    usdExposureProtocol < type(uint112).max ? usdExposureProtocol : type(uint112).max
                )
            );
        }

        vm.prank(users.riskManager);
        v4HooksRegistry.setRiskParametersOfDerivedAM(
            address(creditorUsd), address(uniswapV4AM), maxUsdExposureProtocol, 100
        );

        vm.startPrank(address(v4HooksRegistry));
        vm.expectRevert(AssetModule.ExposureNotInLimits.selector);
        uniswapV4AM.processDirectDeposit(address(creditorUsd), address(positionManagerV4), tokenId, 1);
        vm.stopPrank();
    }

    function testFuzz_Success_processDirectDeposit_DepositAmountOne(
        uint128 liquidity,
        int24 tickLower,
        int24 tickUpper,
        uint112 maxUsdExposureProtocol,
        uint256 priceToken0,
        uint256 priceToken1,
        uint112 initialExposure0,
        uint112 initialExposure1,
        uint112 maxExposure0,
        uint112 maxExposure1
    ) public {
        (priceToken0, priceToken1) = givenValidPrices(priceToken0, priceToken1);
        // Given : Valid state
        (uint256 tokenId, uint256 amount0, uint256 amount1,) =
            givenValidPosition(liquidity, tickLower, tickUpper, priceToken0, priceToken1, 0);

        // And : Exposure to underlying tokens stays below maxExposures.
        (initialExposure0, maxExposure0) =
            givenValidExposures(amount0, initialExposure0, maxExposure0, priceToken0, type(uint256).max);
        (initialExposure1, maxExposure1) =
            givenValidExposures(amount1, initialExposure1, maxExposure1, priceToken1, type(uint256).max);

        // Add underlying tokens and its oracles to Arcadia.
        addAssetToArcadia(address(token0), int256(uint256(priceToken0)), initialExposure0, maxExposure0);
        addAssetToArcadia(address(token1), int256(uint256(priceToken1)), initialExposure1, maxExposure1);

        {
            // And: usd exposure to protocol below max usd exposure.
            (uint256 usdExposureProtocol,,) =
                uniswapV4AM.getValue(address(creditorUsd), address(positionManagerV4), tokenId, 1);
            vm.assume(usdExposureProtocol < type(uint112).max);
            maxUsdExposureProtocol = uint112(bound(maxUsdExposureProtocol, usdExposureProtocol + 1, type(uint112).max));
        }

        vm.prank(users.riskManager);
        v4HooksRegistry.setRiskParametersOfDerivedAM(
            address(creditorUsd), address(uniswapV4AM), maxUsdExposureProtocol, 100
        );

        {
            // When: processDirectDeposit is called with amount 1.
            vm.prank(address(v4HooksRegistry));
            uint256 recursiveCalls =
                uniswapV4AM.processDirectDeposit(address(creditorUsd), address(positionManagerV4), tokenId, 1);

            // Then: Correct variables are returned.
            assertEq(recursiveCalls, 3);
        }

        // And: Exposure of the asset is one.
        bytes32 assetKey = bytes32(abi.encodePacked(uint96(tokenId), address(positionManagerV4)));
        (uint256 lastExposureAsset,) = uniswapV4AM.getAssetExposureLast(address(creditorUsd), assetKey);
        assertEq(lastExposureAsset, 1);

        // And: Exposures to the underlying assets are updated.
        // Token0:
        bytes32 underlyingAssetKey = bytes32(abi.encodePacked(uint96(0), address(token0)));
        assertEq(uniswapV4AM.getExposureAssetToUnderlyingAssetsLast(address(creditorUsd), assetKey, 0), amount0);
        (uint128 exposure,,,) = erc20AM.riskParams(address(creditorUsd), underlyingAssetKey);
        assertEq(exposure, amount0 + initialExposure0);
        // Token1:
        underlyingAssetKey = bytes32(abi.encodePacked(uint96(0), address(token1)));
        assertEq(uniswapV4AM.getExposureAssetToUnderlyingAssetsLast(address(creditorUsd), assetKey, 1), amount1);
        (exposure,,,) = erc20AM.riskParams(address(creditorUsd), underlyingAssetKey);
        assertEq(exposure, amount1 + initialExposure1);
    }

    function testFuzz_Success_processDirectDeposit_DepositAmountZero_BeforeDeposit(
        uint128 liquidity,
        int24 tickLower,
        int24 tickUpper,
        uint112 maxUsdExposureProtocol,
        uint256 priceToken0,
        uint256 priceToken1,
        uint112 initialExposure0,
        uint112 initialExposure1,
        uint112 maxExposure0,
        uint112 maxExposure1
    ) public {
        (priceToken0, priceToken1) = givenValidPrices(priceToken0, priceToken1);
        // Given : Valid state
        (uint256 tokenId, uint256 amount0, uint256 amount1,) =
            givenValidPosition(liquidity, tickLower, tickUpper, priceToken0, priceToken1, 0);

        // Check that exposure to underlying tokens stays below maxExposures.
        (initialExposure0, maxExposure0) =
            givenValidExposures(amount0, initialExposure0, maxExposure0, priceToken0, type(uint256).max);
        (initialExposure1, maxExposure1) =
            givenValidExposures(amount1, initialExposure1, maxExposure1, priceToken1, type(uint256).max);

        // Add underlying tokens and its oracles to Arcadia.
        addAssetToArcadia(address(token0), int256(uint256(priceToken0)), initialExposure0, maxExposure0);
        addAssetToArcadia(address(token1), int256(uint256(priceToken1)), initialExposure1, maxExposure1);

        {
            // And: usd exposure to protocol below max usd exposure.
            (uint256 usdExposureProtocol,,) =
                uniswapV4AM.getValue(address(creditorUsd), address(positionManagerV4), tokenId, 1);
            vm.assume(usdExposureProtocol < type(uint112).max);
            maxUsdExposureProtocol = uint112(bound(maxUsdExposureProtocol, usdExposureProtocol + 1, type(uint112).max));
        }

        vm.prank(users.riskManager);
        v4HooksRegistry.setRiskParametersOfDerivedAM(
            address(creditorUsd), address(uniswapV4AM), maxUsdExposureProtocol, 100
        );

        {
            // When: processDirectDeposit is called with amount 0.
            vm.prank(address(v4HooksRegistry));
            uint256 recursiveCalls =
                uniswapV4AM.processDirectDeposit(address(creditorUsd), address(positionManagerV4), tokenId, 0);

            // Then: Correct variables are returned.
            assertEq(recursiveCalls, 3);
        }

        {
            // And: Exposure of the asset is one.
            bytes32 assetKey = bytes32(abi.encodePacked(uint96(tokenId), address(positionManagerV4)));
            (uint256 lastExposureAsset,) = uniswapV4AM.getAssetExposureLast(address(creditorUsd), assetKey);
            assertEq(lastExposureAsset, 0);

            // And: Exposures to the underlying assets are updated.
            // Token0:
            bytes32 underlyingAssetKey = bytes32(abi.encodePacked(uint96(0), address(token0)));
            assertEq(uniswapV4AM.getExposureAssetToUnderlyingAssetsLast(address(creditorUsd), assetKey, 0), 0);
            (uint128 exposure,,,) = erc20AM.riskParams(address(creditorUsd), underlyingAssetKey);
            assertEq(exposure, initialExposure0);
            // Token1:
            underlyingAssetKey = bytes32(abi.encodePacked(uint96(0), address(token1)));
            assertEq(uniswapV4AM.getExposureAssetToUnderlyingAssetsLast(address(creditorUsd), assetKey, 1), 0);
            (exposure,,,) = erc20AM.riskParams(address(creditorUsd), underlyingAssetKey);
            assertEq(exposure, initialExposure1);
        }
    }

    function testFuzz_Success_processDirectDeposit_DepositAmountZero_AfterDeposit(
        uint128 liquidity,
        int24 tickLower,
        int24 tickUpper,
        uint112 maxUsdExposureProtocol,
        uint256 priceToken0,
        uint256 priceToken1,
        uint112 initialExposure0,
        uint112 initialExposure1,
        uint112 maxExposure0,
        uint112 maxExposure1
    ) public {
        (priceToken0, priceToken1) = givenValidPrices(priceToken0, priceToken1);
        // Given : Valid state
        (uint256 tokenId, uint256 amount0, uint256 amount1,) =
            givenValidPosition(liquidity, tickLower, tickUpper, priceToken0, priceToken1, 0);

        // Check that exposure to underlying tokens stays below maxExposures.
        (initialExposure0, maxExposure0) =
            givenValidExposures(amount0, initialExposure0, maxExposure0, priceToken0, type(uint256).max);
        (initialExposure1, maxExposure1) =
            givenValidExposures(amount1, initialExposure1, maxExposure1, priceToken1, type(uint256).max);

        // Add underlying tokens and its oracles to Arcadia.
        addAssetToArcadia(address(token0), int256(uint256(priceToken0)), initialExposure0, maxExposure0);
        addAssetToArcadia(address(token1), int256(uint256(priceToken1)), initialExposure1, maxExposure1);

        {
            // And: usd exposure to protocol below max usd exposure.
            (uint256 usdExposureProtocol,,) =
                uniswapV4AM.getValue(address(creditorUsd), address(positionManagerV4), tokenId, 1);
            vm.assume(usdExposureProtocol < type(uint112).max);
            maxUsdExposureProtocol = uint112(bound(maxUsdExposureProtocol, usdExposureProtocol + 1, type(uint112).max));
        }

        vm.prank(users.riskManager);
        v4HooksRegistry.setRiskParametersOfDerivedAM(
            address(creditorUsd), address(uniswapV4AM), maxUsdExposureProtocol, 100
        );

        // Given: uniV4 position is deposited.
        vm.prank(address(v4HooksRegistry));
        uniswapV4AM.processDirectDeposit(address(creditorUsd), address(positionManagerV4), tokenId, 1);

        {
            // When: processDirectDeposit is called with amount 0.
            vm.prank(address(v4HooksRegistry));
            uniswapV4AM.processDirectDeposit(address(creditorUsd), address(positionManagerV4), tokenId, 0);

            // Then: Exposure of the asset is still one.
            bytes32 assetKey = bytes32(abi.encodePacked(uint96(tokenId), address(positionManagerV4)));
            (uint256 lastExposureAsset,) = uniswapV4AM.getAssetExposureLast(address(creditorUsd), assetKey);
            assertEq(lastExposureAsset, 1);

            // And: Exposures to the underlying assets are of the old liquidity.
            // Token0:
            bytes32 underlyingAssetKey = bytes32(abi.encodePacked(uint96(0), address(token0)));
            assertEq(uniswapV4AM.getExposureAssetToUnderlyingAssetsLast(address(creditorUsd), assetKey, 0), amount0);
            (uint128 exposure,,,) = erc20AM.riskParams(address(creditorUsd), underlyingAssetKey);
            assertEq(exposure, amount0 + initialExposure0);
            // Token1:
            underlyingAssetKey = bytes32(abi.encodePacked(uint96(0), address(token1)));
            assertEq(uniswapV4AM.getExposureAssetToUnderlyingAssetsLast(address(creditorUsd), assetKey, 1), amount1);
            (exposure,,,) = erc20AM.riskParams(address(creditorUsd), underlyingAssetKey);
            assertEq(exposure, amount1 + initialExposure1);
        }
    }

    function testFuzz_Success_processDirectDeposit_NativeToken(
        uint128 liquidity,
        int24 tickLower,
        int24 tickUpper,
        uint112 maxUsdExposureProtocol,
        uint256 priceToken0,
        uint256 priceToken1,
        uint112 initialExposure0,
        uint112 initialExposure1,
        uint112 maxExposure0,
        uint112 maxExposure1
    ) public {
        (priceToken0, priceToken1) = givenValidPrices(priceToken0, priceToken1);
        // Given : Token0 is a native token.
        token0 = ERC20Mock(address(0));

        // And : Valid state
        (uint256 tokenId, uint256 amount0, uint256 amount1,) =
            givenValidPosition(liquidity, tickLower, tickUpper, priceToken0, priceToken1, 0);

        // And : Exposure to underlying tokens stays below maxExposures.
        (initialExposure0, maxExposure0) =
            givenValidExposures(amount0, initialExposure0, maxExposure0, priceToken0, type(uint256).max);
        (initialExposure1, maxExposure1) =
            givenValidExposures(amount1, initialExposure1, maxExposure1, priceToken1, type(uint256).max);

        // Add underlying tokens and its oracles to Arcadia.
        addNativeTokenToArcadia(address(token0), int256(uint256(priceToken0)), initialExposure0, maxExposure0);
        addAssetToArcadia(address(token1), int256(uint256(priceToken1)), initialExposure1, maxExposure1);

        {
            // And: usd exposure to protocol below max usd exposure.
            (uint256 usdExposureProtocol,,) =
                uniswapV4AM.getValue(address(creditorUsd), address(positionManagerV4), tokenId, 1);
            vm.assume(usdExposureProtocol < type(uint112).max);
            maxUsdExposureProtocol = uint112(bound(maxUsdExposureProtocol, usdExposureProtocol + 1, type(uint112).max));
        }

        vm.prank(users.riskManager);
        v4HooksRegistry.setRiskParametersOfDerivedAM(
            address(creditorUsd), address(uniswapV4AM), maxUsdExposureProtocol, 100
        );

        {
            // When: processDirectDeposit is called with amount 1.
            vm.prank(address(v4HooksRegistry));
            uint256 recursiveCalls =
                uniswapV4AM.processDirectDeposit(address(creditorUsd), address(positionManagerV4), tokenId, 1);

            // Then: Correct variables are returned.
            assertEq(recursiveCalls, 3);
        }

        // And: Exposure of the asset is one.
        bytes32 assetKey = bytes32(abi.encodePacked(uint96(tokenId), address(positionManagerV4)));
        (uint256 lastExposureAsset,) = uniswapV4AM.getAssetExposureLast(address(creditorUsd), assetKey);
        assertEq(lastExposureAsset, 1);

        // And: Exposures to the underlying assets are updated.
        // Token0:
        bytes32 underlyingAssetKey = bytes32(abi.encodePacked(uint96(0), address(token0)));
        assertEq(uniswapV4AM.getExposureAssetToUnderlyingAssetsLast(address(creditorUsd), assetKey, 0), amount0);
        (uint128 exposure,,,) = nativeTokenAM.riskParams(address(creditorUsd), underlyingAssetKey);
        assertEq(exposure, amount0 + initialExposure0);
        // Token1:
        underlyingAssetKey = bytes32(abi.encodePacked(uint96(0), address(token1)));
        assertEq(uniswapV4AM.getExposureAssetToUnderlyingAssetsLast(address(creditorUsd), assetKey, 1), amount1);
        (exposure,,,) = erc20AM.riskParams(address(creditorUsd), underlyingAssetKey);
        assertEq(exposure, amount1 + initialExposure1);
    }
}
