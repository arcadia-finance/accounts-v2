/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { AssetValueAndRiskFactors } from "../../../../src/libraries/AssetValuationLib.sol";
import { CompareArrays } from "../../../utils/CompareArrays.sol";
import { Constants } from "../../../utils/Constants.sol";
import { RegistryErrors } from "../../../../src/libraries/Errors.sol";
import { RegistryL2_Fuzz_Test } from "./_RegistryL2.fuzz.t.sol";

/**
 * @notice Fuzz tests for the function "getValuesInNumeraire" of contract "RegistryL2".
 */
// forge-lint: disable-next-item(unsafe-typecast)
contract GetValuesInNumeraire_RegistryL2_Fuzz_Test is RegistryL2_Fuzz_Test {
    /* ///////////////////////////////////////////////////////////////
                              SETUP
    /////////////////////////////////////////////////////////////// */

    function setUp() public override {
        RegistryL2_Fuzz_Test.setUp();
    }

    /*//////////////////////////////////////////////////////////////
                              TESTS
    //////////////////////////////////////////////////////////////*/
    function testFuzz_Revert_getValuesInNumeraire_SequencerDown(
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
        registry.getValuesInNumeraire(numeraire, address(creditorUsd), assetAddresses, assetIds, assetAmounts);
    }

    function testFuzz_Revert_getValuesInNumeraire_GracePeriodNotPassed(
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
        registry.getValuesInNumeraire(numeraire, address(creditorUsd), assetAddresses, assetIds, assetAmounts);
    }

    function testFuzz_Revert_getValuesInNumeraire_UnknownAsset() public {
        // Should revert here as mockERC20.token3 was not added to an asset module
        address[] memory assetAddresses = new address[](2);
        assetAddresses[0] = address(mockERC20.token1);
        assetAddresses[1] = address(mockERC20.token3);

        uint256[] memory assetIds = new uint256[](2);
        assetIds[0] = 0;
        assetIds[1] = 0;

        uint256[] memory assetAmounts = new uint256[](2);
        assetAmounts[0] = 10;
        assetAmounts[1] = 10;

        vm.expectRevert(bytes(""));
        registry.getValuesInNumeraire(address(0), address(creditorUsd), assetAddresses, assetIds, assetAmounts);
    }

    function testFuzz_Revert_getValuesInNumeraire_UnknownNumeraireAddress(address numeraire) public {
        vm.assume(numeraire != address(0));
        vm.assume(!registry.inRegistry(numeraire));

        address[] memory assetAddresses = new address[](2);
        assetAddresses[0] = address(mockERC20.stable2);
        assetAddresses[1] = address(mockERC20.token2);

        uint256[] memory assetIds = new uint256[](2);
        assetIds[0] = 0;
        assetIds[1] = 0;

        uint256[] memory assetAmounts = new uint256[](2);
        assetAmounts[0] = 10;
        assetAmounts[1] = 10;

        vm.expectRevert(bytes(""));
        registry.getValuesInNumeraire(numeraire, address(creditorUsd), assetAddresses, assetIds, assetAmounts);
    }

    function testFuzz_Revert_getValuesInNumeraire_NumeraireWithRateZero(uint112 amountToken2) public {
        // Given: The rate of the numeraire is zero.
        vm.prank(users.transmitter);
        mockOracles.token1ToUsd.transmit(0);

        address[] memory assetAddresses = new address[](1);
        assetAddresses[0] = address(mockERC20.token2);

        uint256[] memory assetIds = new uint256[](1);

        uint256[] memory assetAmounts = new uint256[](1);
        assetAmounts[0] = amountToken2;

        vm.expectRevert(bytes(""));
        registry.getValuesInNumeraire(
            address(mockERC20.token1), address(creditorUsd), assetAddresses, assetIds, assetAmounts
        );
    }

    function testFuzz_Revert_getValuesInNumeraire_OverflowInNumeraire(address asset, uint96 assetId, uint256 assetValue)
        public
    {
        // Given: An asset for which the amount is equal to the value in USD.
        registry.setAssetModule(asset, address(primaryAM));
        setPrimaryAMOracle(asset, assetId, 1, 1);

        // And: The value fits in USD but not in the numeraire.
        assetValue = bound(assetValue, type(uint256).max / 1e18 + 1, type(uint256).max);

        address[] memory assetAddresses = new address[](1);
        assetAddresses[0] = asset;
        uint256[] memory assetIds = new uint256[](1);
        assetIds[0] = assetId;
        uint256[] memory assetAmounts = new uint256[](1);
        assetAmounts[0] = assetValue;

        // When: The value is requested.
        // Then: It reverts.
        vm.expectRevert(bytes(""));
        registry.getValuesInNumeraire(
            address(mockERC20.token1), address(creditorUsd), assetAddresses, assetIds, assetAmounts
        );
    }

    function testFuzz_Success_getValuesInNumeraire_OneAssetBelowMinUsdValue(
        address asset,
        uint256 belowMinValue,
        uint256 aboveMinValue,
        uint128 minUsdValue
    ) public {
        vm.assume(asset != address(mockERC20.token1));

        // Given: Assets for which the amount is equal to the value in USD.
        registry.setAssetModule(asset, address(primaryAM));
        setPrimaryAMOracle(asset, 0, 1, 1);
        setPrimaryAMOracle(asset, 1, 1, 1);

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

        AssetValueAndRiskFactors[] memory valuesAndRiskFactors = registry.getValuesInNumeraire(
            address(mockERC20.token1), address(creditorUsd), assetAddresses, assetIds, assetAmounts
        );

        assertEq(valuesAndRiskFactors[0].assetValue, 0);
        assertEq(
            valuesAndRiskFactors[1].assetValue,
            convertUsdToNumeraire(
                Constants.TOKEN_DECIMALS,
                aboveMinValue - minUsdValue,
                rates.token1ToUsd,
                Constants.TOKEN_ORACLE_DECIMALS
            )
        );
    }

    function testFuzz_Success_getValuesInNumeraire_SequencerOracleReverts(
        address asset,
        uint96 assetId,
        uint256 assetValue,
        uint64 gracePeriod
    ) public {
        vm.assume(asset != address(mockERC20.token1));

        // Given: sequencer oracle will revert.
        sequencerUptimeOracle.setRevertsFlag(true);

        // And: a random gracePeriod.
        vm.prank(users.riskManager);
        registry.setRiskParameters(address(creditorUsd), 0, gracePeriod, type(uint64).max);

        // And: An asset for which the amount is equal to the value in USD.
        registry.setAssetModule(asset, address(primaryAM));
        setPrimaryAMOracle(asset, assetId, 1, 1);
        assetValue = bound(assetValue, 0, type(uint256).max / 1e18);

        address[] memory assetAddresses = new address[](1);
        assetAddresses[0] = asset;
        uint256[] memory assetIds = new uint256[](1);
        assetIds[0] = assetId;
        uint256[] memory assetAmounts = new uint256[](1);
        assetAmounts[0] = assetValue;

        AssetValueAndRiskFactors[] memory valuesAndRiskFactors = registry.getValuesInNumeraire(
            address(mockERC20.token1), address(creditorUsd), assetAddresses, assetIds, assetAmounts
        );

        assertEq(
            valuesAndRiskFactors[0].assetValue,
            convertUsdToNumeraire(
                Constants.TOKEN_DECIMALS, assetValue, rates.token1ToUsd, Constants.TOKEN_ORACLE_DECIMALS
            )
        );
    }

    function testFuzz_Success_getValuesInNumeraire_NumeraireIsUsd(
        uint32 gracePeriod,
        uint32 startedAt,
        uint32 currentTime
    ) public {
        // Given: startedAt does not underflow.
        // And: oracle staleness-check does not underflow.
        currentTime = uint32(bound(currentTime, 2 days, type(uint32).max));
        vm.warp(currentTime);

        // And: Oracles are not stale.
        vm.startPrank(users.transmitter);
        mockOracles.stable1ToUsd.transmit(int256(rates.stable1ToUsd));
        mockOracles.token1ToUsd.transmit(int256(rates.token1ToUsd));
        mockOracles.nft1ToToken1.transmit(int256(rates.nft1ToToken1));
        vm.stopPrank();

        // And: Sequencer is online.
        startedAt = uint32(bound(startedAt, 0, currentTime));
        sequencerUptimeOracle.setLatestRoundData(0, startedAt);

        // And: Grace period did pass.
        gracePeriod = uint32(bound(gracePeriod, 0, currentTime - startedAt));
        vm.prank(creditorUsd.riskManager());
        registry.setRiskParameters(address(creditorUsd), 0, gracePeriod, type(uint64).max);

        address[] memory assetAddresses = new address[](3);
        assetAddresses[0] = address(mockERC20.stable1);
        assetAddresses[1] = address(mockERC20.token1);
        assetAddresses[2] = address(mockERC721.nft1);

        uint256[] memory assetIds = new uint256[](3);
        assetIds[0] = 0;
        assetIds[1] = 0;
        assetIds[2] = 1;

        uint256[] memory assetAmounts = new uint256[](3);
        assetAmounts[0] = 10 ** Constants.STABLE_DECIMALS;
        assetAmounts[1] = 10 ** Constants.TOKEN_DECIMALS;
        assetAmounts[2] = 1;

        AssetValueAndRiskFactors[] memory actualValuesPerAsset =
            registry.getValuesInNumeraire(address(0), address(creditorUsd), assetAddresses, assetIds, assetAmounts);

        uint256 stable1ValueInUsd = convertAssetToUsd(Constants.STABLE_DECIMALS, assetAmounts[0], oracleStable1ToUsdArr);
        uint256 token1ValueInUsd = convertAssetToUsd(Constants.TOKEN_DECIMALS, assetAmounts[1], oracleToken1ToUsdArr);
        uint256 nft1ValueInUsd = convertAssetToUsd(0, assetAmounts[2], oracleNft1ToToken1ToUsd);

        uint256[] memory expectedListOfValuesPerAsset = new uint256[](3);
        expectedListOfValuesPerAsset[0] = stable1ValueInUsd;
        expectedListOfValuesPerAsset[1] = token1ValueInUsd;
        expectedListOfValuesPerAsset[2] = nft1ValueInUsd;

        uint256[] memory actualListOfValuesPerAsset = new uint256[](3);
        for (uint256 i; i < actualValuesPerAsset.length; ++i) {
            actualListOfValuesPerAsset[i] = actualValuesPerAsset[i].assetValue;
        }

        assertTrue(CompareArrays.compareArrays(expectedListOfValuesPerAsset, actualListOfValuesPerAsset));
    }

    function testFuzz_Success_getValuesInNumeraire_NumeraireIsNotUsd(
        uint32 gracePeriod,
        uint32 startedAt,
        uint32 currentTime
    ) public {
        // Given: startedAt does not underflow.
        // And: oracle staleness-check does not underflow.
        currentTime = uint32(bound(currentTime, 2 days, type(uint32).max));
        vm.warp(currentTime);

        // And: Oracles are not stale.
        vm.startPrank(users.transmitter);
        mockOracles.stable1ToUsd.transmit(int256(rates.stable1ToUsd));
        mockOracles.token1ToUsd.transmit(int256(rates.token1ToUsd));
        mockOracles.nft1ToToken1.transmit(int256(rates.nft1ToToken1));
        vm.stopPrank();

        // And: Sequencer is online.
        startedAt = uint32(bound(startedAt, 0, currentTime));
        sequencerUptimeOracle.setLatestRoundData(0, startedAt);

        // And: Grace period did pass.
        gracePeriod = uint32(bound(gracePeriod, 0, currentTime - startedAt));
        vm.prank(creditorUsd.riskManager());
        registry.setRiskParameters(address(creditorUsd), 0, gracePeriod, type(uint64).max);

        address[] memory assetAddresses = new address[](3);
        assetAddresses[0] = address(mockERC20.stable1);
        assetAddresses[1] = address(mockERC20.token1);
        assetAddresses[2] = address(mockERC721.nft1);

        uint256[] memory assetIds = new uint256[](3);
        assetIds[0] = 0;
        assetIds[1] = 0;
        assetIds[2] = 1;

        uint256[] memory assetAmounts = new uint256[](3);
        assetAmounts[0] = 10 ** Constants.STABLE_DECIMALS;
        assetAmounts[1] = 10 ** Constants.TOKEN_DECIMALS;
        assetAmounts[2] = 1;

        AssetValueAndRiskFactors[] memory actualValuesPerAsset = registry.getValuesInNumeraire(
            address(mockERC20.token1), address(creditorUsd), assetAddresses, assetIds, assetAmounts
        );

        uint256 stable1ValueInUsd = convertAssetToUsd(Constants.STABLE_DECIMALS, assetAmounts[0], oracleStable1ToUsdArr);
        uint256 token1ValueInUsd = convertAssetToUsd(Constants.TOKEN_DECIMALS, assetAmounts[1], oracleToken1ToUsdArr);
        uint256 nft1ValueInUsd = convertAssetToUsd(0, assetAmounts[2], oracleNft1ToToken1ToUsd);

        uint256 stable1ValueInBCurrency = convertUsdToNumeraire(
            Constants.TOKEN_DECIMALS, stable1ValueInUsd, rates.token1ToUsd, Constants.TOKEN_ORACLE_DECIMALS
        );
        uint256 token1ValueInBCurrency = convertUsdToNumeraire(
            Constants.TOKEN_DECIMALS, token1ValueInUsd, rates.token1ToUsd, Constants.TOKEN_ORACLE_DECIMALS
        );
        uint256 nft1ValueInBCurrency = convertUsdToNumeraire(
            Constants.TOKEN_DECIMALS, nft1ValueInUsd, rates.token1ToUsd, Constants.TOKEN_ORACLE_DECIMALS
        );

        uint256[] memory expectedListOfValuesPerAsset = new uint256[](3);
        expectedListOfValuesPerAsset[0] = stable1ValueInBCurrency;
        expectedListOfValuesPerAsset[1] = token1ValueInBCurrency;
        expectedListOfValuesPerAsset[2] = nft1ValueInBCurrency;

        uint256[] memory actualListOfValuesPerAsset = new uint256[](3);
        for (uint256 i; i < actualValuesPerAsset.length; ++i) {
            actualListOfValuesPerAsset[i] = actualValuesPerAsset[i].assetValue;
        }

        assertTrue(CompareArrays.compareArrays(expectedListOfValuesPerAsset, actualListOfValuesPerAsset));
    }
}
