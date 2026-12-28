/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { RegistryErrors } from "../../../../src/libraries/Errors.sol";
import { RegistryL2_Fuzz_Test } from "./_RegistryL2.fuzz.t.sol";

import { Constants } from "../../../utils/Constants.sol";
import { AssetValuationLib } from "../../../../src/libraries/AssetValuationLib.sol";

/**
 * @notice Fuzz tests for the function "getCollateralValue" of contract "RegistryL2".
 */
// forge-lint: disable-next-item(unsafe-typecast)
contract GetCollateralValue_RegistryL2_Fuzz_Test is RegistryL2_Fuzz_Test {
    /* ///////////////////////////////////////////////////////////////
                              SETUP
    /////////////////////////////////////////////////////////////// */

    function setUp() public override {
        RegistryL2_Fuzz_Test.setUp();
    }

    /*//////////////////////////////////////////////////////////////
                              TESTS
    //////////////////////////////////////////////////////////////*/
    function testFuzz_Revert_getCollateralValue_SequencerDown(
        address numeraire,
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
        vm.prank(creditorUsd.riskManager());
        registry.setRiskParameters(address(creditorUsd), 0, gracePeriod, type(uint64).max);

        address[] memory assetAddresses = new address[](1);
        assetAddresses[0] = asset;
        uint256[] memory assetIds = new uint256[](1);
        assetIds[0] = assetId;
        uint256[] memory assetAmounts = new uint256[](1);
        assetAmounts[0] = assetAmount;

        vm.expectRevert(RegistryErrors.SequencerDown.selector);
        registry.getCollateralValue(numeraire, address(creditorUsd), assetAddresses, assetIds, assetAmounts);
    }

    function testFuzz_Revert_getCollateralValue_GracePeriodNotPassed(
        address numeraire,
        address asset,
        uint96 assetId,
        uint256 assetAmount,
        uint32 gracePeriod,
        uint32 startedAt,
        uint32 currentTime
    ) public {
        // Given: A random time.
        currentTime = uint32(bound(currentTime, 0, type(uint32).max - 1));
        vm.warp(currentTime);

        // And: Sequencer is online.
        startedAt = uint32(bound(startedAt, 0, currentTime));
        sequencerUptimeOracle.setLatestRoundData(0, startedAt);

        // And: Grace period did not pass.
        gracePeriod = uint32(bound(gracePeriod, currentTime - startedAt + 1, type(uint32).max));
        vm.prank(creditorUsd.riskManager());
        registry.setRiskParameters(address(creditorUsd), 0, gracePeriod, type(uint64).max);

        address[] memory assetAddresses = new address[](1);
        assetAddresses[0] = asset;
        uint256[] memory assetIds = new uint256[](1);
        assetIds[0] = assetId;
        uint256[] memory assetAmounts = new uint256[](1);
        assetAmounts[0] = assetAmount;

        vm.expectRevert(RegistryErrors.SequencerDown.selector);
        registry.getCollateralValue(numeraire, address(creditorUsd), assetAddresses, assetIds, assetAmounts);
    }

    function testFuzz_Revert_getCollateralValue_UnknownAsset(address asset, uint96 assetId, uint256 assetAmount)
        public
    {
        // Given: An asset that is not in the Registry.
        vm.assume(!registry.inRegistry(asset));

        address[] memory assetAddresses = new address[](1);
        assetAddresses[0] = asset;
        uint256[] memory assetIds = new uint256[](1);
        assetIds[0] = assetId;
        uint256[] memory assetAmounts = new uint256[](1);
        assetAmounts[0] = assetAmount;

        // When: The value is requested.
        // Then: It reverts.
        vm.expectRevert(bytes(""));
        registry.getCollateralValue(address(0), address(creditorUsd), assetAddresses, assetIds, assetAmounts);
    }

    function testFuzz_Revert_getCollateralValue_NumeraireWithRateZero(uint112 amountStable1) public {
        // Given: The rate of the numeraire is zero.
        vm.prank(users.transmitter);
        mockOracles.token1ToUsd.transmit(0);

        address[] memory assetAddresses = new address[](1);
        assetAddresses[0] = address(mockERC20.stable1);
        uint256[] memory assetIds = new uint256[](1);
        uint256[] memory assetAmounts = new uint256[](1);
        assetAmounts[0] = amountStable1;

        // When: The value is requested.
        // Then: It reverts.
        vm.expectRevert(bytes(""));
        registry.getCollateralValue(
            address(mockERC20.token1), address(creditorUsd), assetAddresses, assetIds, assetAmounts
        );
    }

    function testFuzz_Revert_getCollateralValue_OverflowInNumeraire(
        address asset,
        uint96 assetId,
        uint256 assetValue,
        uint16 factor
    ) public {
        vm.assume(asset != address(mockERC20.token1));

        // Given: An asset for which the amount is equal to the value in USD.
        registry.setAssetModule(asset, address(primaryAM));
        setPrimaryAMOracle(asset, assetId, 1, 1);

        // And: The collateral factor is not zero.
        factor = uint16(bound(factor, 1, AssetValuationLib.ONE_4));
        vm.prank(users.riskManager);
        registry.setRiskParametersOfPrimaryAsset(
            address(creditorUsd), asset, assetId, 0, factor, uint16(AssetValuationLib.ONE_4)
        );

        // And: The collateral value fits in USD but not in the numeraire.
        assetValue = bound(
            assetValue,
            ((type(uint256).max / 1e18 + 1) * AssetValuationLib.ONE_4 - 1) / factor + 1,
            type(uint256).max / factor
        );

        address[] memory assetAddresses = new address[](1);
        assetAddresses[0] = asset;
        uint256[] memory assetIds = new uint256[](1);
        assetIds[0] = assetId;
        uint256[] memory assetAmounts = new uint256[](1);
        assetAmounts[0] = assetValue;

        // When: The value is requested.
        // Then: It reverts.
        vm.expectRevert(bytes(""));
        registry.getCollateralValue(
            address(mockERC20.token1), address(creditorUsd), assetAddresses, assetIds, assetAmounts
        );
    }

    function testFuzz_Revert_getCollateralValue_UnknownNumeraire(address numeraire) public {
        vm.assume(numeraire != address(0));
        vm.assume(!registry.inRegistry(numeraire));

        address[] memory assetAddresses = new address[](2);
        assetAddresses[0] = address(mockERC20.stable2);
        assetAddresses[1] = address(mockERC721.nft1);

        uint256[] memory assetIds = new uint256[](2);
        assetIds[0] = 0;
        assetIds[1] = 0;

        uint256[] memory assetAmounts = new uint256[](2);
        assetAmounts[0] = 10;
        assetAmounts[1] = 10;

        vm.expectRevert(bytes(""));
        registry.getCollateralValue(numeraire, address(creditorUsd), assetAddresses, assetIds, assetAmounts);
    }

    function testFuzz_Success_getCollateralValue(
        int64 rateToken1ToUsd,
        uint64 amountToken1,
        uint16 collateralFactor_,
        uint32 gracePeriod,
        uint32 startedAt,
        uint32 currentTime
    ) public {
        // Given: startedAt does not underflow.
        // And: oracle staleness-check does not underflow.
        currentTime = uint32(bound(currentTime, 2 days, type(uint32).max));
        vm.warp(currentTime);

        // And: Sequencer is online.
        startedAt = uint32(bound(startedAt, 0, currentTime));
        sequencerUptimeOracle.setLatestRoundData(0, startedAt);

        // And: Grace period did pass.
        gracePeriod = uint32(bound(gracePeriod, 0, currentTime - startedAt));
        vm.prank(creditorUsd.riskManager());
        registry.setRiskParameters(address(creditorUsd), 0, gracePeriod, type(uint64).max);

        collateralFactor_ = uint16(bound(collateralFactor_, 0, AssetValuationLib.ONE_4));
        rateToken1ToUsd = int64(bound(rateToken1ToUsd, 1, type(int64).max));

        vm.prank(users.transmitter);
        mockOracles.token1ToUsd.transmit(rateToken1ToUsd);

        // And: The usd value of the asset is non-zero.
        amountToken1 = uint64(
            bound(
                amountToken1,
                (10 ** (Constants.TOKEN_ORACLE_DECIMALS + Constants.TOKEN_DECIMALS) / Constants.WAD - 1)
                    / uint256(int256(rateToken1ToUsd)) + 1,
                type(uint64).max
            )
        );

        uint256 token1ValueInUsd = convertAssetToUsd(Constants.TOKEN_DECIMALS, amountToken1, oracleToken1ToUsdArr);

        vm.prank(users.riskManager);
        registry.setRiskParametersOfPrimaryAsset(
            address(creditorUsd),
            address(mockERC20.token1),
            0,
            type(uint112).max,
            collateralFactor_,
            uint16(AssetValuationLib.ONE_4)
        );

        address[] memory assetAddresses = new address[](1);
        assetAddresses[0] = address(mockERC20.token1);

        uint256[] memory assetIds = new uint256[](1);
        assetIds[0] = 0;

        uint256[] memory assetAmounts = new uint256[](1);
        assetAmounts[0] = amountToken1;

        uint256 actualCollateralValue =
            registry.getCollateralValue(address(0), address(creditorUsd), assetAddresses, assetIds, assetAmounts);

        uint256 expectedCollateralValue = token1ValueInUsd * collateralFactor_ / 10_000;

        assertEq(expectedCollateralValue, actualCollateralValue);
    }

    function testFuzz_Success_getCollateralValue_GracePeriodExactlyPassed(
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

        uint256 collateralValue =
            registry.getCollateralValue(address(0), address(creditorUsd), assetAddresses, assetIds, assetAmounts);

        uint256 token1ValueInUsd = convertAssetToUsd(Constants.TOKEN_DECIMALS, amountToken1, oracleToken1ToUsdArr);
        assertEq(collateralValue, token1ValueInUsd * Constants.TOKEN_TO_STABLE_COLL_FACTOR / AssetValuationLib.ONE_4);
    }

    function testFuzz_Success_getCollateralValue_SequencerOracleReverts(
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

        uint256 collateralValue =
            registry.getCollateralValue(address(0), address(creditorUsd), assetAddresses, assetIds, assetAmounts);

        uint256 token1ValueInUsd = convertAssetToUsd(Constants.TOKEN_DECIMALS, amountToken1, oracleToken1ToUsdArr);
        assertEq(collateralValue, token1ValueInUsd * Constants.TOKEN_TO_STABLE_COLL_FACTOR / AssetValuationLib.ONE_4);
    }

    function testFuzz_Success_getCollateralValue_OneAssetBelowMinUsdValue(
        address asset,
        uint256 belowMinValue,
        uint256 aboveMinValue,
        uint128 minUsdValue,
        uint16 factor
    ) public {
        // Given: Assets for which the amount is equal to the value in USD.
        registry.setAssetModule(asset, address(primaryAM));
        setPrimaryAMOracle(asset, 0, 1, 1);
        setPrimaryAMOracle(asset, 1, 1, 1);

        // And: The collateral factor is within allowed ranges.
        factor = uint16(bound(factor, 0, AssetValuationLib.ONE_4));
        vm.startPrank(users.riskManager);
        registry.setRiskParametersOfPrimaryAsset(
            address(creditorUsd), asset, 0, 0, factor, uint16(AssetValuationLib.ONE_4)
        );
        registry.setRiskParametersOfPrimaryAsset(
            address(creditorUsd), asset, 1, 0, factor, uint16(AssetValuationLib.ONE_4)
        );
        vm.stopPrank();

        // And: One asset with a value below "minUsdValue" and one with a value that is not below it.
        belowMinValue = bound(belowMinValue, 0, type(uint128).max - 1);
        minUsdValue = uint128(bound(minUsdValue, belowMinValue + 1, type(uint128).max));
        aboveMinValue = bound(aboveMinValue, minUsdValue, type(uint256).max / 1e18);
        vm.prank(users.riskManager);
        registry.setRiskParameters(address(creditorUsd), minUsdValue, 0, type(uint64).max);

        address[] memory assetAddresses = new address[](2);
        assetAddresses[0] = asset;
        assetAddresses[1] = asset;
        uint256[] memory assetIds = new uint256[](2);
        assetIds[1] = 1;
        uint256[] memory assetAmounts = new uint256[](2);
        assetAmounts[0] = belowMinValue;
        assetAmounts[1] = aboveMinValue;

        uint256 value =
            registry.getCollateralValue(address(0), address(creditorUsd), assetAddresses, assetIds, assetAmounts);

        assertEq(value, (aboveMinValue - minUsdValue) * factor / AssetValuationLib.ONE_4);
    }

    function testFuzz_Success_getCollateralValue_NumeraireIsNotUsd(
        uint256 rateToken1ToUsd,
        uint256 rateStable1ToUsd,
        uint112 amountToken1,
        uint16 collateralFactor
    ) public {
        // Given: The usd values of the asset and the numeraire do not overflow.
        rateToken1ToUsd = bound(rateToken1ToUsd, 0, type(uint256).max / Constants.WAD / type(uint112).max);
        rateStable1ToUsd = bound(rateStable1ToUsd, 1, type(uint256).max / Constants.WAD / type(uint112).max);

        vm.startPrank(users.transmitter);
        mockOracles.token1ToUsd.transmit(int256(rateToken1ToUsd));
        mockOracles.stable1ToUsd.transmit(int256(rateStable1ToUsd));
        vm.stopPrank();

        // And: The collateral factor is within allowed ranges.
        collateralFactor = uint16(bound(collateralFactor, 0, AssetValuationLib.ONE_4));
        vm.prank(users.riskManager);
        registry.setRiskParametersOfPrimaryAsset(
            address(creditorUsd),
            address(mockERC20.token1),
            0,
            type(uint112).max,
            collateralFactor,
            uint16(AssetValuationLib.ONE_4)
        );

        address[] memory assetAddresses = new address[](1);
        assetAddresses[0] = address(mockERC20.token1);

        uint256[] memory assetIds = new uint256[](1);

        uint256[] memory assetAmounts = new uint256[](1);
        assetAmounts[0] = amountToken1;

        uint256 actualCollateralValue = registry.getCollateralValue(
            address(mockERC20.stable1), address(creditorUsd), assetAddresses, assetIds, assetAmounts
        );

        uint256 token1ValueInUsd = convertAssetToUsd(Constants.TOKEN_DECIMALS, amountToken1, oracleToken1ToUsdArr);
        uint256 expectedCollateralValue = convertUsdToNumeraire(
            Constants.STABLE_DECIMALS,
            token1ValueInUsd * collateralFactor / AssetValuationLib.ONE_4,
            rateStable1ToUsd,
            Constants.STABLE_ORACLE_DECIMALS
        );

        assertEq(actualCollateralValue, expectedCollateralValue);
    }

    function testFuzz_Success_getCollateralValue_EmptyArrays(address creditor, bool numeraireIsUsd) public view {
        address numeraire = numeraireIsUsd ? address(0) : address(mockERC20.token1);

        uint256 collateralValue =
            registry.getCollateralValue(numeraire, creditor, new address[](0), new uint256[](0), new uint256[](0));

        assertEq(collateralValue, 0);
    }
}
