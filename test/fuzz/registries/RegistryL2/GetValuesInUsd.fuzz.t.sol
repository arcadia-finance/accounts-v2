/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { RegistryErrors } from "../../../../src/libraries/Errors.sol";
import { RegistryL2_Fuzz_Test } from "./_RegistryL2.fuzz.t.sol";

import { AssetValuationLib, AssetValueAndRiskFactors } from "../../../../src/libraries/AssetValuationLib.sol";
import { Constants } from "../../../utils/Constants.sol";

/**
 * @notice Fuzz tests for the function "getValuesInUsd" of contract "RegistryL2".
 */
// forge-lint: disable-next-item(unsafe-typecast)
contract GetValuesInUsd_RegistryL2_Fuzz_Test is RegistryL2_Fuzz_Test {
    /* ///////////////////////////////////////////////////////////////
                              SETUP
    /////////////////////////////////////////////////////////////// */

    function setUp() public override {
        RegistryL2_Fuzz_Test.setUp();
    }

    /*//////////////////////////////////////////////////////////////
                              TESTS
    //////////////////////////////////////////////////////////////*/
    function testFuzz_Revert_getValuesInUsd_SequencerDown(
        address asset,
        uint96 assetId,
        uint256 assetAmount,
        uint64 gracePeriod,
        uint256 startedAt,
        uint32 currentTime
    ) public {
        // Given: A random time.
        vm.warp(currentTime);

        // And: Sequencer is down.
        sequencerUptimeOracle.setLatestRoundData(1, startedAt);

        // And: A random gracePeriod.
        vm.prank(users.riskManager);
        registry.setRiskParameters(address(creditorUsd), 0, gracePeriod, type(uint64).max);

        address[] memory assetAddresses = new address[](1);
        assetAddresses[0] = asset;
        uint256[] memory assetIds = new uint256[](1);
        assetIds[0] = assetId;
        uint256[] memory assetAmounts = new uint256[](1);
        assetAmounts[0] = assetAmount;

        vm.expectRevert(RegistryErrors.SequencerDown.selector);
        registry.getValuesInUsd(address(creditorUsd), assetAddresses, assetIds, assetAmounts);
    }

    function testFuzz_Revert_getValuesInUsd_GracePeriodNotPassed(
        address asset,
        uint96 assetId,
        uint256 assetAmount,
        uint64 gracePeriod,
        uint32 startedAt,
        uint32 currentTime
    ) public {
        // Given: A random time.
        vm.warp(currentTime);

        // And: Sequencer is online.
        startedAt = uint32(bound(startedAt, 0, currentTime));
        sequencerUptimeOracle.setLatestRoundData(0, startedAt);

        // And: Grace period did not pass.
        gracePeriod = uint64(bound(gracePeriod, uint256(currentTime) - startedAt + 1, type(uint64).max));
        vm.prank(users.riskManager);
        registry.setRiskParameters(address(creditorUsd), 0, gracePeriod, type(uint64).max);

        address[] memory assetAddresses = new address[](1);
        assetAddresses[0] = asset;
        uint256[] memory assetIds = new uint256[](1);
        assetIds[0] = assetId;
        uint256[] memory assetAmounts = new uint256[](1);
        assetAmounts[0] = assetAmount;

        vm.expectRevert(RegistryErrors.SequencerDown.selector);
        registry.getValuesInUsd(address(creditorUsd), assetAddresses, assetIds, assetAmounts);
    }

    function testFuzz_Revert_getValuesInUsd_UnknownAsset(address asset, uint96 assetId, uint256 assetAmount) public {
        vm.assume(asset != address(mockERC20.stable1));
        vm.assume(asset != address(mockERC20.stable2));
        vm.assume(asset != address(mockERC20.token1));
        vm.assume(asset != address(mockERC20.token2));
        vm.assume(asset != address(mockERC721.nft1));
        vm.assume(asset != address(mockERC1155.sft1));

        address[] memory assetAddresses = new address[](1);
        assetAddresses[0] = asset;
        uint256[] memory assetIds = new uint256[](1);
        assetIds[0] = assetId;
        uint256[] memory assetAmounts = new uint256[](1);
        assetAmounts[0] = assetAmount;

        vm.expectRevert(bytes(""));
        registry.getValuesInUsd(address(creditorUsd), assetAddresses, assetIds, assetAmounts);
    }

    function testFuzz_Success_getValuesInUsd(
        address asset,
        uint96 assetId,
        uint256 assetAmount,
        uint64 assetUnit,
        uint256 usdValue,
        uint112 maxExposure,
        uint16 collateralFactor,
        uint16 liquidationFactor,
        uint32 gracePeriod,
        uint32 startedAt,
        uint32 currentTime
    ) public {
        // Given: startedAt does not underflow.
        currentTime = uint32(bound(currentTime, 1, type(uint32).max));
        vm.warp(currentTime);

        // Given: sequencer is back online.
        startedAt = uint32(bound(startedAt, 0, currentTime - 1));
        sequencerUptimeOracle.setLatestRoundData(0, startedAt);

        // And: Grace period did pass.
        gracePeriod = uint32(bound(gracePeriod, 0, currentTime - startedAt - 1));
        vm.prank(creditorUsd.riskManager());
        registry.setRiskParameters(address(creditorUsd), 0, gracePeriod, type(uint64).max);

        collateralFactor = uint16(bound(collateralFactor, 0, AssetValuationLib.ONE_4));
        liquidationFactor = uint16(bound(liquidationFactor, collateralFactor, AssetValuationLib.ONE_4));

        registry.setAssetModule(asset, address(primaryAM));

        // And: The asset price does not overflow.
        assetUnit = uint64(bound(assetUnit, 1, type(uint64).max));
        usdValue = bound(usdValue, 0, type(uint256).max / 1e18);
        assetAmount = bound(assetAmount, 0, usdValue == 0 ? type(uint256).max : type(uint256).max / usdValue);
        setPrimaryAMOracle(asset, assetId, assetUnit, usdValue);

        vm.prank(users.riskManager);
        registry.setRiskParametersOfPrimaryAsset(
            address(creditorUsd), asset, assetId, maxExposure, collateralFactor, liquidationFactor
        );

        AssetValueAndRiskFactors[] memory valuesAndRiskFactors;
        {
            address[] memory assetAddresses = new address[](1);
            assetAddresses[0] = asset;
            uint256[] memory assetIds = new uint256[](1);
            assetIds[0] = assetId;
            uint256[] memory assetAmounts = new uint256[](1);
            assetAmounts[0] = assetAmount;

            valuesAndRiskFactors = registry.getValuesInUsd(address(creditorUsd), assetAddresses, assetIds, assetAmounts);
        }

        assertEq(valuesAndRiskFactors[0].assetValue, assetAmount * usdValue / assetUnit);
        assertEq(valuesAndRiskFactors[0].collateralFactor, collateralFactor);
        assertEq(valuesAndRiskFactors[0].liquidationFactor, liquidationFactor);
    }

    function testFuzz_Success_getValuesInUsd_GracePeriodExactlyPassed(
        uint32 currentTime,
        uint32 startedAt,
        uint256 rateToken1ToUsd,
        uint112 amountToken1
    ) public {
        // Given: oracle staleness-check does not underflow.
        currentTime = uint32(bound(currentTime, 2 days, type(uint32).max));
        vm.warp(currentTime);

        // And: Sequencer is online.
        startedAt = uint32(bound(startedAt, 0, currentTime));
        sequencerUptimeOracle.setLatestRoundData(0, startedAt);

        // And: Sequencer is back online for exactly the grace period.
        vm.prank(users.riskManager);
        registry.setRiskParameters(address(creditorUsd), 0, currentTime - startedAt, type(uint64).max);

        // And: The usd value of the asset does not overflow.
        rateToken1ToUsd = bound(rateToken1ToUsd, 0, type(uint256).max / Constants.WAD / type(uint112).max);
        vm.prank(users.transmitter);
        mockOracles.token1ToUsd.transmit(int256(rateToken1ToUsd));

        address[] memory assetAddresses = new address[](1);
        assetAddresses[0] = address(mockERC20.token1);

        uint256[] memory assetIds = new uint256[](1);

        uint256[] memory assetAmounts = new uint256[](1);
        assetAmounts[0] = amountToken1;

        AssetValueAndRiskFactors[] memory valuesAndRiskFactors =
            registry.getValuesInUsd(address(creditorUsd), assetAddresses, assetIds, assetAmounts);

        uint256 token1ValueInUsd = convertAssetToUsd(Constants.TOKEN_DECIMALS, amountToken1, oracleToken1ToUsdArr);
        assertEq(valuesAndRiskFactors[0].assetValue, token1ValueInUsd);
    }

    function testFuzz_Success_getValuesInUsd_SequencerOracleReverts(
        uint32 currentTime,
        uint64 gracePeriod,
        uint256 rateToken1ToUsd,
        uint112 amountToken1
    ) public {
        // Given: oracle staleness-check does not underflow.
        currentTime = uint32(bound(currentTime, 2 days, type(uint32).max));
        vm.warp(currentTime);

        // And: sequencer oracle will revert.
        sequencerUptimeOracle.setRevertsFlag(true);

        // And: a random gracePeriod.
        vm.prank(users.riskManager);
        registry.setRiskParameters(address(creditorUsd), 0, gracePeriod, type(uint64).max);

        // And: The usd value of the asset does not overflow.
        rateToken1ToUsd = bound(rateToken1ToUsd, 0, type(uint256).max / Constants.WAD / type(uint112).max);
        vm.prank(users.transmitter);
        mockOracles.token1ToUsd.transmit(int256(rateToken1ToUsd));

        address[] memory assetAddresses = new address[](1);
        assetAddresses[0] = address(mockERC20.token1);

        uint256[] memory assetIds = new uint256[](1);

        uint256[] memory assetAmounts = new uint256[](1);
        assetAmounts[0] = amountToken1;

        AssetValueAndRiskFactors[] memory valuesAndRiskFactors =
            registry.getValuesInUsd(address(creditorUsd), assetAddresses, assetIds, assetAmounts);

        uint256 token1ValueInUsd = convertAssetToUsd(Constants.TOKEN_DECIMALS, amountToken1, oracleToken1ToUsdArr);
        assertEq(valuesAndRiskFactors[0].assetValue, token1ValueInUsd);
    }

    function testFuzz_Success_getValuesInUsd_BelowMinUsdValue(
        address asset,
        uint96 assetId,
        uint256 assetAmount,
        uint64 assetUnit,
        uint256 usdValue,
        uint128 minUsdValue,
        uint112 maxExposure,
        uint16 collateralFactor,
        uint16 liquidationFactor
    ) public {
        collateralFactor = uint16(bound(collateralFactor, 0, AssetValuationLib.ONE_4));
        liquidationFactor = uint16(bound(liquidationFactor, collateralFactor, AssetValuationLib.ONE_4));

        registry.setAssetModule(asset, address(primaryAM));

        // And: The asset price does not overflow and its value stays below "minUsdValue".
        assetUnit = uint64(bound(assetUnit, 1, type(uint64).max));
        usdValue = bound(usdValue, 0, type(uint256).max / 1e18);
        assetAmount = bound(
            assetAmount, 0, usdValue == 0 ? type(uint256).max : (type(uint128).max - 1) * uint256(assetUnit) / usdValue
        );
        uint256 assetValue = assetAmount * usdValue / assetUnit;
        minUsdValue = uint128(bound(minUsdValue, assetValue + 1, type(uint128).max));
        setPrimaryAMOracle(asset, assetId, assetUnit, usdValue);

        vm.startPrank(users.riskManager);
        registry.setRiskParametersOfPrimaryAsset(
            address(creditorUsd), asset, assetId, maxExposure, collateralFactor, liquidationFactor
        );
        registry.setRiskParameters(address(creditorUsd), minUsdValue, 0, type(uint64).max);
        vm.stopPrank();

        address[] memory assetAddresses = new address[](1);
        assetAddresses[0] = asset;
        uint256[] memory assetIds = new uint256[](1);
        assetIds[0] = assetId;
        uint256[] memory assetAmounts = new uint256[](1);
        assetAmounts[0] = assetAmount;

        AssetValueAndRiskFactors[] memory valuesAndRiskFactors =
            registry.getValuesInUsd(address(creditorUsd), assetAddresses, assetIds, assetAmounts);

        assertEq(valuesAndRiskFactors[0].assetValue, 0);
        assertEq(valuesAndRiskFactors[0].collateralFactor, collateralFactor);
        assertEq(valuesAndRiskFactors[0].liquidationFactor, liquidationFactor);
    }

    function testFuzz_Success_getValuesInUsd_AboveMinUsdValue(
        address asset,
        uint96 assetId,
        uint256 assetValue,
        uint128 minUsdValue
    ) public {
        // Given: An asset for which the amount is equal to the value in USD.
        registry.setAssetModule(asset, address(primaryAM));
        setPrimaryAMOracle(asset, assetId, 1, 1);

        // And: The value of the asset is above "minUsdValue".
        minUsdValue = uint128(bound(minUsdValue, 1, type(uint128).max));
        assetValue = bound(assetValue, uint256(minUsdValue) + 1, type(uint256).max);
        vm.prank(users.riskManager);
        registry.setRiskParameters(address(creditorUsd), minUsdValue, 0, type(uint64).max);

        address[] memory assetAddresses = new address[](1);
        assetAddresses[0] = asset;
        uint256[] memory assetIds = new uint256[](1);
        assetIds[0] = assetId;
        uint256[] memory assetAmounts = new uint256[](1);
        assetAmounts[0] = assetValue;

        AssetValueAndRiskFactors[] memory valuesAndRiskFactors =
            registry.getValuesInUsd(address(creditorUsd), assetAddresses, assetIds, assetAmounts);

        assertEq(valuesAndRiskFactors[0].assetValue, assetValue - minUsdValue);
    }

    function testFuzz_Success_getValuesInUsd_EqualToMinUsdValue(
        address asset,
        uint96 assetId,
        uint256 assetAmount,
        uint64 assetUnit,
        uint256 usdValue
    ) public {
        registry.setAssetModule(asset, address(primaryAM));

        // Given: The value of the asset is non-zero and fits in "minUsdValue".
        assetUnit = uint64(bound(assetUnit, 1, type(uint64).max));
        usdValue = bound(usdValue, 1, uint256(type(uint128).max) * assetUnit);
        assetAmount =
            bound(assetAmount, (assetUnit - 1) / usdValue + 1, uint256(type(uint128).max) * assetUnit / usdValue);
        setPrimaryAMOracle(asset, assetId, assetUnit, usdValue);

        // And: "minUsdValue" is equal to the value of the asset.
        uint256 assetValue = assetAmount * usdValue / assetUnit;
        vm.prank(users.riskManager);
        registry.setRiskParameters(address(creditorUsd), uint128(assetValue), 0, type(uint64).max);

        address[] memory assetAddresses = new address[](1);
        assetAddresses[0] = asset;
        uint256[] memory assetIds = new uint256[](1);
        assetIds[0] = assetId;
        uint256[] memory assetAmounts = new uint256[](1);
        assetAmounts[0] = assetAmount;

        AssetValueAndRiskFactors[] memory valuesAndRiskFactors =
            registry.getValuesInUsd(address(creditorUsd), assetAddresses, assetIds, assetAmounts);

        assertEq(valuesAndRiskFactors[0].assetValue, 0);
    }

    function testFuzz_Success_getValuesInUsd_MultipleAssets(
        address asset,
        uint96 assetId,
        uint256[3] memory assetValues,
        uint128 minUsdValue
    ) public {
        registry.setAssetModule(asset, address(primaryAM));

        // Given: The value of an asset is equal to its amount.
        setPrimaryAMOracle(asset, assetId, 1e18, 1e18);

        // And: The value of the first and last asset is at least "minUsdValue", that of the second at most.
        assetValues[0] = bound(assetValues[0], minUsdValue, type(uint128).max);
        assetValues[1] = bound(assetValues[1], 0, minUsdValue);
        assetValues[2] = bound(assetValues[2], minUsdValue, type(uint128).max);

        vm.prank(users.riskManager);
        registry.setRiskParameters(address(creditorUsd), minUsdValue, 0, type(uint64).max);

        address[] memory assetAddresses = new address[](3);
        uint256[] memory assetIds = new uint256[](3);
        uint256[] memory assetAmounts = new uint256[](3);
        for (uint256 i; i < 3; ++i) {
            assetAddresses[i] = asset;
            assetIds[i] = assetId;
            assetAmounts[i] = assetValues[i];
        }

        AssetValueAndRiskFactors[] memory valuesAndRiskFactors =
            registry.getValuesInUsd(address(creditorUsd), assetAddresses, assetIds, assetAmounts);

        assertEq(valuesAndRiskFactors[0].assetValue, assetValues[0] - minUsdValue);
        assertEq(valuesAndRiskFactors[1].assetValue, 0);
        assertEq(valuesAndRiskFactors[2].assetValue, assetValues[2] - minUsdValue);
    }
}
