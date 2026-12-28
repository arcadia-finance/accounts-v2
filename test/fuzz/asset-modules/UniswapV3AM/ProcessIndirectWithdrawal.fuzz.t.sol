/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { AssetModule } from "../../../../src/asset-modules/abstracts/AbstractAM.sol";
import { ERC20 } from "../../../../lib/solmate/src/tokens/ERC20.sol";
import { ERC20Mock } from "../../../utils/mocks/tokens/ERC20Mock.sol";
import {
    IUniswapV3PoolExtension
} from "../../../utils/fixtures/uniswap-v3/extensions/interfaces/IUniswapV3PoolExtension.sol";
import { LiquidityAmounts } from "../../../../src/asset-modules/UniswapV3/libraries/LiquidityAmounts.sol";
import { TickMath } from "../../../../src/asset-modules/UniswapV3/libraries/TickMath.sol";
import { UniswapV3AM_Fuzz_Test } from "./_UniswapV3AM.fuzz.t.sol";

/**
 * @notice Fuzz tests for the function "ProcessIndirectWithdrawal" of contract "UniswapV3AM".
 */
// forge-lint: disable-next-item(unsafe-typecast)
contract ProcessIndirectWithdrawal_UniswapV3AM_Fuzz_Test is UniswapV3AM_Fuzz_Test {
    /* ///////////////////////////////////////////////////////////////
                            VARIABLES
    /////////////////////////////////////////////////////////////// */

    ERC20 token0;
    ERC20 token1;
    IUniswapV3PoolExtension pool;

    /* ///////////////////////////////////////////////////////////////
                              SETUP
    /////////////////////////////////////////////////////////////// */

    function setUp() public override {
        UniswapV3AM_Fuzz_Test.setUp();

        deployUniswapV3AM(address(nonfungiblePositionManager));

        token0 = new ERC20Mock("Token 0", "TOK0", 18);
        token1 = new ERC20Mock("Token 1", "TOK1", 18);
        (token0, token1) = address(token0) < address(token1) ? (token0, token1) : (token1, token0);
    }

    /*//////////////////////////////////////////////////////////////
                              TESTS
    //////////////////////////////////////////////////////////////*/
    function testFuzz_Revert_processIndirectWithdrawal_NonRegistry(
        address unprivilegedAddress,
        address creditor,
        address asset,
        uint96 assetId,
        uint256 exposureUpperAssetToAsset,
        int256 deltaExposureUpperAssetToAsset
    ) public {
        // Given: The caller is not the Registry.
        vm.assume(unprivilegedAddress != address(registry));

        // When: An indirect withdrawal is processed.
        // Then: It reverts.
        vm.prank(unprivilegedAddress);
        vm.expectRevert(AssetModule.OnlyRegistry.selector);
        uniV3AM.processIndirectWithdrawal(
            creditor, asset, assetId, exposureUpperAssetToAsset, deltaExposureUpperAssetToAsset
        );
    }

    function testFuzz_Success_processIndirectWithdrawal_WithdrawAmountOne(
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
        (tickLower, tickUpper) = givenValidTicks(tickLower, tickUpper);

        // Calculate and check that tick current is within allowed ranges.
        (priceToken0, priceToken1) = givenValidPrices(priceToken0, priceToken1);
        uint160 sqrtPriceX96 = uint160(calculateAndValidateRangeTickCurrent(priceToken0, priceToken1));

        // Create Uniswap V3 pool initiated at tickCurrent with cardinality 300.
        pool = createPoolUniV3(address(token0), address(token1), 100, sqrtPriceX96, 300);

        // Check that Liquidity is within allowed ranges.
        liquidity = uint128(bound(liquidity, 1, pool.maxLiquidityPerTick()));

        // Mint liquidity position.
        (uint256 tokenId,,) = addLiquidityUniV3(pool, liquidity, users.liquidityProvider, tickLower, tickUpper, false);

        // Hacky way to avoid stack to deep.
        int24[] memory ticks = new int24[](3);
        ticks[0] = TickMath.getTickAtSqrtRatio(sqrtPriceX96);
        ticks[1] = tickLower;
        ticks[2] = tickUpper;

        uint128 liquidity_;
        {
            // Calculate amounts of underlying tokens.
            // We do not use the fuzzed liquidity, but fetch liquidity from the contract.
            // This is because there might be some small differences due to rounding errors.
            (,,,,,,, liquidity_,,,,) = nonfungiblePositionManager.positions(tokenId);
            (uint256 amount0, uint256 amount1) = LiquidityAmounts.getAmountsForLiquidity(
                sqrtPriceX96, TickMath.getSqrtRatioAtTick(ticks[1]), TickMath.getSqrtRatioAtTick(ticks[2]), liquidity_
            );

            // Check that exposure to underlying tokens stays below maxExposures.
            (initialExposure0, maxExposure0) =
                givenValidExposures(amount0, initialExposure0, maxExposure0, priceToken0, type(uint256).max);
            (initialExposure1, maxExposure1) =
                givenValidExposures(amount1, initialExposure1, maxExposure1, priceToken1, type(uint256).max);
        }

        // Add underlying tokens and its oracles to Arcadia.
        addAssetToArcadia(address(token0), int256(uint256(priceToken0)), initialExposure0, maxExposure0);
        addAssetToArcadia(address(token1), int256(uint256(priceToken1)), initialExposure1, maxExposure1);

        {
            // And: usd exposure to protocol below max usd exposure.
            (uint256 usdExposureProtocol,,) =
                uniV3AM.getValue(address(creditorUsd), address(nonfungiblePositionManager), tokenId, 1);
            vm.assume(usdExposureProtocol < type(uint112).max);
            maxUsdExposureProtocol = uint112(bound(maxUsdExposureProtocol, usdExposureProtocol + 1, type(uint112).max));
        }

        vm.prank(users.riskManager);
        registry.setRiskParametersOfDerivedAM(address(creditorUsd), address(uniV3AM), maxUsdExposureProtocol, 100);

        vm.prank(address(registry));
        uniV3AM.processIndirectDeposit(address(creditorUsd), address(nonfungiblePositionManager), tokenId, 0, 1);

        vm.prank(address(registry));
        uniV3AM.processIndirectWithdrawal(address(creditorUsd), address(nonfungiblePositionManager), tokenId, 0, -1);
        assertEq(uniV3AM.getAssetToLiquidity(tokenId), 0);

        {
            // And: Exposure of the asset is zero.
            bytes32 assetKey = bytes32(abi.encodePacked(uint96(tokenId), address(nonfungiblePositionManager)));
            (uint256 lastExposureAsset,) = uniV3AM.getAssetExposureLast(address(creditorUsd), assetKey);
            assertEq(lastExposureAsset, 0);

            // And: Exposures to the underlying assets are updated.
            // Token0:
            bytes32 underlyingAssetKey = bytes32(abi.encodePacked(uint96(0), address(token0)));
            assertEq(uniV3AM.getExposureAssetToUnderlyingAssetsLast(address(creditorUsd), assetKey, 0), 0);
            (uint128 exposure,,,) = erc20AM.riskParams(address(creditorUsd), underlyingAssetKey);
            assertEq(exposure, initialExposure0);
            // Token1:
            underlyingAssetKey = bytes32(abi.encodePacked(uint96(0), address(token1)));
            assertEq(uniV3AM.getExposureAssetToUnderlyingAssetsLast(address(creditorUsd), assetKey, 1), 0);
            (exposure,,,) = erc20AM.riskParams(address(creditorUsd), underlyingAssetKey);
            assertEq(exposure, initialExposure1);
        }
    }

    function testFuzz_Success_processIndirectWithdrawal_WithdrawAmountZero_BeforeDeposit(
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
        (tickLower, tickUpper) = givenValidTicks(tickLower, tickUpper);

        // Calculate and check that tick current is within allowed ranges.
        (priceToken0, priceToken1) = givenValidPrices(priceToken0, priceToken1);
        uint160 sqrtPriceX96 = uint160(calculateAndValidateRangeTickCurrent(priceToken0, priceToken1));

        // Create Uniswap V3 pool initiated at tickCurrent with cardinality 300.
        pool = createPoolUniV3(address(token0), address(token1), 100, sqrtPriceX96, 300);

        // Check that Liquidity is within allowed ranges.
        liquidity = uint128(bound(liquidity, 1, pool.maxLiquidityPerTick()));

        // Mint liquidity position.
        (uint256 tokenId,,) = addLiquidityUniV3(pool, liquidity, users.liquidityProvider, tickLower, tickUpper, false);

        // Hacky way to avoid stack to deep.
        int24[] memory ticks = new int24[](3);
        ticks[0] = TickMath.getTickAtSqrtRatio(sqrtPriceX96);
        ticks[1] = tickLower;
        ticks[2] = tickUpper;

        {
            // Calculate amounts of underlying tokens.
            // We do not use the fuzzed liquidity, but fetch liquidity from the contract.
            // This is because there might be some small differences due to rounding errors.
            (,,,,,,, uint128 liquidity_,,,,) = nonfungiblePositionManager.positions(tokenId);
            (uint256 amount0, uint256 amount1) = LiquidityAmounts.getAmountsForLiquidity(
                sqrtPriceX96, TickMath.getSqrtRatioAtTick(ticks[1]), TickMath.getSqrtRatioAtTick(ticks[2]), liquidity_
            );

            // Check that exposure to underlying tokens stays below maxExposures.
            (initialExposure0, maxExposure0) =
                givenValidExposures(amount0, initialExposure0, maxExposure0, priceToken0, type(uint256).max);
            (initialExposure1, maxExposure1) =
                givenValidExposures(amount1, initialExposure1, maxExposure1, priceToken1, type(uint256).max);
        }

        // Add underlying tokens and its oracles to Arcadia.
        addAssetToArcadia(address(token0), int256(uint256(priceToken0)), initialExposure0, maxExposure0);
        addAssetToArcadia(address(token1), int256(uint256(priceToken1)), initialExposure1, maxExposure1);

        {
            // And: usd exposure to protocol below max usd exposure.
            (uint256 usdExposureProtocol,,) =
                uniV3AM.getValue(address(creditorUsd), address(nonfungiblePositionManager), tokenId, 1);
            vm.assume(usdExposureProtocol < type(uint112).max);
            maxUsdExposureProtocol = uint112(bound(maxUsdExposureProtocol, usdExposureProtocol + 1, type(uint112).max));
        }

        vm.prank(users.riskManager);
        registry.setRiskParametersOfDerivedAM(address(creditorUsd), address(uniV3AM), maxUsdExposureProtocol, 100);

        vm.prank(address(registry));
        uniV3AM.processIndirectWithdrawal(address(creditorUsd), address(nonfungiblePositionManager), tokenId, 0, 0);

        assertEq(uniV3AM.getAssetToLiquidity(tokenId), 0);

        {
            // And: Exposure of the asset is zero.
            bytes32 assetKey = bytes32(abi.encodePacked(uint96(tokenId), address(nonfungiblePositionManager)));
            (uint256 lastExposureAsset,) = uniV3AM.getAssetExposureLast(address(creditorUsd), assetKey);
            assertEq(lastExposureAsset, 0);

            // And: Exposures to the underlying assets are updated.
            // Token0:
            bytes32 underlyingAssetKey = bytes32(abi.encodePacked(uint96(0), address(token0)));
            assertEq(uniV3AM.getExposureAssetToUnderlyingAssetsLast(address(creditorUsd), assetKey, 0), 0);
            (uint128 exposure,,,) = erc20AM.riskParams(address(creditorUsd), underlyingAssetKey);
            assertEq(exposure, initialExposure0);
            // Token1:
            underlyingAssetKey = bytes32(abi.encodePacked(uint96(0), address(token1)));
            assertEq(uniV3AM.getExposureAssetToUnderlyingAssetsLast(address(creditorUsd), assetKey, 1), 0);
            (exposure,,,) = erc20AM.riskParams(address(creditorUsd), underlyingAssetKey);
            assertEq(exposure, initialExposure1);
        }
    }

    function testFuzz_Success_processIndirectWithdrawal_WithdrawAmountZero_AfterDeposit(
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
        (tickLower, tickUpper) = givenValidTicks(tickLower, tickUpper);

        // Calculate and check that tick current is within allowed ranges.
        (priceToken0, priceToken1) = givenValidPrices(priceToken0, priceToken1);
        uint160 sqrtPriceX96 = uint160(calculateAndValidateRangeTickCurrent(priceToken0, priceToken1));

        // Create Uniswap V3 pool initiated at tickCurrent with cardinality 300.
        pool = createPoolUniV3(address(token0), address(token1), 100, sqrtPriceX96, 300);

        // Check that Liquidity is within allowed ranges.
        liquidity = uint128(bound(liquidity, 1, pool.maxLiquidityPerTick()));

        // Mint liquidity position.
        (uint256 tokenId,,) = addLiquidityUniV3(pool, liquidity, users.liquidityProvider, tickLower, tickUpper, false);

        // Hacky way to avoid stack to deep.
        int24[] memory ticks = new int24[](3);
        ticks[0] = TickMath.getTickAtSqrtRatio(sqrtPriceX96);
        ticks[1] = tickLower;
        ticks[2] = tickUpper;

        {
            // Calculate amounts of underlying tokens.
            // We do not use the fuzzed liquidity, but fetch liquidity from the contract.
            // This is because there might be some small differences due to rounding errors.
            (,,,,,,, uint128 liquidity_,,,,) = nonfungiblePositionManager.positions(tokenId);
            (uint256 amount0, uint256 amount1) = LiquidityAmounts.getAmountsForLiquidity(
                sqrtPriceX96, TickMath.getSqrtRatioAtTick(ticks[1]), TickMath.getSqrtRatioAtTick(ticks[2]), liquidity_
            );

            // Check that exposure to underlying tokens stays below maxExposures.
            (initialExposure0, maxExposure0) =
                givenValidExposures(amount0, initialExposure0, maxExposure0, priceToken0, type(uint256).max);
            (initialExposure1, maxExposure1) =
                givenValidExposures(amount1, initialExposure1, maxExposure1, priceToken1, type(uint256).max);
        }

        // Add underlying tokens and its oracles to Arcadia.
        addAssetToArcadia(address(token0), int256(uint256(priceToken0)), initialExposure0, maxExposure0);
        addAssetToArcadia(address(token1), int256(uint256(priceToken1)), initialExposure1, maxExposure1);

        {
            // And: usd exposure to protocol below max usd exposure.
            (uint256 usdExposureProtocol,,) =
                uniV3AM.getValue(address(creditorUsd), address(nonfungiblePositionManager), tokenId, 1);
            vm.assume(usdExposureProtocol < type(uint112).max);
            maxUsdExposureProtocol = uint112(bound(maxUsdExposureProtocol, usdExposureProtocol + 1, type(uint112).max));
        }

        vm.prank(users.riskManager);
        registry.setRiskParametersOfDerivedAM(address(creditorUsd), address(uniV3AM), maxUsdExposureProtocol, 100);

        vm.prank(address(registry));
        uniV3AM.processDirectDeposit(address(creditorUsd), address(nonfungiblePositionManager), tokenId, 1);

        vm.prank(address(registry));
        uniV3AM.processIndirectWithdrawal(address(creditorUsd), address(nonfungiblePositionManager), tokenId, 0, 0);

        {
            // And: Exposure of the asset is one.
            bytes32 assetKey = bytes32(abi.encodePacked(uint96(tokenId), address(nonfungiblePositionManager)));
            (uint256 lastExposureAsset,) = uniV3AM.getAssetExposureLast(address(creditorUsd), assetKey);
            assertEq(lastExposureAsset, 1);

            // And: Exposures to the underlying assets are updated.
            (,,,,,,, uint128 liquidity_,,,,) = nonfungiblePositionManager.positions(tokenId);
            (uint256 amount0, uint256 amount1) = LiquidityAmounts.getAmountsForLiquidity(
                sqrtPriceX96, TickMath.getSqrtRatioAtTick(ticks[1]), TickMath.getSqrtRatioAtTick(ticks[2]), liquidity_
            );
            // Token0:
            bytes32 underlyingAssetKey = bytes32(abi.encodePacked(uint96(0), address(token0)));
            assertEq(uniV3AM.getExposureAssetToUnderlyingAssetsLast(address(creditorUsd), assetKey, 0), amount0);
            (uint128 exposure,,,) = erc20AM.riskParams(address(creditorUsd), underlyingAssetKey);
            assertEq(exposure, amount0 + initialExposure0);
            // Token1:
            underlyingAssetKey = bytes32(abi.encodePacked(uint96(0), address(token1)));
            assertEq(uniV3AM.getExposureAssetToUnderlyingAssetsLast(address(creditorUsd), assetKey, 1), amount1);
            (exposure,,,) = erc20AM.riskParams(address(creditorUsd), underlyingAssetKey);
            assertEq(exposure, amount1 + initialExposure1);

            assertEq(uniV3AM.getAssetToLiquidity(tokenId), liquidity_);
        }
    }

    function testFuzz_Success_processIndirectWithdrawal_DeltaBelowMinusOne(
        uint128 liquidity,
        int24 tickCurrent,
        int24 tickLower,
        int24 tickUpper,
        uint112 exposureUpperAssetToAsset,
        int256 deltaExposureUpperAssetToAsset
    ) public {
        // Given: A deposited position in a pool of two tokens with the same usd price.
        pool = deployPoolAtPrices(tickCurrent, 1e18, 1e18);
        (tickLower, tickUpper) = givenValidTicks(tickLower, tickUpper);
        liquidity = uint128(bound(liquidity, 1, pool.maxLiquidityPerTick()));
        (uint256 tokenId,,) = addLiquidityUniV3(pool, liquidity, users.liquidityProvider, tickLower, tickUpper, false);
        (,,,,,,, liquidity,,,,) = nonfungiblePositionManager.positions(tokenId);
        vm.prank(users.riskManager);
        registry.setRiskParametersOfDerivedAM(address(creditorUsd), address(uniV3AM), type(uint112).max, 100);
        vm.prank(address(registry));
        uniV3AM.processIndirectDeposit(
            address(creditorUsd), address(nonfungiblePositionManager), tokenId, exposureUpperAssetToAsset, 1
        );

        // And: The exposure of the upper asset decreases by more than one position.
        deltaExposureUpperAssetToAsset = bound(deltaExposureUpperAssetToAsset, type(int256).min + 1, -2);

        // When: The indirect withdrawal is processed.
        vm.prank(address(registry));
        uniV3AM.processIndirectWithdrawal(
            address(creditorUsd),
            address(nonfungiblePositionManager),
            tokenId,
            exposureUpperAssetToAsset,
            deltaExposureUpperAssetToAsset
        );

        // Then: The liquidity stored at the time of the deposit is kept.
        assertEq(uniV3AM.getAssetToLiquidity(tokenId), liquidity);

        // And: The exposure to the position and to both tokens is zero.
        {
            bytes32 assetKey = bytes32(abi.encodePacked(uint96(tokenId), address(nonfungiblePositionManager)));
            (uint256 lastExposureAsset,) = uniV3AM.getAssetExposureLast(address(creditorUsd), assetKey);
            assertEq(lastExposureAsset, 0);
            (uint128 exposure,,,) =
                erc20AM.riskParams(address(creditorUsd), bytes32(abi.encodePacked(uint96(0), pool.token0())));
            assertEq(exposure, 0);
            (exposure,,,) =
                erc20AM.riskParams(address(creditorUsd), bytes32(abi.encodePacked(uint96(0), pool.token1())));
            assertEq(exposure, 0);
        }
    }

    function testFuzz_Success_processIndirectWithdrawal_DeltaAboveZero(
        uint128 liquidity,
        int24 tickCurrent,
        int24 tickLower,
        int24 tickUpper,
        uint112 exposureUpperAssetToAsset,
        int256 deltaExposureUpperAssetToAsset
    ) public {
        // Given: A deposited position in a pool of two tokens with the same usd price.
        pool = deployPoolAtPrices(tickCurrent, 1e18, 1e18);
        (tickLower, tickUpper) = givenValidTicks(tickLower, tickUpper);
        liquidity = uint128(bound(liquidity, 1, pool.maxLiquidityPerTick()));
        (uint256 tokenId,,) = addLiquidityUniV3(pool, liquidity, users.liquidityProvider, tickLower, tickUpper, false);
        (,,,,,,, liquidity,,,,) = nonfungiblePositionManager.positions(tokenId);
        vm.prank(users.riskManager);
        registry.setRiskParametersOfDerivedAM(address(creditorUsd), address(uniV3AM), type(uint112).max, 100);
        vm.prank(address(registry));
        uniV3AM.processIndirectDeposit(
            address(creditorUsd), address(nonfungiblePositionManager), tokenId, exposureUpperAssetToAsset, 1
        );

        // And: The exposure of the upper asset increases.
        deltaExposureUpperAssetToAsset =
            bound(deltaExposureUpperAssetToAsset, 1, int256(uint256(type(uint112).max)) - 1);

        // When: The indirect withdrawal is processed.
        vm.prank(address(registry));
        uint256 usdExposureUpperAssetToAsset = uniV3AM.processIndirectWithdrawal(
            address(creditorUsd),
            address(nonfungiblePositionManager),
            tokenId,
            exposureUpperAssetToAsset,
            deltaExposureUpperAssetToAsset
        );

        // Then: The liquidity stored at the time of the deposit is kept.
        assertEq(uniV3AM.getAssetToLiquidity(tokenId), liquidity);

        // And: The position exposure increases, both tokens keep the exposure of one position.
        (uint256 principal0, uint256 principal1) = LiquidityAmounts.getAmountsForLiquidity(
            uint160(calculateAndValidateRangeTickCurrent(1e18, 1e18)),
            TickMath.getSqrtRatioAtTick(tickLower),
            TickMath.getSqrtRatioAtTick(tickUpper),
            liquidity
        );
        {
            bytes32 assetKey = bytes32(abi.encodePacked(uint96(tokenId), address(nonfungiblePositionManager)));
            (uint256 lastExposureAsset,) = uniV3AM.getAssetExposureLast(address(creditorUsd), assetKey);
            assertEq(lastExposureAsset, uint256(deltaExposureUpperAssetToAsset) + 1);
            (uint128 exposure,,,) =
                erc20AM.riskParams(address(creditorUsd), bytes32(abi.encodePacked(uint96(0), pool.token0())));
            assertEq(exposure, principal0);
            (exposure,,,) =
                erc20AM.riskParams(address(creditorUsd), bytes32(abi.encodePacked(uint96(0), pool.token1())));
            assertEq(exposure, principal1);
        }

        // And: The usd exposure of the upper asset is its share in the usd value of the position.
        assertEq(
            usdExposureUpperAssetToAsset,
            (principal0 + principal1) * exposureUpperAssetToAsset / (uint256(deltaExposureUpperAssetToAsset) + 1)
        );
    }
}
