/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { AssetValuationLib } from "../../../../src/libraries/AssetValuationLib.sol";
import {
    IUniswapV3PoolExtension
} from "../../../utils/fixtures/uniswap-v3/extensions/interfaces/IUniswapV3PoolExtension.sol";
import { UniswapV3AM_Fuzz_Test } from "./_UniswapV3AM.fuzz.t.sol";

/**
 * @notice Fuzz tests for the function "getRiskFactors" of contract "UniswapV3AM".
 */
// forge-lint: disable-next-item(unsafe-typecast)
contract GetRiskFactors_UniswapV3AM_Fuzz_Test is UniswapV3AM_Fuzz_Test {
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

    function testFuzz_Revert_getRiskFactors_UnknownId(uint96 tokenId) public {
        // Given: No position is minted.

        // When: The risk factors of the position are read.
        // Then: It reverts in the position manager.
        vm.expectRevert("Invalid token ID");
        uniV3AM.getRiskFactors(address(creditorUsd), address(nonfungiblePositionManager), tokenId);
    }

    function testFuzz_Success_getRiskFactors_NotDeposited(
        uint128 liquidity,
        int24 tickCurrent,
        int24 tickLower,
        int24 tickUpper,
        RiskFactors memory riskFactors
    ) public {
        // Given: A position in a pool of two tokens with the same usd price.
        IUniswapV3PoolExtension pool = deployPoolAtPrices(tickCurrent, 1e18, 1e18);
        (tickLower, tickUpper) = givenValidTicks(tickLower, tickUpper);
        liquidity = uint128(bound(liquidity, 1, pool.maxLiquidityPerTick()));
        (uint256 tokenId,,) = addLiquidityUniV3(pool, liquidity, users.liquidityProvider, tickLower, tickUpper, false);

        // And: Both tokens and the asset module have their own risk factors.
        riskFactors = stageRiskFactors(pool, riskFactors);

        // When: The risk factors of the position are read.
        (uint16 collateralFactor, uint16 liquidationFactor) =
            uniV3AM.getRiskFactors(address(creditorUsd), address(nonfungiblePositionManager), tokenId);

        // Then: The lowest factor of both tokens is lowered with that of the asset module.
        assertRiskFactors(collateralFactor, liquidationFactor, riskFactors);
    }

    function testFuzz_Success_getRiskFactors_Deposited(
        uint128 liquidity,
        int24 tickCurrent,
        int24 tickLower,
        int24 tickUpper,
        RiskFactors memory riskFactors
    ) public {
        // Given: A position in a pool of two tokens with the same usd price.
        IUniswapV3PoolExtension pool = deployPoolAtPrices(tickCurrent, 1e18, 1e18);
        (tickLower, tickUpper) = givenValidTicks(tickLower, tickUpper);
        liquidity = uint128(bound(liquidity, 1, pool.maxLiquidityPerTick()));
        (uint256 tokenId,,) = addLiquidityUniV3(pool, liquidity, users.liquidityProvider, tickLower, tickUpper, false);

        // And: Both tokens and the asset module have their own risk factors.
        riskFactors = stageRiskFactors(pool, riskFactors);

        // And: The position is deposited.
        vm.prank(address(registry));
        uniV3AM.processDirectDeposit(address(creditorUsd), address(nonfungiblePositionManager), tokenId, 1);

        // When: The risk factors of the position are read.
        (uint16 collateralFactor, uint16 liquidationFactor) =
            uniV3AM.getRiskFactors(address(creditorUsd), address(nonfungiblePositionManager), tokenId);

        // Then: The lowest factor of both tokens is lowered with that of the asset module.
        assertRiskFactors(collateralFactor, liquidationFactor, riskFactors);
    }

    function testFuzz_Success_getRiskFactors_BurnedAfterWithdrawal(
        uint128 liquidity,
        int24 tickCurrent,
        int24 tickLower,
        int24 tickUpper,
        RiskFactors memory riskFactors
    ) public {
        // Given: A position in a pool of two tokens with the same usd price.
        IUniswapV3PoolExtension pool = deployPoolAtPrices(tickCurrent, 1e18, 1e18);
        (tickLower, tickUpper) = givenValidTicks(tickLower, tickUpper);
        liquidity = uint128(bound(liquidity, 1, pool.maxLiquidityPerTick()));
        (uint256 tokenId,,) = addLiquidityUniV3(pool, liquidity, users.liquidityProvider, tickLower, tickUpper, false);

        // And: Both tokens and the asset module have their own risk factors.
        riskFactors = stageRiskFactors(pool, riskFactors);

        // And: The position is deposited, withdrawn and burned.
        vm.startPrank(address(registry));
        uniV3AM.processDirectDeposit(address(creditorUsd), address(nonfungiblePositionManager), tokenId, 1);
        uniV3AM.processDirectWithdrawal(address(creditorUsd), address(nonfungiblePositionManager), tokenId, 1);
        vm.stopPrank();
        burnPosition(tokenId);

        // When: The risk factors of the position are read.
        (uint16 collateralFactor, uint16 liquidationFactor) =
            uniV3AM.getRiskFactors(address(creditorUsd), address(nonfungiblePositionManager), tokenId);

        // Then: The lowest factor of both tokens is lowered with that of the asset module.
        assertRiskFactors(collateralFactor, liquidationFactor, riskFactors);
    }
}
