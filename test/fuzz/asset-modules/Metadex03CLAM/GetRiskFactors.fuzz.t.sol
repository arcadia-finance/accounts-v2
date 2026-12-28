/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { AssetValuationLib } from "../../../../src/libraries/AssetValuationLib.sol";
import { ICLPoolExtension } from "../../../utils/fixtures/slipstream/extensions/interfaces/ICLPoolExtension.sol";
import { Metadex03CLAM_Fuzz_Test } from "./_Metadex03CLAM.fuzz.t.sol";

/**
 * @notice Fuzz tests for the function "getRiskFactors" of contract "Metadex03CLAM".
 */
// forge-lint: disable-next-item(unsafe-typecast)
contract GetRiskFactors_Metadex03CLAM_Fuzz_Test is Metadex03CLAM_Fuzz_Test {
    /* ///////////////////////////////////////////////////////////////
                              SETUP
    /////////////////////////////////////////////////////////////// */

    function setUp() public override {
        Metadex03CLAM_Fuzz_Test.setUp();

        deployMetadex03CLAM(address(metadex03PositionManager));
    }

    /*//////////////////////////////////////////////////////////////
                              TESTS
    //////////////////////////////////////////////////////////////*/

    function testFuzz_Revert_getRiskFactors_UnknownId(uint96 tokenId) public {
        // Given: No position is minted.

        // When: The risk factors of the position are read.
        // Then: It reverts in the position manager.
        vm.expectRevert(bytes("ID"));
        metadex03CLAM.getRiskFactors(address(creditorUsd), address(metadex03PositionManager), tokenId);
    }

    function testFuzz_Success_getRiskFactors_NotDeposited(
        uint128 liquidity,
        int24 tickCurrent,
        int24 tickLower,
        int24 tickUpper,
        RiskFactors memory riskFactors
    ) public {
        // Given: A position in a pool of two tokens with the same usd price.
        ICLPoolExtension pool = deployPoolAtPrices(tickCurrent, 1e18, 1e18);
        (tickLower, tickUpper) = givenValidTicks(tickLower, tickUpper);
        liquidity = uint128(bound(liquidity, 1, pool.maxLiquidityPerTick()));
        (uint256 tokenId,,) =
            addLiquidityMetadex03CL(pool, liquidity, users.liquidityProvider, tickLower, tickUpper, false);

        // And: Both tokens and the asset module have their own risk factors.
        riskFactors = stageRiskFactors(pool, riskFactors);

        // When: The risk factors of the position are read.
        (uint16 collateralFactor, uint16 liquidationFactor) =
            metadex03CLAM.getRiskFactors(address(creditorUsd), address(metadex03PositionManager), tokenId);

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
        ICLPoolExtension pool = deployPoolAtPrices(tickCurrent, 1e18, 1e18);
        (tickLower, tickUpper) = givenValidTicks(tickLower, tickUpper);
        liquidity = uint128(bound(liquidity, 1, pool.maxLiquidityPerTick()));
        (uint256 tokenId,,) =
            addLiquidityMetadex03CL(pool, liquidity, users.liquidityProvider, tickLower, tickUpper, false);

        // And: Both tokens and the asset module have their own risk factors.
        riskFactors = stageRiskFactors(pool, riskFactors);

        // And: The position is deposited.
        vm.prank(address(registry));
        metadex03CLAM.processDirectDeposit(address(creditorUsd), address(metadex03PositionManager), tokenId, 1);

        // When: The risk factors of the position are read.
        (uint16 collateralFactor, uint16 liquidationFactor) =
            metadex03CLAM.getRiskFactors(address(creditorUsd), address(metadex03PositionManager), tokenId);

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
        ICLPoolExtension pool = deployPoolAtPrices(tickCurrent, 1e18, 1e18);
        (tickLower, tickUpper) = givenValidTicks(tickLower, tickUpper);
        liquidity = uint128(bound(liquidity, 1, pool.maxLiquidityPerTick()));
        (uint256 tokenId,,) =
            addLiquidityMetadex03CL(pool, liquidity, users.liquidityProvider, tickLower, tickUpper, false);

        // And: Both tokens and the asset module have their own risk factors.
        riskFactors = stageRiskFactors(pool, riskFactors);

        // And: The position is deposited, withdrawn and burned.
        vm.startPrank(address(registry));
        metadex03CLAM.processDirectDeposit(address(creditorUsd), address(metadex03PositionManager), tokenId, 1);
        metadex03CLAM.processDirectWithdrawal(address(creditorUsd), address(metadex03PositionManager), tokenId, 1);
        vm.stopPrank();
        burnPosition(tokenId);

        // When: The risk factors of the position are read.
        (uint16 collateralFactor, uint16 liquidationFactor) =
            metadex03CLAM.getRiskFactors(address(creditorUsd), address(metadex03PositionManager), tokenId);

        // Then: The lowest factor of both tokens is lowered with that of the asset module.
        assertRiskFactors(collateralFactor, liquidationFactor, riskFactors);
    }
}
