/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { AssetValuationLib } from "../../../../src/libraries/AssetValuationLib.sol";
import { FixedPoint96 } from "../../../../src/asset-modules/UniswapV3/libraries/FixedPoint96.sol";
import { LiquidityAmounts } from "../../../../src/asset-modules/UniswapV3/libraries/LiquidityAmounts.sol";
import { StakedMetadex03CLAM_Fuzz_Test } from "./_StakedMetadex03CLAM.fuzz.t.sol";
import { StakedSlipstreamAM } from "../../../../src/asset-modules/Slipstream/StakedSlipstreamAM.sol";
import { TickMath } from "../../../../src/asset-modules/UniswapV3/libraries/TickMath.sol";

/**
 * @notice Fuzz tests for the function "getRiskFactors" of contract "StakedMetadex03CLAM".
 */
// forge-lint: disable-next-item(unsafe-typecast)
contract GetRiskFactors_StakedMetadex03CLAM_Fuzz_Test is StakedMetadex03CLAM_Fuzz_Test {
    /* ///////////////////////////////////////////////////////////////
                              SETUP
    /////////////////////////////////////////////////////////////// */

    function setUp() public virtual override {
        StakedMetadex03CLAM_Fuzz_Test.setUp();

        deployStakedMetadex03CLAM();
    }

    /* ///////////////////////////////////////////////////////////////
                              TESTS
    /////////////////////////////////////////////////////////////// */

    function testFuzz_Success_getRiskFactors_ZeroValueInUsd(
        StakedSlipstreamAM.PositionState memory position,
        RiskFactors memory riskFactors,
        uint256 emissions,
        int24 tick
    ) public {
        // Given: A staked position in a pool of two tokens without usd value.
        position = givenValidPosition(position, 1);
        tick = int24(bound(tick, position.tickLower, position.tickUpper - 1));
        deployAndAddGaugeAtPrices(tick, 0, 0);
        uint256 assetId = _stakePosition(position);

        // And: The position earned emissions.
        emissions = bound(emissions, 2, MAX_BASE_RATE);
        addEmissionsToGauge(address(gauge), emissions);
        vm.warp(vm.getBlockTimestamp() + 1);
        assertGt(stakedMetadex03CLAM.rewardOf(assetId), 0);

        // And: The underlying assets and the asset module have their own risk factors.
        riskFactors = stageRiskFactors(riskFactors);

        // When: The risk factors of the position are read.
        (uint16 collateralFactor, uint16 liquidationFactor) =
            stakedMetadex03CLAM.getRiskFactors(address(creditorUsd), address(stakedMetadex03CLAM), assetId);

        // Then: Both risk factors are zero.
        assertEq(collateralFactor, 0);
        assertEq(liquidationFactor, 0);
    }

    function testFuzz_Success_getRiskFactors_NonZeroValueInUsd(
        StakedSlipstreamAM.PositionState memory position,
        RiskFactors memory riskFactors,
        uint256 emissions,
        int24 tick
    ) public {
        // Given: A staked position with earned emissions, pool tokens have the same usd price.
        emissions = bound(emissions, 2, MAX_BASE_RATE);
        uint256 assetId = _initStakedPositionWithEarned(position, emissions, tick);
        assertGt(stakedMetadex03CLAM.rewardOf(assetId), 0);

        // And: The principal at the trusted price is not zero.
        (uint256 amount0, uint256 amount1) = LiquidityAmounts.getAmountsForLiquidity(
            uint160(FixedPoint96.Q96),
            TickMath.getSqrtRatioAtTick(position.tickLower),
            TickMath.getSqrtRatioAtTick(position.tickUpper),
            uint128(getActualLiquidity(position))
        );
        vm.assume(amount0 + amount1 > 0);

        // And: The underlying assets and the asset module have their own risk factors.
        riskFactors = stageRiskFactors(riskFactors);

        // When: The risk factors of the position are read.
        (uint16 collateralFactor, uint16 liquidationFactor) =
            stakedMetadex03CLAM.getRiskFactors(address(creditorUsd), address(stakedMetadex03CLAM), assetId);

        // Then: The lowest factor of both pool tokens is lowered with that of the asset module.
        uint256 lowestCollateralFactor = riskFactors.collateralFactor0 < riskFactors.collateralFactor1
            ? riskFactors.collateralFactor0
            : riskFactors.collateralFactor1;
        uint256 lowestLiquidationFactor = riskFactors.liquidationFactor0 < riskFactors.liquidationFactor1
            ? riskFactors.liquidationFactor0
            : riskFactors.liquidationFactor1;
        assertEq(collateralFactor, lowestCollateralFactor * riskFactors.riskFactor / AssetValuationLib.ONE_4);
        assertEq(liquidationFactor, lowestLiquidationFactor * riskFactors.riskFactor / AssetValuationLib.ONE_4);
    }
}
