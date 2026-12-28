/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { AssetValuationLib } from "../../../../src/libraries/AssetValuationLib.sol";
import { UniswapV4HooksRegistry_Fuzz_Test } from "./_UniswapV4HooksRegistry.fuzz.t.sol";

/**
 * @notice Fuzz tests for the function "getRiskFactors" of contract "UniswapV4HooksRegistry".
 */
// forge-lint: disable-next-item(unsafe-typecast)
contract GetRiskFactors_UniswapV4HooksRegistry_Fuzz_Test is UniswapV4HooksRegistry_Fuzz_Test {
    /* ///////////////////////////////////////////////////////////////
                              SETUP
    /////////////////////////////////////////////////////////////// */

    function setUp() public override {
        UniswapV4HooksRegistry_Fuzz_Test.setUp();
    }

    /*//////////////////////////////////////////////////////////////
                              TESTS
    //////////////////////////////////////////////////////////////*/

    function testFuzz_Revert_getRiskFactors_NoAssetModule(
        uint96 tokenId,
        int24 tickLower,
        int24 tickUpper,
        uint128 liquidity,
        address hooks,
        uint8 flags,
        address creditor
    ) public {
        // Given: A position in a pool whose hooks have a remove flag and no asset module.
        setPositionWithoutAssetModule(tokenId, tickLower, tickUpper, liquidity, hooks, flags);

        // When: The call is forwarded to the asset module of the position.
        // Then: It reverts, there is no asset module to forward to.
        vm.expectRevert(bytes(""));
        v4HooksRegistry.getRiskFactors(creditor, address(positionManagerV4), tokenId);
    }

    function testFuzz_Revert_getRiskFactors_UnknownId(address creditor, address asset, uint96 tokenId) public {
        // Given: No position is minted.

        // When: The risk factors of the position are read.
        // Then: It reverts, there is no asset module to forward to.
        vm.expectRevert(bytes(""));
        v4HooksRegistry.getRiskFactors(creditor, asset, tokenId);
    }

    function testFuzz_Success_getRiskFactors_SpecificV4AM(
        int24 tickLower,
        int24 tickUpper,
        uint128 liquidity,
        address hooks,
        uint8 flags,
        address creditor,
        uint96 tokenId,
        uint16 collateralFactor,
        uint16 liquidationFactor
    ) public {
        // Given: A position in a pool whose hooks have a remove flag and their own asset module.
        hooks = setPositionWithoutAssetModule(tokenId, tickLower, tickUpper, liquidity, hooks, flags);
        address assetModule = makeAddr("assetModule");
        v4HooksRegistry.setHooksToAssetModule(hooks, assetModule);

        // And: The asset module has risk factors for the creditor and the position.
        vm.mockCall(
            assetModule,
            abi.encodeWithSignature(
                "getRiskFactors(address,address,uint256)", creditor, address(positionManagerV4), tokenId
            ),
            abi.encode(collateralFactor, liquidationFactor)
        );

        // When: The risk factors of the position are read.
        (uint16 collateralFactor_, uint16 liquidationFactor_) =
            v4HooksRegistry.getRiskFactors(creditor, address(positionManagerV4), tokenId);

        // Then: The risk factors of the asset module of the hooks are returned.
        assertEq(collateralFactor_, collateralFactor);
        assertEq(liquidationFactor_, liquidationFactor);
    }

    function testFuzz_Success_getRiskFactors_DefaultV4AM(
        uint96 tokenId,
        int24 tickLower,
        int24 tickUpper,
        uint16 riskFactor,
        uint16 collateralFactor0,
        uint16 collateralFactor1,
        uint16 liquidationFactor0,
        uint16 liquidationFactor1
    ) public {
        // Given: A position in a pool of two allowed tokens whose hooks have no remove flag.
        (tickLower, tickUpper) = givenValidTicks(tickLower, tickUpper);
        positionManagerV4.setPosition(users.owner, stablePoolKey, tickLower, tickUpper, tokenId);

        // And: Both tokens and the default asset module have their own risk factors.
        liquidationFactor0 = uint16(bound(liquidationFactor0, 0, AssetValuationLib.ONE_4));
        liquidationFactor1 = uint16(bound(liquidationFactor1, 0, AssetValuationLib.ONE_4));
        collateralFactor0 = uint16(bound(collateralFactor0, 0, liquidationFactor0));
        collateralFactor1 = uint16(bound(collateralFactor1, 0, liquidationFactor1));
        riskFactor = uint16(bound(riskFactor, 0, AssetValuationLib.ONE_4));
        vm.startPrank(users.riskManager);
        registry.setRiskParametersOfPrimaryAsset(
            address(creditorUsd),
            address(mockERC20.stable1),
            0,
            type(uint112).max,
            collateralFactor0,
            liquidationFactor0
        );
        registry.setRiskParametersOfPrimaryAsset(
            address(creditorUsd),
            address(mockERC20.stable2),
            0,
            type(uint112).max,
            collateralFactor1,
            liquidationFactor1
        );
        v4HooksRegistry.setRiskParametersOfDerivedAM(
            address(creditorUsd), address(uniswapV4AM), type(uint112).max, riskFactor
        );
        vm.stopPrank();

        // When: The risk factors of the position are read.
        (uint16 collateralFactor, uint16 liquidationFactor) =
            v4HooksRegistry.getRiskFactors(address(creditorUsd), address(positionManagerV4), tokenId);

        // Then: The lowest factor of both tokens is lowered with that of the asset module.
        uint256 lowestCollateralFactor = collateralFactor0 < collateralFactor1 ? collateralFactor0 : collateralFactor1;
        uint256 lowestLiquidationFactor =
            liquidationFactor0 < liquidationFactor1 ? liquidationFactor0 : liquidationFactor1;
        assertEq(collateralFactor, lowestCollateralFactor * riskFactor / AssetValuationLib.ONE_4);
        assertEq(liquidationFactor, lowestLiquidationFactor * riskFactor / AssetValuationLib.ONE_4);
    }
}
