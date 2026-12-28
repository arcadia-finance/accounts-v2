/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { AssetValuationLib } from "../../../../src/libraries/AssetValuationLib.sol";
import { Constants } from "../../../utils/Constants.sol";
import { DefaultUniswapV4AM_Fuzz_Test } from "./_DefaultUniswapV4AM.fuzz.t.sol";
import { ERC20Mock } from "../../../utils/mocks/tokens/ERC20Mock.sol";
import { FixedPointMathLib } from "../../../../lib/solmate/src/utils/FixedPointMathLib.sol";
import { PoolKey } from "../../../../lib/v4-periphery/lib/v4-core/src/types/PoolKey.sol";
import { TickMath } from "../../../../lib/v4-periphery/lib/v4-core/src/libraries/TickMath.sol";

/**
 * @notice Fuzz tests for the function "getRiskFactors" of contract "DefaultUniswapV4AM".
 */
// forge-lint: disable-next-item(unsafe-typecast)
contract GetRiskFactors_DefaultUniswapV4AM_Fuzz_Test is DefaultUniswapV4AM_Fuzz_Test {
    using FixedPointMathLib for uint256;
    /* ///////////////////////////////////////////////////////////////
                              SETUP
    /////////////////////////////////////////////////////////////// */

    function setUp() public virtual override {
        DefaultUniswapV4AM_Fuzz_Test.setUp();
    }

    /* ///////////////////////////////////////////////////////////////
                              TESTS
    /////////////////////////////////////////////////////////////// */

    function testFuzz_Revert_getRiskFactors_UnknownId(uint96 tokenId) public {
        // Given: No position is minted.

        // When: The risk factors of the position are read.
        // Then: It reverts, there is no asset module for the zero address.
        vm.expectRevert(bytes(""));
        uniswapV4AM.getRiskFactors(address(creditorUsd), address(positionManagerV4), tokenId);
    }

    function testFuzz_Success_getRiskFactors(TestVariables memory vars) public {
        // Given : Valid ticks
        (vars.tickLower, vars.tickUpper) = givenValidTicks(vars.tickLower, vars.tickUpper);

        // And : Initialize Uniswap V4 pool (initial tick set to zero, no impact on testing here).
        int24 tickSpacing = 1;
        PoolKey memory stable1ToToken1PoolKey = initializePoolV4(
            address(mockERC20.stable1),
            address(mockERC20.token1),
            TickMath.getSqrtPriceAtTick(0),
            address(validHook),
            500,
            tickSpacing
        );

        // And : Liquidity is within allowed ranges.
        vars.liquidity =
            uint80(bound(vars.liquidity, 1e18 + 1, poolManager.getTickSpacingToMaxLiquidityPerTick(tickSpacing)));

        // And : Liquidity position is minted.
        uint256 tokenId = mintPositionV4(
            stable1ToToken1PoolKey,
            vars.tickLower,
            vars.tickUpper,
            vars.liquidity,
            type(uint128).max,
            type(uint128).max,
            users.owner
        );

        // And : Risk factor is set for creditorUsd to 10_000
        address creditor = address(creditorUsd);
        uint256 riskFactor = AssetValuationLib.ONE_4;
        vm.prank(address(v4HooksRegistry));
        uniswapV4AM.setRiskParameters(creditor, type(uint112).max, uint16(riskFactor));

        uint16 expectedCollateralFactor;
        uint16 expectedLiquidationFactor;
        {
            address[] memory assets = new address[](2);
            assets[0] = address(mockERC20.stable1);
            assets[1] = address(mockERC20.token1);
            uint256[] memory assetIds = new uint256[](2);

            (uint16[] memory collateralFactors, uint16[] memory liquidationFactors) =
                v4HooksRegistry.getRiskFactors(creditor, assets, assetIds);

            // Keep the lowest risk factor of all underlying assets.
            expectedCollateralFactor = uint16(
                collateralFactors[0] < collateralFactors[1]
                    ? riskFactor.mulDivDown(collateralFactors[0], AssetValuationLib.ONE_4)
                    : riskFactor.mulDivDown(collateralFactors[1], AssetValuationLib.ONE_4)
            );
            expectedLiquidationFactor = uint16(
                liquidationFactors[0] < liquidationFactors[1]
                    ? riskFactor.mulDivDown(liquidationFactors[0], AssetValuationLib.ONE_4)
                    : riskFactor.mulDivDown(liquidationFactors[1], AssetValuationLib.ONE_4)
            );
        }

        // When : Calling getRiskfactors()
        (uint16 collateralFactor, uint16 liquidationFactor) =
            uniswapV4AM.getRiskFactors(address(creditorUsd), address(positionManagerV4), tokenId);

        // Then : It should return the correct values
        assertEq(collateralFactor, expectedCollateralFactor);
        assertEq(liquidationFactor, expectedLiquidationFactor);
        assertGt(collateralFactor, 0);
        assertGt(liquidationFactor, 0);
    }

    function testFuzz_Success_getRiskFactors_Deposited(
        uint96 tokenId,
        int24 tickLower,
        int24 tickUpper,
        uint112 liquidity,
        uint16 riskFactor,
        uint16 collateralFactor0,
        uint16 liquidationFactor0,
        uint16 collateralFactor1,
        uint16 liquidationFactor1
    ) public {
        // Given: A pool of two tokens with the same usd price.
        token0 = new ERC20Mock("Token 0", "TOK0", 18);
        token1 = new ERC20Mock("Token 1", "TOK1", 18);
        addAssetToArcadia(address(token0), 1e18);
        addAssetToArcadia(address(token1), 1e18);
        stablePoolKey = initializePoolV4(
            address(token0), address(token1), TickMath.getSqrtPriceAtTick(0), address(validHook), 500, 1
        );

        // And: Both tokens and the asset module have their own risk factors.
        riskFactor = uint16(bound(riskFactor, 0, AssetValuationLib.ONE_4));
        liquidationFactor0 = uint16(bound(liquidationFactor0, 0, AssetValuationLib.ONE_4));
        liquidationFactor1 = uint16(bound(liquidationFactor1, 0, AssetValuationLib.ONE_4));
        collateralFactor0 = uint16(bound(collateralFactor0, 0, liquidationFactor0));
        collateralFactor1 = uint16(bound(collateralFactor1, 0, liquidationFactor1));
        vm.startPrank(users.riskManager);
        registry.setRiskParametersOfPrimaryAsset(
            address(creditorUsd), address(token0), 0, type(uint112).max, collateralFactor0, liquidationFactor0
        );
        registry.setRiskParametersOfPrimaryAsset(
            address(creditorUsd), address(token1), 0, type(uint112).max, collateralFactor1, liquidationFactor1
        );
        v4HooksRegistry.setRiskParametersOfDerivedAM(
            address(creditorUsd), address(uniswapV4AM), type(uint112).max, riskFactor
        );
        vm.stopPrank();

        // And: A position is deposited, its usd value is below twice its liquidity.
        liquidity = uint112(bound(liquidity, 1, type(uint112).max / 2));
        setPositionWithHooks(address(validHook), tokenId, tickLower, tickUpper, liquidity);
        vm.prank(address(v4HooksRegistry));
        uniswapV4AM.processDirectDeposit(address(creditorUsd), address(positionManagerV4), tokenId, 1);

        // When: The risk factors of the position are read.
        (uint16 collateralFactor, uint16 liquidationFactor) =
            uniswapV4AM.getRiskFactors(address(creditorUsd), address(positionManagerV4), tokenId);

        // Then: The lowest factor of both tokens is lowered with that of the asset module.
        uint256 lowestCollateralFactor = collateralFactor0 < collateralFactor1 ? collateralFactor0 : collateralFactor1;
        uint256 lowestLiquidationFactor =
            liquidationFactor0 < liquidationFactor1 ? liquidationFactor0 : liquidationFactor1;
        assertEq(collateralFactor, lowestCollateralFactor * riskFactor / AssetValuationLib.ONE_4);
        assertEq(liquidationFactor, lowestLiquidationFactor * riskFactor / AssetValuationLib.ONE_4);
    }

    function testFuzz_Success_getRiskFactors_BurnedAfterWithdrawal(
        int24 tickLower,
        int24 tickUpper,
        uint256 liquidity,
        uint16 riskFactor,
        uint16 collateralFactorToken,
        uint16 liquidationFactorToken
    ) public {
        // Given: Both tokens and the asset module have their own risk factors.
        riskFactor = uint16(bound(riskFactor, 0, AssetValuationLib.ONE_4));
        liquidationFactorToken = uint16(bound(liquidationFactorToken, 0, AssetValuationLib.ONE_4));
        collateralFactorToken = uint16(bound(collateralFactorToken, 0, liquidationFactorToken));
        vm.startPrank(users.riskManager);
        registry.setRiskParametersOfPrimaryAsset(
            address(creditorUsd),
            address(mockERC20.stable1),
            0,
            type(uint112).max,
            collateralFactorToken,
            liquidationFactorToken
        );
        registry.setRiskParametersOfPrimaryAsset(
            address(creditorUsd),
            address(mockERC20.stable2),
            0,
            type(uint112).max,
            collateralFactorToken,
            liquidationFactorToken
        );
        v4HooksRegistry.setRiskParametersOfDerivedAM(
            address(creditorUsd), address(uniswapV4AM), type(uint112).max, riskFactor
        );
        vm.stopPrank();

        // And: A position of which the usd value, in 18 decimals, fits the uint112 exposure.
        (tickLower, tickUpper) = givenValidTicks(tickLower, tickUpper);
        liquidity = bound(liquidity, 1, type(uint112).max / 10 ** (18 - Constants.STABLE_DECIMALS) / 4);
        uint256 tokenId = mintPositionV4(
            stablePoolKey,
            tickLower,
            tickUpper,
            liquidity,
            type(uint128).max,
            type(uint128).max,
            users.liquidityProvider
        );

        // And: The position is deposited, withdrawn and burned.
        vm.startPrank(address(v4HooksRegistry));
        uniswapV4AM.processDirectDeposit(address(creditorUsd), address(positionManagerV4), tokenId, 1);
        uniswapV4AM.processDirectWithdrawal(address(creditorUsd), address(positionManagerV4), tokenId, 1);
        vm.stopPrank();
        burnPosition(tokenId);

        // When: The risk factors of the position are read.
        (uint16 collateralFactor, uint16 liquidationFactor) =
            uniswapV4AM.getRiskFactors(address(creditorUsd), address(positionManagerV4), tokenId);

        // Then: The factor of both tokens is lowered with that of the asset module.
        assertEq(collateralFactor, uint256(collateralFactorToken) * riskFactor / AssetValuationLib.ONE_4);
        assertEq(liquidationFactor, uint256(liquidationFactorToken) * riskFactor / AssetValuationLib.ONE_4);
    }
}
