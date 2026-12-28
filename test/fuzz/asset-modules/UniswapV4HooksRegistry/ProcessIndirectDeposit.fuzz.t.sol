/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { AssetModule } from "../../../../src/asset-modules/abstracts/AbstractAM.sol";
import { DefaultUniswapV4AM } from "../../../../src/asset-modules/UniswapV4/DefaultUniswapV4AM.sol";
import { ERC20Mock } from "../../../utils/mocks/tokens/ERC20Mock.sol";
import { IAssetModule } from "../../../../src/interfaces/IAssetModule.sol";
import { UniswapV4HooksRegistry_Fuzz_Test } from "./_UniswapV4HooksRegistry.fuzz.t.sol";

/**
 * @notice Fuzz tests for the function "processIndirectDeposit" of contract "UniswapV4HooksRegistry".
 */
// forge-lint: disable-next-item(unsafe-typecast)
contract ProcessIndirectDeposit_UniswapV4HooksRegistry_Fuzz_Test is UniswapV4HooksRegistry_Fuzz_Test {
    /* ///////////////////////////////////////////////////////////////
                              SETUP
    /////////////////////////////////////////////////////////////// */

    function setUp() public override {
        UniswapV4HooksRegistry_Fuzz_Test.setUp();

        token0 = new ERC20Mock("Token 0", "TOK0", 18);
        token1 = new ERC20Mock("Token 1", "TOK1", 18);
        (token0, token1) = address(token0) < address(token1) ? (token0, token1) : (token1, token0);
    }

    /*//////////////////////////////////////////////////////////////
                              TESTS
    //////////////////////////////////////////////////////////////*/
    function testFuzz_Revert_processIndirectDeposit_NonRegistry(
        address unprivilegedAddress,
        uint128 liquidity,
        int24 tickLower,
        int24 tickUpper,
        uint256 priceToken0,
        uint256 priceToken1,
        uint256 exposureUpperAssetToAsset
    ) public {
        (priceToken0, priceToken1) = givenValidPrices(priceToken0, priceToken1);
        vm.assume(unprivilegedAddress != address(registry));

        // Given : Valid state
        (uint256 tokenId,,,) = givenValidPosition(liquidity, tickLower, tickUpper, priceToken0, priceToken1, 0);

        vm.startPrank(unprivilegedAddress);
        vm.expectRevert(AssetModule.OnlyRegistry.selector);
        v4HooksRegistry.processIndirectDeposit(
            address(creditorUsd), address(positionManagerV4), tokenId, exposureUpperAssetToAsset, 1
        );
        vm.stopPrank();
    }

    function testFuzz_Revert_processIndirectDeposit_NoAssetModule(
        uint96 tokenId,
        int24 tickLower,
        int24 tickUpper,
        uint128 liquidity,
        address hooks,
        uint8 flags,
        address creditor,
        uint256 exposureUpperAssetToAsset,
        int256 deltaExposureUpperAssetToAsset
    ) public {
        // Given: A position in a pool whose hooks have a remove flag and no asset module.
        setPositionWithoutAssetModule(tokenId, tickLower, tickUpper, liquidity, hooks, flags);

        // When: The call is forwarded to the asset module of the position.
        // Then: It reverts, there is no asset module to forward to.
        vm.prank(address(registry));
        vm.expectRevert(bytes(""));
        v4HooksRegistry.processIndirectDeposit(
            creditor, address(positionManagerV4), tokenId, exposureUpperAssetToAsset, deltaExposureUpperAssetToAsset
        );
    }

    function testFuzz_Revert_processIndirectDeposit_BadDepositAmount(
        uint128 liquidity,
        int24 tickLower,
        int24 tickUpper,
        uint256 priceToken0,
        uint256 priceToken1,
        uint256 exposureUpperAssetToAsset,
        int256 amount
    ) public {
        (priceToken0, priceToken1) = givenValidPrices(priceToken0, priceToken1);
        // Given : Amount not equal to 0 or 1
        vm.assume(amount != 0 && amount != 1);

        // And : Valid state
        (uint256 tokenId,,,) = givenValidPosition(liquidity, tickLower, tickUpper, priceToken0, priceToken1, 0);

        // When : Calling processIndirectDeposit()
        // Then : It should revert
        vm.prank(address(registry));
        vm.expectRevert(DefaultUniswapV4AM.InvalidAmount.selector);
        v4HooksRegistry.processIndirectDeposit(
            address(creditorUsd), address(positionManagerV4), tokenId, exposureUpperAssetToAsset, amount
        );
    }

    function testFuzz_Success_processIndirectDeposit_SpecificV4AM(
        int24 tickLower,
        int24 tickUpper,
        uint128 liquidity,
        address hooks,
        uint8 flags,
        address creditor,
        uint96 tokenId,
        uint256 exposure,
        int256 deltaExposure,
        uint256[2] memory expected
    ) public {
        // Given: A position in a pool whose hooks have a remove flag and their own asset module.
        hooks = setPositionWithoutAssetModule(tokenId, tickLower, tickUpper, liquidity, hooks, flags);
        address assetModule = makeAddr("assetModule");
        v4HooksRegistry.setHooksToAssetModule(hooks, assetModule);

        // And: The asset module processes the deposit.
        bytes memory data = abi.encodeCall(
            IAssetModule.processIndirectDeposit,
            (creditor, address(positionManagerV4), tokenId, exposure, deltaExposure)
        );
        vm.mockCall(assetModule, data, abi.encode(expected));

        // When: The position is deposited as underlying asset.
        vm.expectCall(assetModule, data);
        vm.prank(address(registry));
        (uint256 recursiveCalls, uint256 usdExposure) = v4HooksRegistry.processIndirectDeposit(
            creditor, address(positionManagerV4), tokenId, exposure, deltaExposure
        );

        // Then: The results of the asset module of the hooks are returned.
        assertEq(recursiveCalls, expected[0]);
        assertEq(usdExposure, expected[1]);
    }

    function testFuzz_Success_processIndirectDeposit_DepositAmountOne(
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
        // Given: Valid state
        (uint256 tokenId, uint256 amount0, uint256 amount1,) =
            givenValidPosition(liquidity, tickLower, tickUpper, priceToken0, priceToken1, 0);

        // And:  exposure to underlying tokens stays below maxExposures.
        (initialExposure0, maxExposure0) =
            givenValidExposures(amount0, initialExposure0, maxExposure0, priceToken0, type(uint256).max);
        (initialExposure1, maxExposure1) =
            givenValidExposures(amount1, initialExposure1, maxExposure1, priceToken1, type(uint256).max);

        // And: Add underlying tokens and its oracles to Arcadia.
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
            // When: Calling processIndirectDeposit()
            vm.prank(address(registry));
            (uint256 recursiveCalls,) =
                v4HooksRegistry.processIndirectDeposit(address(creditorUsd), address(positionManagerV4), tokenId, 0, 1);
            assertEq(recursiveCalls, 3);
        }

        {
            // Then: Exposure of the asset is one.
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
    }

    function testFuzz_Success_processIndirectDeposit_DepositAmountZero_BeforeDeposit(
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
            vm.prank(address(registry));
            (uint256 recursiveCalls,) =
                v4HooksRegistry.processIndirectDeposit(address(creditorUsd), address(positionManagerV4), tokenId, 0, 0);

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

    function testFuzz_Success_processIndirectDeposit_DepositAmountZero_AfterDeposit(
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

        // And: usd exposure to protocol below max usd exposure.
        (uint256 usdExposureProtocol,,) =
            uniswapV4AM.getValue(address(creditorUsd), address(positionManagerV4), tokenId, 1);
        vm.assume(usdExposureProtocol < type(uint112).max);
        maxUsdExposureProtocol = uint112(bound(maxUsdExposureProtocol, usdExposureProtocol + 1, type(uint112).max));

        vm.prank(users.riskManager);
        v4HooksRegistry.setRiskParametersOfDerivedAM(
            address(creditorUsd), address(uniswapV4AM), maxUsdExposureProtocol, 100
        );

        // Given: uniV4 position is deposited.
        vm.prank(address(v4HooksRegistry));
        uniswapV4AM.processDirectDeposit(address(creditorUsd), address(positionManagerV4), tokenId, 1);

        {
            // When: processDirectDeposit is called with amount 0.
            vm.prank(address(registry));
            v4HooksRegistry.processIndirectDeposit(address(creditorUsd), address(positionManagerV4), tokenId, 0, 0);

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
}
