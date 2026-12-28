/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { RegistryErrors } from "../../../../src/libraries/Errors.sol";
import { RegistryL2_Fuzz_Test } from "./_RegistryL2.fuzz.t.sol";

import { ArcadiaOracle } from "../../../utils/mocks/oracles/ArcadiaOracle.sol";
import { BitPackingLib } from "../../../../src/libraries/BitPackingLib.sol";
import { Constants } from "../../../utils/Constants.sol";
import { ERC20Mock } from "../../../utils/mocks/tokens/ERC20Mock.sol";

/**
 * @notice Fuzz tests for the function "getTotalValue" of contract "RegistryL2".
 */
// forge-lint: disable-next-item(divide-before-multiply,unsafe-typecast)
contract GetTotalValue_RegistryL2_Fuzz_Test is RegistryL2_Fuzz_Test {
    /* ///////////////////////////////////////////////////////////////
                              SETUP
    /////////////////////////////////////////////////////////////// */

    function setUp() public override {
        RegistryL2_Fuzz_Test.setUp();
    }

    /*//////////////////////////////////////////////////////////////
                              TESTS
    //////////////////////////////////////////////////////////////*/
    function testFuzz_Revert_getTotalValue_SequencerDown(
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
        registry.getTotalValue(numeraire, address(creditorUsd), assetAddresses, assetIds, assetAmounts);
    }

    function testFuzz_Revert_getTotalValue_GracePeriodNotPassed(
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
        registry.getTotalValue(numeraire, address(creditorUsd), assetAddresses, assetIds, assetAmounts);
    }

    function testFuzz_Revert_getTotalValue_UnknownAsset(address asset, uint96 assetId, uint256 assetAmount) public {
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
        registry.getTotalValue(address(0), address(creditorUsd), assetAddresses, assetIds, assetAmounts);
    }

    function testFuzz_Revert_getTotalValue_UnknownNumeraire(address numeraire) public {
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
        registry.getTotalValue(numeraire, address(creditorToken1), assetAddresses, assetIds, assetAmounts);
    }

    function testFuzz_Revert_getTotalValue_CalculateValueInNumeraireFromValueInUsdOverflow(
        uint256 rateToken1ToUsd,
        uint256 amountToken2,
        uint8 token2Decimals
    ) public {
        token2Decimals = uint8(bound(token2Decimals, 0, Constants.TOKEN_ORACLE_DECIMALS - 1));
        rateToken1ToUsd = bound(rateToken1ToUsd, 1, uint256(type(int256).max));
        amountToken2 = bound(
            amountToken2,
            ((type(uint256).max / uint256(rates.token2ToUsd) / Constants.WAD) * 10 ** Constants.TOKEN_ORACLE_DECIMALS)
                / 10 ** (Constants.TOKEN_ORACLE_DECIMALS - token2Decimals) + 1,
            type(uint256).max
        );

        ArcadiaOracle oracle = initMockedOracle(uint8(0), "LINK / USD", int256(0));
        vm.startPrank(users.owner);
        mockERC20.token2 = new ERC20Mock("TOKEN2", "T2", token2Decimals);

        uint80 oracleId = uint80(chainlinkOM.addOracle(address(oracle), "TOKEN2", "USD", 2 days));
        uint80[] memory oracleAssetToUsdArr = new uint80[](1);
        oracleAssetToUsdArr[0] = oracleId;

        erc20AM.addAsset(address(mockERC20.token2), BitPackingLib.pack(BA_TO_QA_SINGLE, oracleAssetToUsdArr));
        vm.stopPrank();
        vm.prank(users.riskManager);
        registry.setRiskParametersOfPrimaryAsset(
            address(creditorToken1), address(mockERC20.token2), 0, type(uint112).max, 0, 0
        );

        vm.startPrank(users.transmitter);
        mockOracles.token1ToUsd.transmit(int256(rateToken1ToUsd));
        oracle.transmit(int256(rates.token2ToUsd));
        vm.stopPrank();

        address[] memory assetAddresses = new address[](1);
        assetAddresses[0] = address(mockERC20.token2);

        uint256[] memory assetIds = new uint256[](1);
        assetIds[0] = 0;

        uint256[] memory assetAmounts = new uint256[](1);
        assetAmounts[0] = amountToken2;

        // Then: getTotalValue should revert with arithmetic overflow
        vm.expectRevert(bytes(""));
        registry.getTotalValue(
            address(mockERC20.token1), address(creditorToken1), assetAddresses, assetIds, assetAmounts
        );
    }

    function testFuzz_Revert_getTotalValue_CalculateValueInNumeraireFromValueInUsdWithRateZero(uint256 amountToken2)
        public
    {
        amountToken2 = bound(amountToken2, 1, type(uint256).max);

        vm.startPrank(users.transmitter);
        mockOracles.token1ToUsd.transmit(int256(0));
        mockOracles.token2ToUsd.transmit(int256(rates.stable2ToUsd));
        vm.stopPrank();

        address[] memory assetAddresses = new address[](1);
        assetAddresses[0] = address(mockERC20.token2);

        uint256[] memory assetIds = new uint256[](1);
        assetIds[0] = 0;

        uint256[] memory assetAmounts = new uint256[](1);
        assetAmounts[0] = amountToken2;

        // Then: getTotalValue should revert
        vm.expectRevert(bytes(""));
        registry.getTotalValue(
            address(mockERC20.token1), address(creditorToken1), assetAddresses, assetIds, assetAmounts
        );
    }

    function testFuzz_Success_getTotalValue(uint32 gracePeriod, uint32 startedAt, uint32 currentTime) public {
        // Given: startedAt does not underflow.
        // And: oracle staleness-check does not underflow.
        currentTime = uint32(bound(currentTime, 2 days, type(uint32).max));
        vm.warp(currentTime);

        // And: Oracles are not stale.
        vm.startPrank(users.transmitter);
        mockOracles.token1ToUsd.transmit(int256(rates.token1ToUsd));
        mockOracles.token2ToUsd.transmit(int256(rates.token2ToUsd));
        mockOracles.nft1ToToken1.transmit(int256(rates.nft1ToToken1));
        vm.stopPrank();

        // And: Sequencer is online.
        startedAt = uint32(bound(startedAt, 0, currentTime));
        sequencerUptimeOracle.setLatestRoundData(0, startedAt);

        // And: Grace period did pass.
        gracePeriod = uint32(bound(gracePeriod, 0, currentTime - startedAt));
        vm.prank(creditorToken1.riskManager());
        registry.setRiskParameters(address(creditorToken1), 0, gracePeriod, type(uint64).max);

        address[] memory assetAddresses = new address[](3);
        assetAddresses[0] = address(mockERC20.token1);
        assetAddresses[1] = address(mockERC20.token2);
        assetAddresses[2] = address(mockERC721.nft1);

        uint256[] memory assetIds = new uint256[](3);
        assetIds[0] = 0;
        assetIds[1] = 0;
        assetIds[2] = 1;

        uint256[] memory assetAmounts = new uint256[](3);
        assetAmounts[0] = 10 ** Constants.TOKEN_DECIMALS;
        assetAmounts[1] = 10 ** Constants.TOKEN_DECIMALS;
        assetAmounts[2] = 1;

        // Numeraire for actualTotalValue is set to mockERC20.token1
        uint256 actualTotalValue = registry.getTotalValue(
            address(mockERC20.token1), address(creditorToken1), assetAddresses, assetIds, assetAmounts
        );

        uint256 token1ValueInToken1 = assetAmounts[0];
        uint256 token2ValueInToken1 = convertUsdToNumeraire(
            Constants.TOKEN_DECIMALS,
            convertAssetToUsd(Constants.TOKEN_DECIMALS, assetAmounts[1], oracleToken2ToUsdArr),
            rates.token1ToUsd,
            Constants.TOKEN_ORACLE_DECIMALS
        );
        uint256 nft1ValueInToken1 = convertUsdToNumeraire(
            Constants.TOKEN_DECIMALS,
            convertAssetToUsd(0, assetAmounts[2], oracleNft1ToToken1ToUsd),
            rates.token1ToUsd,
            Constants.TOKEN_ORACLE_DECIMALS
        );

        uint256 expectedTotalValue = token1ValueInToken1 + token2ValueInToken1 + nft1ValueInToken1;

        assertEq(expectedTotalValue, actualTotalValue);
    }

    function testFuzz_Success_getTotalValue_GracePeriodExactlyPassed(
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

        uint256 totalValue =
            registry.getTotalValue(address(0), address(creditorUsd), assetAddresses, assetIds, assetAmounts);

        uint256 token1ValueInUsd = convertAssetToUsd(Constants.TOKEN_DECIMALS, amountToken1, oracleToken1ToUsdArr);
        assertEq(totalValue, token1ValueInUsd);
    }

    function testFuzz_Success_getTotalValue_SequencerOracleReverts(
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

        uint256 totalValue =
            registry.getTotalValue(address(0), address(creditorUsd), assetAddresses, assetIds, assetAmounts);

        uint256 token1ValueInUsd = convertAssetToUsd(Constants.TOKEN_DECIMALS, amountToken1, oracleToken1ToUsdArr);
        assertEq(totalValue, token1ValueInUsd);
    }

    function testFuzz_Success_getTotalValue_OneAssetBelowMinUsdValue(
        address asset,
        uint256 belowMinValue,
        uint256 aboveMinValue,
        uint128 minUsdValue
    ) public {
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

        uint256 totalValue =
            registry.getTotalValue(address(0), address(creditorUsd), assetAddresses, assetIds, assetAmounts);

        assertEq(totalValue, aboveMinValue - minUsdValue);
    }

    function testFuzz_Success_getTotalValue_NumeraireIsUsd(
        uint256 rateToken1ToUsd,
        uint256 rateStable1ToUsd,
        uint112 amountToken1,
        uint112 amountStable1
    ) public {
        // Given: The usd values of the assets do not overflow.
        rateToken1ToUsd = bound(rateToken1ToUsd, 0, type(uint256).max / Constants.WAD / type(uint112).max);
        rateStable1ToUsd = bound(rateStable1ToUsd, 0, type(uint256).max / Constants.WAD / type(uint112).max);

        vm.startPrank(users.transmitter);
        mockOracles.token1ToUsd.transmit(int256(rateToken1ToUsd));
        mockOracles.stable1ToUsd.transmit(int256(rateStable1ToUsd));
        vm.stopPrank();

        address[] memory assetAddresses = new address[](2);
        assetAddresses[0] = address(mockERC20.token1);
        assetAddresses[1] = address(mockERC20.stable1);

        uint256[] memory assetIds = new uint256[](2);

        uint256[] memory assetAmounts = new uint256[](2);
        assetAmounts[0] = amountToken1;
        assetAmounts[1] = amountStable1;

        uint256 actualTotalValue =
            registry.getTotalValue(address(0), address(creditorUsd), assetAddresses, assetIds, assetAmounts);

        uint256 expectedTotalValue = convertAssetToUsd(Constants.TOKEN_DECIMALS, amountToken1, oracleToken1ToUsdArr)
            + convertAssetToUsd(Constants.STABLE_DECIMALS, amountStable1, oracleStable1ToUsdArr);

        assertEq(actualTotalValue, expectedTotalValue);
    }

    function testFuzz_Success_getTotalValue_CalculateValueInNumeraireFromValueInUsd_token2With18Decimals(
        uint256 rateToken1ToUsd,
        uint256 amountToken2
    ) public {
        rateToken1ToUsd = bound(rateToken1ToUsd, 1, type(uint256).max / 10 ** (36 - Constants.TOKEN_ORACLE_DECIMALS));

        amountToken2 = bound(amountToken2, 0, type(uint256).max / uint256(rates.token2ToUsd) / Constants.WAD);

        vm.startPrank(users.transmitter);
        mockOracles.token1ToUsd.transmit(int256(rateToken1ToUsd));
        vm.stopPrank();

        address[] memory assetAddresses = new address[](1);
        assetAddresses[0] = address(mockERC20.token2);

        uint256[] memory assetIds = new uint256[](1);
        assetIds[0] = 0;

        uint256[] memory assetAmounts = new uint256[](1);
        assetAmounts[0] = amountToken2;

        uint256 actualTotalValue = registry.getTotalValue(
            address(mockERC20.token1), address(creditorToken1), assetAddresses, assetIds, assetAmounts
        );

        uint256 token2ValueInUsd = convertAssetToUsd(Constants.TOKEN_DECIMALS, amountToken2, oracleToken2ToUsdArr);
        uint256 token2ValueInToken1 = convertUsdToNumeraire(
            Constants.TOKEN_DECIMALS, token2ValueInUsd, rateToken1ToUsd, Constants.TOKEN_ORACLE_DECIMALS
        );

        uint256 expectedValue = token2ValueInToken1;

        // Then: expectedTotalValue should be equal to actualTotalValue
        assertEq(expectedValue, actualTotalValue);
    }

    function testFuzz_Success_getTotalValue_CalculateValueInNumeraireFromValueInUsd_token2With6decimals(
        uint256 rateToken1ToUsd,
        uint128 amountToken2
    ) public {
        // Here it's safe to consider a max value of uint128.max for amountToken2, as we tested for overflow on previous related test.
        // Objective is to test if calculation hold true with different token decimals (in this case mockERC20.stable tokens have 6 decimals)
        rateToken1ToUsd = bound(rateToken1ToUsd, 1, type(uint256).max / 10 ** (36 - Constants.TOKEN_ORACLE_DECIMALS));

        vm.startPrank(users.transmitter);
        mockOracles.token1ToUsd.transmit(int256(rateToken1ToUsd));
        vm.stopPrank();

        address[] memory assetAddresses = new address[](1);
        assetAddresses[0] = address(mockERC20.stable2);

        uint256[] memory assetIds = new uint256[](1);
        assetIds[0] = 0;

        uint256[] memory assetAmounts = new uint256[](1);
        assetAmounts[0] = amountToken2;

        uint256 actualTotalValue = registry.getTotalValue(
            address(mockERC20.token1), address(creditorToken1), assetAddresses, assetIds, assetAmounts
        );

        uint256 token2ValueInUsd = convertAssetToUsd(Constants.STABLE_DECIMALS, amountToken2, oracleStable2ToUsdArr);
        uint256 token2ValueInToken1 = convertUsdToNumeraire(
            Constants.TOKEN_DECIMALS, token2ValueInUsd, rateToken1ToUsd, Constants.TOKEN_ORACLE_DECIMALS
        );

        uint256 expectedValue = token2ValueInToken1;

        // Then: expectedTotalValue should be equal to actualTotalValue
        assertEq(expectedValue, actualTotalValue);
    }
}
