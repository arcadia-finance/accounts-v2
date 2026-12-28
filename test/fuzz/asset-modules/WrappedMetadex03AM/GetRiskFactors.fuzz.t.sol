/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { AssetValuationLib } from "../../../../src/libraries/AssetValuationLib.sol";
import { ERC20Mock } from "../../../utils/mocks/tokens/ERC20Mock.sol";
import { FixedPointMathLib } from "../../../../lib/solmate/src/utils/FixedPointMathLib.sol";
import { WrappedMetadex03AM_Fuzz_Test } from "./_WrappedMetadex03AM.fuzz.t.sol";

/**
 * @notice Fuzz tests for the function "getRiskFactors" of contract "WrappedMetadex03AM".
 */
// forge-lint: disable-next-item(unsafe-typecast)
contract GetRiskFactors_WrappedMetadex03AM_Fuzz_Test is WrappedMetadex03AM_Fuzz_Test {
    using FixedPointMathLib for uint256;

    /* ///////////////////////////////////////////////////////////////
                              SETUP
    /////////////////////////////////////////////////////////////// */

    function setUp() public virtual override {
        WrappedMetadex03AM_Fuzz_Test.setUp();
    }

    /* ///////////////////////////////////////////////////////////////
                              TESTS
    /////////////////////////////////////////////////////////////// */

    function testFuzz_Success_getRiskFactors_ZeroValueInUsd(
        uint256 reserve0,
        uint256 reserve1,
        uint128 amount,
        uint256 fee0,
        uint256 fee1,
        RiskFactors memory riskFactors
    ) public {
        // Given: A pool of two tokens without usd value.
        asset0 = new ERC20Mock("Asset 0", "ASSET0", 18);
        asset1 = new ERC20Mock("Asset 1", "ASSET1", 18);
        addAssetToArcadia(address(asset0), 0);
        addAssetToArcadia(address(asset1), 0);
        metadex03Pool = _addPool(address(asset0), address(asset1));

        // And: A user wraps liquidity of the pool.
        reserve0 = bound(reserve0, 1, type(uint128).max);
        reserve1 = bound(reserve1, (2 * MINIMUM_LIQUIDITY) ** 2 / reserve0 + 1, type(uint128).max);
        uint256 liquidity = addLiquidityMetadex03(metadex03Pool, reserve0, reserve1, users.accountOwner);
        amount = uint128(bound(amount, 1, liquidity));
        uint256 positionId = _mintPosition(metadex03Pool, users.accountOwner, amount);

        // And: The pool accrued fees, within the uint128 of its accumulators and the position.
        fee0 = bound(fee0, 0, uint256(type(uint128).max) * amount / 1e18);
        fee0 = bound(fee0, 0, type(uint128).max);
        fee1 = bound(fee1, 0, uint256(type(uint128).max) * amount / 1e18);
        fee1 = bound(fee1, 0, type(uint128).max);
        _accrueFees(metadex03Pool, fee0, fee1);

        // And: The pool tokens and both asset modules have their own risk factors.
        riskFactors = stageRiskFactors(metadex03Pool, riskFactors);

        // When: The risk factors of the position are read.
        (uint16 collateralFactor, uint16 liquidationFactor) =
            wrappedMetadex03AM.getRiskFactors(address(creditorUsd), address(wrappedMetadex03AM), positionId);

        // Then: Both risk factors are zero.
        assertEq(collateralFactor, 0);
        assertEq(liquidationFactor, 0);
    }

    function testFuzz_Success_getRiskFactors_NonZeroValueInUsd(
        uint256 reserve0,
        uint256 reserve1,
        uint128 amount,
        uint256 fee0,
        uint256 fee1,
        RiskFactors memory riskFactors
    ) public {
        // Given: A pool of two tokens with a usd value equal to their amount.
        metadex03Pool = _addPool(address(asset0), address(asset1));

        // And: A user wraps liquidity of the pool.
        reserve0 = bound(reserve0, 1, type(uint128).max);
        reserve1 = bound(reserve1, (2 * MINIMUM_LIQUIDITY) ** 2 / reserve0 + 1, type(uint128).max);
        uint256 liquidity = addLiquidityMetadex03(metadex03Pool, reserve0, reserve1, users.accountOwner);
        amount = uint128(bound(amount, 1, liquidity));
        uint256 positionId = _mintPosition(metadex03Pool, users.accountOwner, amount);

        // And: The pool accrued fees, within the uint128 of its accumulators and the position.
        fee0 = bound(fee0, 0, uint256(type(uint128).max) * amount / 1e18);
        fee0 = bound(fee0, 0, type(uint128).max);
        fee1 = bound(fee1, 0, uint256(type(uint128).max) * amount / 1e18);
        fee1 = bound(fee1, 0, type(uint128).max);
        _accrueFees(metadex03Pool, fee0, fee1);

        // And: The pool tokens and both asset modules have their own risk factors.
        riskFactors = stageRiskFactors(metadex03Pool, riskFactors);

        // When: The risk factors of the position are read.
        (uint16 collateralFactor, uint16 liquidationFactor) =
            wrappedMetadex03AM.getRiskFactors(address(creditorUsd), address(wrappedMetadex03AM), positionId);

        // Then: The factors of the pool are the lowest of its tokens, times its own risk factor.
        uint256 collateralFactorPool = riskFactors.collateralFactor0 < riskFactors.collateralFactor1
            ? riskFactors.collateralFactor0
            : riskFactors.collateralFactor1;
        uint256 liquidationFactorPool = riskFactors.liquidationFactor0 < riskFactors.liquidationFactor1
            ? riskFactors.liquidationFactor0
            : riskFactors.liquidationFactor1;
        collateralFactorPool = collateralFactorPool.mulDivDown(riskFactors.riskFactorPool, AssetValuationLib.ONE_4);
        liquidationFactorPool = liquidationFactorPool.mulDivDown(riskFactors.riskFactorPool, AssetValuationLib.ONE_4);

        // And: Wrapped liquidity is worth two tokens per unit, the fees are worth their amount.
        uint256 valuePool = 2 * uint256(amount);
        fee0 = fee0.mulDivDown(1e18, amount).mulDivDown(amount, 1e18);
        fee1 = fee1.mulDivDown(1e18, amount).mulDivDown(amount, 1e18);
        uint256 value = valuePool + fee0 + fee1;

        // And: The factors are weighted by value and lowered with that of the asset module.
        uint256 weightedCollateralFactor =
            (valuePool
                    * collateralFactorPool
                    + fee0
                    * riskFactors.collateralFactor0
                    + fee1
                    * riskFactors.collateralFactor1) / value;
        uint256 weightedLiquidationFactor =
            (valuePool
                    * liquidationFactorPool
                    + fee0
                    * riskFactors.liquidationFactor0
                    + fee1
                    * riskFactors.liquidationFactor1) / value;
        assertEq(collateralFactor, weightedCollateralFactor.mulDivDown(riskFactors.riskFactor, AssetValuationLib.ONE_4));
        assertEq(
            liquidationFactor, weightedLiquidationFactor.mulDivDown(riskFactors.riskFactor, AssetValuationLib.ONE_4)
        );
    }
}
