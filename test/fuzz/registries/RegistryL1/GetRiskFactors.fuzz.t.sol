/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { RegistryL1_Fuzz_Test } from "./_RegistryL1.fuzz.t.sol";

import { AssetValuationLib } from "../../../../src/libraries/AssetValuationLib.sol";
import { Utils } from "../../../utils/Utils.sol";

/**
 * @notice Fuzz tests for the function "getRiskFactors" of contract "RegistryL1".
 */
// forge-lint: disable-next-item(unsafe-typecast)
contract GetRiskFactors_RegistryL1_Fuzz_Test is RegistryL1_Fuzz_Test {
    /* ///////////////////////////////////////////////////////////////
                              SETUP
    /////////////////////////////////////////////////////////////// */

    function setUp() public override {
        RegistryL1_Fuzz_Test.setUp();
    }

    /*//////////////////////////////////////////////////////////////
                              TESTS
    //////////////////////////////////////////////////////////////*/

    function testFuzz_Revert_getRiskFactors_UnknownAsset(address creditor, address asset, uint256 assetId) public {
        vm.assume(!registry_.inRegistry(asset));

        address[] memory assetAddresses = new address[](1);
        assetAddresses[0] = asset;
        uint256[] memory assetIds = new uint256[](1);
        assetIds[0] = assetId;

        vm.expectRevert(bytes(""));
        registry_.getRiskFactors(creditor, assetAddresses, assetIds);
    }

    function testFuzz_Success_getRiskFactors(
        address creditor,
        address[2] memory assets,
        uint256[2] memory assetIds,
        uint16[2] memory collateralFactors,
        uint16[2] memory liquidationFactors
    ) public {
        // Given: assets are unique.
        vm.assume(assets[0] != assets[1]);

        // And: id's are smaller or equal to type(uint96).max.
        assetIds[0] = bound(assetIds[0], 0, type(uint96).max);
        assetIds[1] = bound(assetIds[1], 0, type(uint96).max);

        // And: Risk factors are below max risk factor.
        collateralFactors[0] = uint16(bound(collateralFactors[0], 0, AssetValuationLib.ONE_4));
        collateralFactors[1] = uint16(bound(collateralFactors[1], 0, AssetValuationLib.ONE_4));
        liquidationFactors[0] = uint16(bound(liquidationFactors[0], collateralFactors[0], AssetValuationLib.ONE_4));
        liquidationFactors[1] = uint16(bound(liquidationFactors[1], collateralFactors[1], AssetValuationLib.ONE_4));

        // And: Underlying assets are in primaryAM.
        registry_.setAssetModule(assets[0], address(primaryAM));
        registry_.setAssetModule(assets[1], address(primaryAM));
        vm.startPrank(address(registry_));
        primaryAM.setRiskParameters(creditor, assets[0], assetIds[0], 0, collateralFactors[0], liquidationFactors[0]);
        primaryAM.setRiskParameters(creditor, assets[1], assetIds[1], 0, collateralFactors[1], liquidationFactors[1]);
        vm.stopPrank();

        // When: "getRiskFactors" is called.
        (uint16[] memory actualCollateralFactors, uint16[] memory actualLiquidationFactors) = registry_.getRiskFactors(
            creditor, Utils.castArrayStaticToDynamic(assets), Utils.castArrayStaticToDynamic(assetIds)
        );

        // Then: Transaction returns correct risk factors.
        assertEq(actualCollateralFactors[0], collateralFactors[0]);
        assertEq(actualCollateralFactors[1], collateralFactors[1]);

        assertEq(actualLiquidationFactors[0], liquidationFactors[0]);
        assertEq(actualLiquidationFactors[1], liquidationFactors[1]);
    }
}
