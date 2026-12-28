/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { AssetValuationLib } from "../../../../src/libraries/AssetValuationLib.sol";
import { DefaultUniswapV4AM_Fuzz_Test } from "./_DefaultUniswapV4AM.fuzz.t.sol";
import { ERC20 } from "../../../../lib/solmate/src/tokens/ERC20.sol";
import { ERC20Mock } from "../../../utils/mocks/tokens/ERC20Mock.sol";
import { LiquidityAmounts } from "../../../../src/asset-modules/UniswapV3/libraries/LiquidityAmounts.sol";
import { TickMath } from "../../../../lib/v4-periphery/lib/v4-core/src/libraries/TickMath.sol";

/**
 * @notice Fuzz tests for the function "getValue" of contract "DefaultUniswapV4AM".
 */
// forge-lint: disable-next-item(unsafe-typecast)
contract GetValue_DefaultUniswapV4AM_Fuzz_Test is DefaultUniswapV4AM_Fuzz_Test {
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

    function testFuzz_Revert_getValue_UnknownId(uint96 tokenId, uint256 amount) public {
        // Given: No position is minted.

        // When: The value of the position is queried.
        // Then: It reverts, there is no asset module for the zero address.
        vm.expectRevert(bytes(""));
        uniswapV4AM.getValue(address(creditorUsd), address(positionManagerV4), tokenId, amount);
    }

    function testFuzz_Success_getValue(TestVariables memory vars) public {
        // Given : Valid ticks
        (vars.tickLower, vars.tickUpper) = givenValidTicks(vars.tickLower, vars.tickUpper);

        // And : Deploy and sort tokens.
        vars.decimals0 = bound(vars.decimals0, 6, 18);
        vars.decimals1 = bound(vars.decimals1, 6, 18);

        vm.startPrank(users.tokenCreator);
        ERC20 token0_ = new ERC20Mock("TOKEN0", "TOK0", uint8(vars.decimals0));
        ERC20 token1_ = new ERC20Mock("TOKEN1", "TOK1", uint8(vars.decimals1));
        if (address(token0_) > address(token1_)) {
            (token0_, token1_) = (token1_, token0_);
            (vars.decimals0, vars.decimals1) = (vars.decimals1, vars.decimals0);
            (vars.priceToken0, vars.priceToken1) = (vars.priceToken1, vars.priceToken0);
        }
        vm.stopPrank();

        // And : Avoid divide by 0 in next line.
        vars.priceToken1 = uint64(bound(vars.priceToken1, 1, type(uint64).max));
        // And : sqrtPriceX96 is within the allowed Uniswap V4 range.
        uint256 minPriceToken0 = (vars.priceToken1 * 10 ** (18 - vars.decimals1) - 1) / 10 ** 28 + 1;
        vars.priceToken0 =
            uint64(bound(vars.priceToken0, (minPriceToken0 - 1) / 10 ** (18 - vars.decimals0) + 1, type(uint64).max));
        uint160 sqrtPriceX96 = uniswapV4AM.getSqrtPriceX96(
            vars.priceToken0 * 10 ** (18 - vars.decimals0), vars.priceToken1 * 10 ** (18 - vars.decimals1)
        );

        // And : Initialize Uniswap V4 pool initiated at tickCurrent with tickSpacing = 1.
        int24 tickSpacing = 1;
        randomPoolKey =
            initializePoolV4(address(token0_), address(token1_), sqrtPriceX96, address(validHook), 500, tickSpacing);

        // And : Liquidity is within allowed ranges, its amounts do not overflow the Uniswap libraries.
        vars.liquidity = uint80(
            givenValidLiquidity(
                vars.liquidity, type(uint80).max, type(uint104).max, sqrtPriceX96, vars.tickLower, vars.tickUpper
            )
        );

        // And : Liquidity position is minted.
        uint256 tokenId = mintPositionV4(
            randomPoolKey,
            vars.tickLower,
            vars.tickUpper,
            vars.liquidity,
            type(uint128).max,
            type(uint128).max,
            users.owner
        );

        // Calculate amounts of underlying tokens.
        // We do not use the fuzzed liquidity, but fetch liquidity from the contract.
        // This is because there might be some small differences due to rounding errors.
        bytes32 positionKey = keccak256(
            abi.encodePacked(address(positionManagerV4), vars.tickLower, vars.tickUpper, bytes32(uint256(tokenId)))
        );
        uint128 liquidity = stateView.getPositionLiquidity(randomPoolKey.toId(), positionKey);
        (uint256 amount0, uint256 amount1) = LiquidityAmounts.getAmountsForLiquidity(
            sqrtPriceX96,
            TickMath.getSqrtPriceAtTick(vars.tickLower),
            TickMath.getSqrtPriceAtTick(vars.tickUpper),
            liquidity
        );

        // And : Add underlying tokens and its oracles to Arcadia.
        addAssetToArcadia(address(token0_), int256(uint256(vars.priceToken0)));
        addAssetToArcadia(address(token1_), int256(uint256(vars.priceToken1)));

        // Calculate the expected value
        uint256 valueToken0 = uint256(vars.priceToken0) * amount0 / 10 ** vars.decimals0;
        uint256 valueToken1 = uint256(vars.priceToken1) * amount1 / 10 ** vars.decimals1;

        // When : calling getValue()
        (uint256 actualValueInUsd,,) =
            uniswapV4AM.getValue(address(creditorUsd), address(positionManagerV4), tokenId, 1);

        // Then : It should return the correct value
        assertEq(actualValueInUsd, valueToken0 + valueToken1);
    }

    function testFuzz_Success_getValue_Deposited(
        uint256 liquidity,
        int24 tickLower,
        int24 tickUpper,
        uint256 priceToken0,
        uint256 priceToken1
    ) public {
        // Given: Two tokens with a trusted usd price.
        priceToken0 = bound(priceToken0, 1, type(uint64).max);
        priceToken1 = bound(priceToken1, 1, type(uint64).max);
        addAssetToArcadia(address(token0), int256(priceToken0));
        addAssetToArcadia(address(token1), int256(priceToken1));

        // And: A position in a pool of both tokens, its amounts and their usd value stay below the maximum exposures.
        (tickLower, tickUpper) = givenValidTicks(tickLower, tickUpper);
        liquidity = givenValidLiquidity(
            liquidity,
            type(uint128).max,
            uint256(type(uint112).max) * 1e18 / (priceToken0 + priceToken1 + 1e18),
            uint160(calculateAndValidateRangeTickCurrent(priceToken0, priceToken1)),
            tickLower,
            tickUpper
        );
        (uint256 tokenId, uint256 amount0, uint256 amount1,) =
            givenValidPosition(liquidity, tickLower, tickUpper, priceToken0, priceToken1, 0);
        uint256 expectedValue = amount0 * priceToken0 / 1e18 + amount1 * priceToken1 / 1e18;

        // And: The position is deposited.
        vm.prank(users.riskManager);
        v4HooksRegistry.setRiskParametersOfDerivedAM(address(creditorUsd), address(uniswapV4AM), type(uint112).max, 100);
        vm.prank(address(v4HooksRegistry));
        uniswapV4AM.processDirectDeposit(address(creditorUsd), address(positionManagerV4), tokenId, 1);

        // When: The value of the position is queried.
        (uint256 valueInUsd,,) = uniswapV4AM.getValue(address(creditorUsd), address(positionManagerV4), tokenId, 1);

        // Then: The value is the usd value of both amounts.
        assertEq(valueInUsd, expectedValue);
    }

    function testFuzz_Success_getValue_ZeroLiquidity(
        uint96 tokenId,
        int24 tickLower,
        int24 tickUpper,
        uint256 priceToken0,
        uint256 priceToken1
    ) public {
        // Given: Two tokens with a trusted usd price.
        (priceToken0, priceToken1) = givenValidPrices(priceToken0, priceToken1);
        addAssetToArcadia(address(token0), int256(priceToken0));
        addAssetToArcadia(address(token1), int256(priceToken1));

        // And: A position without liquidity in a pool of both tokens.
        randomPoolKey = initializePoolV4(
            address(token0), address(token1), TickMath.getSqrtPriceAtTick(0), address(validHook), 500, 1
        );
        (tickLower, tickUpper) = givenValidTicks(tickLower, tickUpper);
        positionManagerV4.setPosition(users.owner, randomPoolKey, tickLower, tickUpper, tokenId);

        // When: The value of the position is queried.
        (uint256 valueInUsd,,) = uniswapV4AM.getValue(address(creditorUsd), address(positionManagerV4), tokenId, 1);

        // Then: The value is zero.
        assertEq(valueInUsd, 0);
    }

    function testFuzz_Success_getValue_NativeToken(TestVariables memory vars) public {
        // Given : Valid ticks
        (vars.tickLower, vars.tickUpper) = givenValidTicks(vars.tickLower, vars.tickUpper);

        // And : Deploy tokens.
        vars.decimals0 = 18;
        vars.decimals1 = bound(vars.decimals1, 6, 18);

        vm.prank(users.tokenCreator);
        ERC20 token1_ = new ERC20Mock("TOKEN1", "TOK1", uint8(vars.decimals1));

        // And : Avoid divide by 0 in next line.
        vars.priceToken1 = uint64(bound(vars.priceToken1, 1, type(uint64).max));
        // And : sqrtPriceX96 is within the allowed Uniswap V4 range.
        uint256 minPriceToken0 = (vars.priceToken1 * 10 ** (18 - vars.decimals1) - 1) / 10 ** 28 + 1;
        vars.priceToken0 =
            uint64(bound(vars.priceToken0, (minPriceToken0 - 1) / 10 ** (18 - vars.decimals0) + 1, type(uint64).max));
        uint160 sqrtPriceX96 = uniswapV4AM.getSqrtPriceX96(
            vars.priceToken0 * 10 ** (18 - vars.decimals0), vars.priceToken1 * 10 ** (18 - vars.decimals1)
        );

        // And : Initialize Uniswap V4 pool initiated at tickCurrent with tickSpacing = 1.
        int24 tickSpacing = 1;
        randomPoolKey =
            initializePoolV4(address(0), address(token1_), sqrtPriceX96, address(validHook), 500, tickSpacing);

        // And : Liquidity is within allowed ranges, its amounts do not overflow the Uniswap libraries.
        vars.liquidity = uint80(
            givenValidLiquidity(
                vars.liquidity, type(uint80).max, type(uint104).max, sqrtPriceX96, vars.tickLower, vars.tickUpper
            )
        );

        // And : Liquidity position is minted.
        uint256 tokenId = mintPositionV4(
            randomPoolKey,
            vars.tickLower,
            vars.tickUpper,
            vars.liquidity,
            type(uint128).max,
            type(uint128).max,
            users.owner
        );

        // Calculate amounts of underlying tokens.
        // We do not use the fuzzed liquidity, but fetch liquidity from the contract.
        // This is because there might be some small differences due to rounding errors.
        bytes32 positionKey = keccak256(
            abi.encodePacked(address(positionManagerV4), vars.tickLower, vars.tickUpper, bytes32(uint256(tokenId)))
        );
        uint128 liquidity = stateView.getPositionLiquidity(randomPoolKey.toId(), positionKey);
        (uint256 amount0, uint256 amount1) = LiquidityAmounts.getAmountsForLiquidity(
            sqrtPriceX96,
            TickMath.getSqrtPriceAtTick(vars.tickLower),
            TickMath.getSqrtPriceAtTick(vars.tickUpper),
            liquidity
        );

        // And : Add underlying tokens and its oracles to Arcadia.
        addNativeTokenToArcadia(address(0), int256(uint256(vars.priceToken0)));
        addAssetToArcadia(address(token1_), int256(uint256(vars.priceToken1)));

        // Calculate the expected value
        uint256 valueToken0 = uint256(vars.priceToken0) * amount0 / 10 ** vars.decimals0;
        uint256 valueToken1 = uint256(vars.priceToken1) * amount1 / 10 ** vars.decimals1;

        // When : calling getValue()
        (uint256 actualValueInUsd,,) =
            uniswapV4AM.getValue(address(creditorUsd), address(positionManagerV4), tokenId, 1);

        // Then : It should return the correct value
        assertEq(actualValueInUsd, valueToken0 + valueToken1);
    }

    function testFuzz_Success_getValue_RiskFactors(
        uint256 decimals0,
        uint256 decimals1,
        uint256 collFactor0,
        uint256 liqFactor0,
        uint256 collFactor1,
        uint256 liqFactor1,
        uint256 riskFactorUniV4
    ) public {
        // Given : Valid risk factors
        liqFactor0 = bound(liqFactor0, 0, AssetValuationLib.ONE_4);
        collFactor0 = bound(collFactor0, 0, liqFactor0);
        liqFactor1 = bound(liqFactor1, 0, AssetValuationLib.ONE_4);
        collFactor1 = bound(collFactor1, 0, liqFactor1);
        riskFactorUniV4 = bound(riskFactorUniV4, 0, AssetValuationLib.ONE_4);

        // Deploy and sort tokens.
        decimals0 = bound(decimals0, 6, 18);
        decimals1 = bound(decimals1, 6, 18);

        vm.startPrank(users.tokenCreator);
        ERC20 token0_ = new ERC20Mock("TOKEN0", "TOK0", uint8(decimals0));
        ERC20 token1_ = new ERC20Mock("TOKEN1", "TOK1", uint8(decimals1));
        if (address(token0_) > address(token1_)) {
            (token0_, token1_) = (token1_, token0_);
            (decimals0, decimals1) = (decimals1, decimals0);
        }

        // And : Initialize Uniswap V4 pool initiated at tickCurrent with tickSpacing = 1.
        int24 tickSpacing = 1;
        randomPoolKey = initializePoolV4(
            address(token0_), address(token1_), TickMath.getSqrtPriceAtTick(0), address(validHook), 500, tickSpacing
        );

        // And : Liquidity position is minted.
        uint256 tokenId = mintPositionV4(randomPoolKey, 0, 10, 1e19, type(uint128).max, type(uint128).max, users.owner);

        // Add underlying tokens and its oracles to Arcadia.
        addAssetToArcadia(address(token0_), 1);
        addAssetToArcadia(address(token1_), 1);

        vm.startPrank(users.riskManager);
        registry.setRiskParametersOfPrimaryAsset(
            address(creditorUsd), address(token0_), 0, type(uint112).max, uint16(collFactor0), uint16(liqFactor0)
        );
        registry.setRiskParametersOfPrimaryAsset(
            address(creditorUsd), address(token1_), 0, type(uint112).max, uint16(collFactor1), uint16(liqFactor1)
        );
        v4HooksRegistry.setRiskParametersOfDerivedAM(
            address(creditorUsd), address(uniswapV4AM), type(uint112).max, uint16(riskFactorUniV4)
        );
        vm.stopPrank();

        // First take minimum of each risk factor.
        uint256 expectedCollFactor = collFactor0 < collFactor1 ? collFactor0 : collFactor1;
        uint256 expectedLiqFactor = liqFactor0 < liqFactor1 ? liqFactor0 : liqFactor1;

        // Next apply risk factor for uniswap V4.
        expectedCollFactor = expectedCollFactor * riskFactorUniV4 / AssetValuationLib.ONE_4;
        expectedLiqFactor = expectedLiqFactor * riskFactorUniV4 / AssetValuationLib.ONE_4;

        (, uint256 actualCollFactor, uint256 actualLiqFactor) =
            uniswapV4AM.getValue(address(creditorUsd), address(positionManagerV4), tokenId, 1);

        assertEq(actualCollFactor, expectedCollFactor);
        assertEq(actualLiqFactor, expectedLiqFactor);
    }
}
