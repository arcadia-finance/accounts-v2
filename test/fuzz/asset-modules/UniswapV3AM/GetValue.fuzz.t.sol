/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { AssetValuationLib } from "../../../../src/libraries/AssetValuationLib.sol";
import { ERC20 } from "../../../../lib/solmate/src/tokens/ERC20.sol";
import { ERC20Mock } from "../../../utils/mocks/tokens/ERC20Mock.sol";
import {
    IUniswapV3PoolExtension
} from "../../../utils/fixtures/uniswap-v3/extensions/interfaces/IUniswapV3PoolExtension.sol";
import { LiquidityAmounts } from "../../../../src/asset-modules/UniswapV3/libraries/LiquidityAmounts.sol";
import { TickMath } from "../../../../src/asset-modules/UniswapV3/libraries/TickMath.sol";
import { UniswapV3AM_Fuzz_Test } from "./_UniswapV3AM.fuzz.t.sol";

/**
 * @notice Fuzz tests for the function "getValue" of contract "UniswapV3AM".
 */
// forge-lint: disable-next-item(unsafe-typecast)
contract GetValue_UniswapV3AM_Fuzz_Test is UniswapV3AM_Fuzz_Test {
    /* ///////////////////////////////////////////////////////////////
                              SETUP
    /////////////////////////////////////////////////////////////// */

    function setUp() public override {
        UniswapV3AM_Fuzz_Test.setUp();

        deployUniswapV3AM(address(nonfungiblePositionManager));
    }

    /*//////////////////////////////////////////////////////////////
                              TESTS
    //////////////////////////////////////////////////////////////*/

    function testFuzz_Revert_getValue_UnknownId(uint96 tokenId) public {
        // Given: No position is minted.

        // When: The value of the position is queried.
        // Then: It reverts in the position manager.
        vm.expectRevert("Invalid token ID");
        uniV3AM.getValue(address(creditorUsd), address(nonfungiblePositionManager), tokenId, 1);
    }

    function testFuzz_Success_getValue_valueInUsd(TestVariables memory vars) public {
        // Check that ticks are within allowed ranges.
        (vars.tickLower, vars.tickUpper) = givenValidTicks(vars.tickLower, vars.tickUpper);

        // Deploy and sort tokens.
        vars.decimals0 = bound(vars.decimals0, 6, 18);
        vars.decimals1 = bound(vars.decimals1, 6, 18);

        vm.startPrank(users.tokenCreator);
        ERC20 token0 = new ERC20Mock("TOKEN0", "TOK0", uint8(vars.decimals0));
        ERC20 token1 = new ERC20Mock("TOKEN1", "TOK1", uint8(vars.decimals1));
        if (address(token0) > address(token1)) {
            (token0, token1) = (token1, token0);
            (vars.decimals0, vars.decimals1) = (vars.decimals1, vars.decimals0);
            (vars.priceToken0, vars.priceToken1) = (vars.priceToken1, vars.priceToken0);
        }

        // Avoid divide by 0 in next line.
        vars.priceToken1 = uint64(bound(vars.priceToken1, 1, type(uint64).max));
        // Check that sqrtPriceX96 is within allowed Uniswap V3 ranges.
        uint256 minPriceToken0 = (vars.priceToken1 * 10 ** (18 - vars.decimals1) - 1) / 10 ** 28 + 1;
        vars.priceToken0 =
            uint64(bound(vars.priceToken0, (minPriceToken0 - 1) / 10 ** (18 - vars.decimals0) + 1, type(uint64).max));
        uint160 sqrtPriceX96 = uniV3AM.getSqrtPriceX96(
            vars.priceToken0 * 10 ** (18 - vars.decimals0), vars.priceToken1 * 10 ** (18 - vars.decimals1)
        );

        // Create Uniswap V3 pool initiated at tickCurrent with cardinality 300.
        IUniswapV3PoolExtension pool = createPoolUniV3(address(token0), address(token1), 100, sqrtPriceX96, 300);

        // Check that Liquidity is within allowed ranges.
        vars.liquidity = uint80(bound(vars.liquidity, 0, pool.maxLiquidityPerTick()));
        // Mint liquidity position.
        (uint256 tokenId,,) =
            addLiquidityUniV3(pool, vars.liquidity, users.liquidityProvider, vars.tickLower, vars.tickUpper, false);

        // Calculate amounts of underlying tokens.
        // We do not use the fuzzed liquidity, but fetch liquidity from the contract.
        // This is because there might be some small differences due to rounding errors.
        (,,,,,,, uint128 liquidity_,,,,) = nonfungiblePositionManager.positions(tokenId);
        (uint256 amount0, uint256 amount1) = LiquidityAmounts.getAmountsForLiquidity(
            sqrtPriceX96,
            TickMath.getSqrtRatioAtTick(vars.tickLower),
            TickMath.getSqrtRatioAtTick(vars.tickUpper),
            liquidity_
        );

        // Overflows Uniswap libraries, not realistic.
        vm.assume(amount0 < type(uint104).max);
        vm.assume(amount1 < type(uint104).max);

        // Add underlying tokens and its oracles to Arcadia.
        addAssetToArcadia(address(token0), int256(uint256(vars.priceToken0)));
        addAssetToArcadia(address(token1), int256(uint256(vars.priceToken1)));

        // Calculate the expected value
        uint256 valueToken0 = uint256(vars.priceToken0) * amount0 / 10 ** vars.decimals0;
        uint256 valueToken1 = uint256(vars.priceToken1) * amount1 / 10 ** vars.decimals1;

        (uint256 actualValueInUsd,,) =
            uniV3AM.getValue(address(creditorUsd), address(nonfungiblePositionManager), tokenId, 1);

        assertEq(actualValueInUsd, valueToken0 + valueToken1);
    }

    function testFuzz_Success_getValue_ZeroLiquidity(TestVariables memory vars, int24 tickCurrent) public {
        // Given: A position in a pool of two tokens with a trusted usd price.
        vars.priceToken1 = uint64(bound(vars.priceToken1, 1, type(uint64).max));
        IUniswapV3PoolExtension pool = deployPoolAtPrices(tickCurrent, vars.priceToken0, vars.priceToken1);
        (vars.tickLower, vars.tickUpper) = givenValidTicks(vars.tickLower, vars.tickUpper);
        uint128 liquidity = uint128(bound(vars.liquidity, 1, pool.maxLiquidityPerTick()));
        (uint256 tokenId,,) =
            addLiquidityUniV3(pool, liquidity, users.liquidityProvider, vars.tickLower, vars.tickUpper, false);

        // And: All liquidity is removed, but the tokens are not yet collected.
        removeLiquidity(tokenId);

        // When: The value of the position is queried.
        (uint256 valueInUsd,,) = uniV3AM.getValue(address(creditorUsd), address(nonfungiblePositionManager), tokenId, 1);

        // Then: The owed tokens have no value without principal.
        assertEq(valueInUsd, 0);
    }

    function testFuzz_Success_getValue_LiquidityIncreasedAfterDeposit(
        TestVariables memory vars,
        int24 tickCurrent,
        uint128 liquidityIncrease
    ) public {
        // Given: A position in a pool of two tokens with a trusted usd price.
        vars.priceToken1 = uint64(bound(vars.priceToken1, 1, type(uint64).max));
        IUniswapV3PoolExtension pool = deployPoolAtPrices(tickCurrent, vars.priceToken0, vars.priceToken1);
        (vars.tickLower, vars.tickUpper) = givenValidTicks(vars.tickLower, vars.tickUpper);

        // And: The principal at the trusted price and its usd value stay below the maximum exposures.
        uint128 liquidity;
        uint256 tokenId;
        uint256 expectedValue;
        {
            uint160 trustedSqrtPriceX96 =
                uint160(calculateAndValidateRangeTickCurrent(vars.priceToken0, vars.priceToken1));
            liquidity = givenValidLiquidity(
                vars.liquidity,
                pool.maxLiquidityPerTick() - 1,
                uint256(type(uint112).max) * 1e18 / (uint256(vars.priceToken0) + vars.priceToken1 + 1e18),
                trustedSqrtPriceX96,
                vars.tickLower,
                vars.tickUpper
            );
            (tokenId,,) =
                addLiquidityUniV3(pool, liquidity, users.liquidityProvider, vars.tickLower, vars.tickUpper, false);
            (,,,,,,, liquidity,,,,) = nonfungiblePositionManager.positions(tokenId);
            (uint256 principal0, uint256 principal1) = LiquidityAmounts.getAmountsForLiquidity(
                trustedSqrtPriceX96,
                TickMath.getSqrtRatioAtTick(vars.tickLower),
                TickMath.getSqrtRatioAtTick(vars.tickUpper),
                liquidity
            );
            expectedValue = principal0 * vars.priceToken0 / 1e18 + principal1 * vars.priceToken1 / 1e18;
        }

        // And: The position is deposited.
        vm.prank(users.riskManager);
        registry.setRiskParametersOfDerivedAM(address(creditorUsd), address(uniV3AM), type(uint112).max, 100);
        vm.prank(address(registry));
        uniV3AM.processDirectDeposit(address(creditorUsd), address(nonfungiblePositionManager), tokenId, 1);

        // And: Someone else increases the liquidity of the position.
        {
            liquidityIncrease = uint128(bound(liquidityIncrease, 1, pool.maxLiquidityPerTick() - liquidity));
            (uint160 sqrtPriceX96,,,,,,) = pool.slot0();
            (uint256 amount0, uint256 amount1) = LiquidityAmounts.getAmountsForLiquidity(
                sqrtPriceX96,
                TickMath.getSqrtRatioAtTick(vars.tickLower),
                TickMath.getSqrtRatioAtTick(vars.tickUpper),
                liquidityIncrease
            );
            increaseLiquidityUniV3(pool, tokenId, amount0, amount1, false);
            (,,,,,,, uint128 liquidityAfter,,,,) = nonfungiblePositionManager.positions(tokenId);
            assertGt(liquidityAfter, liquidity);
        }

        // When: The value of the position is queried.
        (uint256 valueInUsd,,) = uniV3AM.getValue(address(creditorUsd), address(nonfungiblePositionManager), tokenId, 1);

        // Then: The value is the usd value of the liquidity at the time of the deposit.
        assertEq(valueInUsd, expectedValue);
    }

    function testFuzz_Success_getValue_RiskFactors(
        uint256 decimals0,
        uint256 decimals1,
        uint256 collFactor0,
        uint256 liqFactor0,
        uint256 collFactor1,
        uint256 liqFactor1,
        uint256 riskFactorUniV3
    ) public {
        liqFactor0 = bound(liqFactor0, 0, AssetValuationLib.ONE_4);
        collFactor0 = bound(collFactor0, 0, liqFactor0);
        liqFactor1 = bound(liqFactor1, 0, AssetValuationLib.ONE_4);
        collFactor1 = bound(collFactor1, 0, liqFactor1);
        riskFactorUniV3 = bound(riskFactorUniV3, 0, AssetValuationLib.ONE_4);

        // Deploy and sort tokens.
        decimals0 = bound(decimals0, 6, 18);
        decimals1 = bound(decimals1, 6, 18);

        vm.startPrank(users.tokenCreator);
        ERC20 token0 = new ERC20Mock("TOKEN0", "TOK0", uint8(decimals0));
        ERC20 token1 = new ERC20Mock("TOKEN1", "TOK1", uint8(decimals1));
        if (address(token0) > address(token1)) {
            (token0, token1) = (token1, token0);
            (decimals0, decimals1) = (decimals1, decimals0);
        }

        IUniswapV3PoolExtension pool =
            createPoolUniV3(address(token0), address(token1), 100, TickMath.getSqrtRatioAtTick(0), 300);
        (uint256 tokenId,,) = addLiquidityUniV3(pool, 1e5, users.liquidityProvider, 0, 10, true);

        // Add underlying tokens and its oracles to Arcadia.
        addAssetToArcadia(address(token0), 1);
        addAssetToArcadia(address(token1), 1);

        vm.startPrank(users.riskManager);
        registry.setRiskParametersOfPrimaryAsset(
            address(creditorUsd), address(token0), 0, type(uint112).max, uint16(collFactor0), uint16(liqFactor0)
        );
        registry.setRiskParametersOfPrimaryAsset(
            address(creditorUsd), address(token1), 0, type(uint112).max, uint16(collFactor1), uint16(liqFactor1)
        );
        registry.setRiskParametersOfDerivedAM(
            address(creditorUsd), address(uniV3AM), type(uint112).max, uint16(riskFactorUniV3)
        );
        vm.stopPrank();

        // First take minimum of each risk factor.
        uint256 expectedCollFactor = collFactor0 < collFactor1 ? collFactor0 : collFactor1;
        uint256 expectedLiqFactor = liqFactor0 < liqFactor1 ? liqFactor0 : liqFactor1;

        // Next apply risk factor for uniswap V3.
        expectedCollFactor = expectedCollFactor * riskFactorUniV3 / AssetValuationLib.ONE_4;
        expectedLiqFactor = expectedLiqFactor * riskFactorUniV3 / AssetValuationLib.ONE_4;

        (, uint256 actualCollFactor, uint256 actualLiqFactor) =
            uniV3AM.getValue(address(creditorUsd), address(nonfungiblePositionManager), tokenId, 1);

        assertEq(actualCollFactor, expectedCollFactor);
        assertEq(actualLiqFactor, expectedLiqFactor);
    }
}
