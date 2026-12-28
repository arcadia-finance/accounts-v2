/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { AbstractDerivedAM_Fuzz_Test } from "./_AbstractDerivedAM.fuzz.t.sol";
import { BitPackingLib } from "../../../../src/libraries/BitPackingLib.sol";
import { AssetModule } from "../../../../src/asset-modules/abstracts/AbstractAM.sol";

/**
 * @notice Fuzz tests for the function "_processDeposit" of contract "AbstractDerivedAM".
 */
// forge-lint: disable-next-item(mixed-case-variable,unsafe-typecast)
contract ProcessDeposit_AbstractDerivedAM_Fuzz_Test is AbstractDerivedAM_Fuzz_Test {
    /* ///////////////////////////////////////////////////////////////
                              SETUP
    /////////////////////////////////////////////////////////////// */

    function setUp() public override {
        AbstractDerivedAM_Fuzz_Test.setUp();
    }

    /*//////////////////////////////////////////////////////////////
                              TESTS
    //////////////////////////////////////////////////////////////*/
    function testFuzz_Revert_processDeposit_PositiveDeltaUsdExposure_OverExposure(
        DerivedAMProtocolState memory protocolState,
        DerivedAMAssetState memory assetState,
        UnderlyingAssetModuleState memory underlyingPMState,
        uint256 exposureAsset
    ) public {
        // Given: valid initial state.
        (protocolState, assetState, underlyingPMState) = givenValidState(protocolState, assetState, underlyingPMState);

        // And: delta "usdExposureAsset" is positive (test-case).
        uint256 usdValue = usdExposureToUnderlyingAsset(assetState, underlyingPMState);
        assetState.lastUsdExposureAsset = uint112(bound(assetState.lastUsdExposureAsset, 0, usdValue));

        // And: "usdExposureProtocol" does not overflow (unrealistically big).
        protocolState.lastUsdExposureProtocol = uint112(
            bound(
                protocolState.lastUsdExposureProtocol,
                assetState.lastUsdExposureAsset,
                type(uint112).max - (usdValue - assetState.lastUsdExposureAsset)
            )
        );
        uint256 usdExposureProtocolExpected =
            protocolState.lastUsdExposureProtocol + (usdValue - assetState.lastUsdExposureAsset);

        // And: "exposure" is equal or bigger than "maxExposure".
        protocolState.maxUsdExposureProtocol =
            uint112(bound(protocolState.maxUsdExposureProtocol, 0, usdExposureProtocolExpected));

        // And: State is persisted.
        setDerivedAMProtocolState(protocolState, assetState.creditor);
        setDerivedAMAssetState(assetState);
        setUnderlyingAssetModuleState(assetState, underlyingPMState);

        // When: "_processDeposit" is called.
        // Then: The transaction reverts with AssetModule.ExposureNotInLimits.selector.
        bytes32 assetKey = derivedAM.getKeyFromAsset(assetState.asset, assetState.assetId);
        vm.expectRevert(AssetModule.ExposureNotInLimits.selector);
        derivedAM.processDeposit(assetState.creditor, assetKey, exposureAsset);
    }

    function testFuzz_Revert_processDeposit_NegativeDeltaUsdExposure_OverExposure(
        DerivedAMProtocolState memory protocolState,
        DerivedAMAssetState memory assetState,
        UnderlyingAssetModuleState memory underlyingPMState,
        uint256 exposureAsset
    ) public {
        // Given: valid initial state.
        (protocolState, assetState, underlyingPMState) = givenValidState(protocolState, assetState, underlyingPMState);

        // And: delta "usdExposureAsset" is negative (test-case).
        uint256 usdValue = usdExposureToUnderlyingAsset(assetState, underlyingPMState);
        assetState.lastUsdExposureAsset = uint112(bound(assetState.lastUsdExposureAsset, usdValue, type(uint112).max));

        // And: "exposure" is equal or bigger than "maxExposure".
        uint256 usdExposureProtocolExpected;
        if (protocolState.lastUsdExposureProtocol > assetState.lastUsdExposureAsset - usdValue) {
            usdExposureProtocolExpected =
                protocolState.lastUsdExposureProtocol - (assetState.lastUsdExposureAsset - usdValue);
        }
        protocolState.maxUsdExposureProtocol =
            uint112(bound(protocolState.maxUsdExposureProtocol, 0, usdExposureProtocolExpected));

        // And: State is persisted.
        setDerivedAMProtocolState(protocolState, assetState.creditor);
        setDerivedAMAssetState(assetState);
        setUnderlyingAssetModuleState(assetState, underlyingPMState);

        // When: "_processDeposit" is called.
        // Then: The transaction reverts with AssetModule.ExposureNotInLimits.selector.
        bytes32 assetKey = derivedAM.getKeyFromAsset(assetState.asset, assetState.assetId);
        vm.expectRevert(AssetModule.ExposureNotInLimits.selector);
        derivedAM.processDeposit(assetState.creditor, assetKey, exposureAsset);
    }

    function testFuzz_Revert_processDeposit_UsdExposureAssetOverflow(
        DerivedAMProtocolState memory protocolState,
        DerivedAMAssetState memory assetState,
        UnderlyingAssetModuleState memory underlyingPMState,
        uint256 rateInUsd,
        uint256 exposureAsset
    ) public {
        // Given: valid initial state.
        (protocolState, assetState, underlyingPMState) = givenValidState(protocolState, assetState, underlyingPMState);

        // And: "usdExposureAsset" is bigger than type(uint112).max (test-case).
        // And: "usdExposureProtocol" does not overflow type(uint256).max.
        uint256 maxRateInUsd = (type(uint256).max - protocolState.lastUsdExposureProtocol)
            / (assetState.exposureAssetToUnderlyingAsset > 1e18 ? assetState.exposureAssetToUnderlyingAsset : 1e18);
        underlyingPMState.rateInUsd = bound(
            rateInUsd,
            (uint256(type(uint112).max) + 1) * underlyingPMState.assetUnit / assetState.exposureAssetToUnderlyingAsset
                + 1,
            maxRateInUsd
        );

        // And: State is persisted.
        setDerivedAMProtocolState(protocolState, assetState.creditor);
        setDerivedAMAssetState(assetState);
        setUnderlyingAssetModuleState(assetState, underlyingPMState);

        // When: "_processDeposit" is called.
        // Then: The transaction reverts with AssetModule.ExposureNotInLimits.selector.
        bytes32 assetKey = derivedAM.getKeyFromAsset(assetState.asset, assetState.assetId);
        vm.expectRevert(AssetModule.ExposureNotInLimits.selector);
        derivedAM.processDeposit(assetState.creditor, assetKey, exposureAsset);
    }

    function testFuzz_Success_processDeposit_PositiveDeltaUsdExposure_UnderExposure(
        DerivedAMProtocolState memory protocolState,
        DerivedAMAssetState memory assetState,
        UnderlyingAssetModuleState memory underlyingPMState,
        uint256 exposureAsset
    ) public {
        // Given: valid initial state.
        (protocolState, assetState, underlyingPMState) = givenValidState(protocolState, assetState, underlyingPMState);

        // And: delta "usdExposureAsset" is positive (test-case).
        uint256 usdValue = usdExposureToUnderlyingAsset(assetState, underlyingPMState);
        assetState.lastUsdExposureAsset = uint112(bound(assetState.lastUsdExposureAsset, 0, usdValue));

        // And: "usdExposureProtocol" does not overflow (unrealistically big).
        protocolState.lastUsdExposureProtocol = uint112(
            bound(
                protocolState.lastUsdExposureProtocol,
                assetState.lastUsdExposureAsset,
                type(uint112).max - (usdValue - assetState.lastUsdExposureAsset) - 1
            )
        );
        uint256 usdExposureProtocolExpected =
            protocolState.lastUsdExposureProtocol + (usdValue - assetState.lastUsdExposureAsset);
        protocolState.maxUsdExposureProtocol =
            uint112(bound(protocolState.maxUsdExposureProtocol, usdExposureProtocolExpected + 1, type(uint112).max));

        // And: State is persisted.
        setDerivedAMProtocolState(protocolState, assetState.creditor);
        setDerivedAMAssetState(assetState);
        setUnderlyingAssetModuleState(assetState, underlyingPMState);

        // And: Underlying Asset is properly added to an underlying Asset Module.
        int256 deltaExposureAssetToUnderlyingAsset = int256(assetState.exposureAssetToUnderlyingAsset)
            - int256(uint256(assetState.lastExposureAssetToUnderlyingAsset));
        bytes memory data = abi.encodeCall(
            registry.getUsdValueExposureToUnderlyingAssetAfterDeposit,
            (
                assetState.creditor,
                assetState.underlyingAsset,
                assetState.underlyingAssetId,
                assetState.exposureAssetToUnderlyingAsset,
                deltaExposureAssetToUnderlyingAsset
            )
        );

        // When: "_processDeposit" is called.
        // Then: The Function "getUsdValueExposureToUnderlyingAssetAfterWithdrawal" on "Registry" is called with correct parameters.
        vm.expectCall(address(registry), data);
        bytes32 assetKey = derivedAM.getKeyFromAsset(assetState.asset, assetState.assetId);
        uint256 usdExposureAsset = derivedAM.processDeposit(assetState.creditor, assetKey, exposureAsset);

        // And: Transaction returns correct "usdExposureAsset".
        assertEq(usdExposureAsset, usdValue);

        // And: "lastExposureAssetToUnderlyingAsset" is updated.
        assertEq(
            derivedAM.getExposureAssetToUnderlyingAssetsLast(assetState.creditor, assetKey, 0),
            assetState.exposureAssetToUnderlyingAsset
        );

        // And: "lastUsdExposureAsset" is updated.
        (, uint256 lastUsdExposureAsset) = derivedAM.getAssetExposureLast(assetState.creditor, assetKey);
        assertEq(lastUsdExposureAsset, usdValue);

        // And: "usdExposureProtocol" is updated.
        (uint128 usdExposureProtocolActual,,) = derivedAM.riskParams(assetState.creditor);
        assertEq(usdExposureProtocolActual, usdExposureProtocolExpected);
    }

    function testFuzz_Success_processDeposit_NegativeDeltaUsdExposure_NoUnderflow(
        DerivedAMProtocolState memory protocolState,
        DerivedAMAssetState memory assetState,
        UnderlyingAssetModuleState memory underlyingPMState,
        uint256 exposureAsset
    ) public {
        // Given: valid initial state.
        (protocolState, assetState, underlyingPMState) = givenValidState(protocolState, assetState, underlyingPMState);

        // And: delta "usdExposureAsset" is negative (test-case).
        uint256 usdValue = usdExposureToUnderlyingAsset(assetState, underlyingPMState);
        assetState.lastUsdExposureAsset =
            uint112(bound(assetState.lastUsdExposureAsset, usdValue + 1, type(uint112).max));

        // And: "usdExposureProtocol" does not underflow (test-case).
        protocolState.lastUsdExposureProtocol = uint112(
            bound(protocolState.lastUsdExposureProtocol, assetState.lastUsdExposureAsset - usdValue, type(uint112).max)
        );
        uint256 usdExposureProtocolExpected =
            protocolState.lastUsdExposureProtocol - (assetState.lastUsdExposureAsset - usdValue);

        // And: "exposure" is strictly smaller than "maxExposure" (test-case).
        protocolState.maxUsdExposureProtocol =
            uint112(bound(protocolState.maxUsdExposureProtocol, usdExposureProtocolExpected + 1, type(uint112).max));

        // And: State is persisted.
        setDerivedAMProtocolState(protocolState, assetState.creditor);
        setDerivedAMAssetState(assetState);
        setUnderlyingAssetModuleState(assetState, underlyingPMState);

        // And: Underlying Asset is properly added to an underlying Asset Module.
        int256 deltaExposureAssetToUnderlyingAsset = int256(assetState.exposureAssetToUnderlyingAsset)
            - int256(uint256(assetState.lastExposureAssetToUnderlyingAsset));
        bytes memory data = abi.encodeCall(
            registry.getUsdValueExposureToUnderlyingAssetAfterDeposit,
            (
                assetState.creditor,
                assetState.underlyingAsset,
                assetState.underlyingAssetId,
                assetState.exposureAssetToUnderlyingAsset,
                deltaExposureAssetToUnderlyingAsset
            )
        );

        // When: "_processDeposit" is called.
        // Then: The Function "getUsdValueExposureToUnderlyingAssetAfterWithdrawal" on "Registry" is called with correct parameters.
        vm.expectCall(address(registry), data);
        bytes32 assetKey = derivedAM.getKeyFromAsset(assetState.asset, assetState.assetId);
        uint256 usdExposureAsset = derivedAM.processDeposit(assetState.creditor, assetKey, exposureAsset);

        // Then: Transaction returns correct "usdExposureAsset".
        assertEq(usdExposureAsset, usdValue);

        // And: "lastExposureAssetToUnderlyingAsset" is updated.
        assertEq(
            derivedAM.getExposureAssetToUnderlyingAssetsLast(assetState.creditor, assetKey, 0),
            assetState.exposureAssetToUnderlyingAsset
        );

        // And: "lastUsdExposureAsset" is updated.
        (, uint256 lastUsdExposureAsset) = derivedAM.getAssetExposureLast(assetState.creditor, assetKey);
        assertEq(lastUsdExposureAsset, usdValue);

        // And: "usdExposureProtocol" is updated.
        (uint128 usdExposureProtocolActual,,) = derivedAM.riskParams(assetState.creditor);
        assertEq(usdExposureProtocolActual, usdExposureProtocolExpected);
    }

    function testFuzz_Success_processDeposit_NegativeDeltaUsdExposure_Underflow(
        DerivedAMProtocolState memory protocolState,
        DerivedAMAssetState memory assetState,
        UnderlyingAssetModuleState memory underlyingPMState,
        uint256 exposureAsset
    ) public {
        // Given: valid initial state.
        (protocolState, assetState, underlyingPMState) = givenValidState(protocolState, assetState, underlyingPMState);

        // And: delta "usdExposureAsset" is negative (test-case).
        uint256 usdValue = usdExposureToUnderlyingAsset(assetState, underlyingPMState);
        assetState.lastUsdExposureAsset =
            uint112(bound(assetState.lastUsdExposureAsset, usdValue + 1, type(uint112).max));

        // And: "usdExposureProtocol" does underflow (test-case).
        protocolState.lastUsdExposureProtocol =
            uint112(bound(protocolState.lastUsdExposureProtocol, 0, assetState.lastUsdExposureAsset - usdValue));

        // And: "exposure" is strictly smaller than "maxExposure" (test-case).
        protocolState.maxUsdExposureProtocol =
            uint112(bound(protocolState.maxUsdExposureProtocol, 1, type(uint112).max));

        // And: State is persisted.
        setDerivedAMProtocolState(protocolState, assetState.creditor);
        setDerivedAMAssetState(assetState);
        setUnderlyingAssetModuleState(assetState, underlyingPMState);

        // And: Underlying Asset is properly added to an underlying Asset Module.
        int256 deltaExposureAssetToUnderlyingAsset = int256(assetState.exposureAssetToUnderlyingAsset)
            - int256(uint256(assetState.lastExposureAssetToUnderlyingAsset));
        bytes memory data = abi.encodeCall(
            registry.getUsdValueExposureToUnderlyingAssetAfterDeposit,
            (
                assetState.creditor,
                assetState.underlyingAsset,
                assetState.underlyingAssetId,
                assetState.exposureAssetToUnderlyingAsset,
                deltaExposureAssetToUnderlyingAsset
            )
        );

        // When: "_processDeposit" is called.
        // Then: The Function "getUsdValueExposureToUnderlyingAssetAfterWithdrawal" on "Registry" is called with correct parameters.
        vm.expectCall(address(registry), data);
        bytes32 assetKey = derivedAM.getKeyFromAsset(assetState.asset, assetState.assetId);
        uint256 usdExposureAsset = derivedAM.processDeposit(assetState.creditor, assetKey, exposureAsset);

        // Then: Transaction returns correct "usdExposureAsset".
        assertEq(usdExposureAsset, usdValue);

        // And: "lastExposureAssetToUnderlyingAsset" is updated.
        assertEq(
            derivedAM.getExposureAssetToUnderlyingAssetsLast(assetState.creditor, assetKey, 0),
            assetState.exposureAssetToUnderlyingAsset
        );

        // And: "lastUsdExposureAsset" is updated.
        (, uint256 lastUsdExposureAsset) = derivedAM.getAssetExposureLast(assetState.creditor, assetKey);
        assertEq(lastUsdExposureAsset, usdValue);

        // And: "usdExposureProtocol" is updated.
        (uint128 usdExposureProtocolActual,,) = derivedAM.riskParams(assetState.creditor);
        assertEq(usdExposureProtocolActual, 0);
    }

    function testFuzz_Success_processDeposit_ExposureMovedToOtherUnderlyingAsset(
        DerivedAMAssetState memory assetState,
        address[2] memory underlyingAssets,
        uint256[2] memory lastAmounts,
        uint256[2] memory amounts,
        uint256[2] memory otherExposures,
        uint256[2] memory ratesInUsd,
        uint256 from
    ) public {
        // Given: Two distinct underlying assets.
        vm.assume(underlyingAssets[0] != underlyingAssets[1]);
        assetState.assetId = bound(assetState.assetId, 0, type(uint96).max);

        // And: Exposure moved from one underlying asset to the other since the last deposit.
        from = bound(from, 0, 1);
        uint256 to = 1 - from;
        lastAmounts[from] = bound(lastAmounts[from], 1, type(uint64).max);
        amounts[from] = bound(amounts[from], 0, lastAmounts[from] - 1);
        amounts[to] = bound(amounts[to], 1, type(uint64).max);
        lastAmounts[to] = bound(lastAmounts[to], 0, amounts[to] - 1);

        // And: The exposures and the USD value of both underlying assets are below their maximum.
        for (uint256 i; i < 2; ++i) {
            otherExposures[i] = bound(otherExposures[i], 0, type(uint112).max - 1 - type(uint64).max);
            ratesInUsd[i] = bound(ratesInUsd[i], 0, uint256((type(uint112).max - 1) / 2) / type(uint64).max);
        }

        // And: State is persisted.
        setMovedExposure(assetState, underlyingAssets, lastAmounts, amounts, otherExposures, ratesInUsd);

        // When: "_processDeposit" is called.
        bytes32 assetKey = derivedAM.getKeyFromAsset(assetState.asset, assetState.assetId);
        uint256 usdExposureAsset = derivedAM.processDeposit(assetState.creditor, assetKey, assetState.exposureAssetLast);

        // Then: Both exposures to the underlying assets are updated.
        for (uint256 i; i < 2; ++i) {
            assertEq(derivedAM.getExposureAssetToUnderlyingAssetsLast(assetState.creditor, assetKey, i), amounts[i]);
            (uint112 lastExposureAsset,,,) =
                primaryAM.riskParams(assetState.creditor, derivedAM.getKeyFromAsset(underlyingAssets[i], 0));
            assertEq(lastExposureAsset, otherExposures[i] + amounts[i]);
        }

        // And: The USD exposures are the value of the new amounts.
        assertEq(usdExposureAsset, amounts[0] * ratesInUsd[0] + amounts[1] * ratesInUsd[1]);
        (, uint256 lastUsdExposureAsset) = derivedAM.getAssetExposureLast(assetState.creditor, assetKey);
        assertEq(lastUsdExposureAsset, usdExposureAsset);
        (uint112 lastUsdExposureProtocol,,) = derivedAM.riskParams(assetState.creditor);
        assertEq(lastUsdExposureProtocol, usdExposureAsset);
    }

    function testFuzz_Success_processDeposit_DuplicateUnderlyingAssets(
        address creditor,
        address asset,
        uint256 assetId,
        address underlyingAssetA,
        address underlyingAssetB,
        uint256 amount0,
        uint256 amount1,
        uint256 rewards
    ) public {
        // Given: Two distinct underlying assets.
        vm.assume(underlyingAssetA != underlyingAssetB);

        // And: id's are smaller or equal to type(uint96).max.
        assetId = bound(assetId, 0, type(uint96).max);

        // And: "exposure" of the underlying assets is strictly smaller than their "maxExposure".
        amount0 = bound(amount0, 0, type(uint112).max - 1);
        rewards = bound(rewards, 0, type(uint112).max - 1 - amount0);
        amount1 = bound(amount1, 0, type(uint112).max - 1);

        // And: The asset has underlying assets [A, B, A] (the reward token equals one of the pool tokens).
        address[] memory underlyingAssets = new address[](3);
        underlyingAssets[0] = underlyingAssetA;
        underlyingAssets[1] = underlyingAssetB;
        underlyingAssets[2] = underlyingAssetA;
        uint256[] memory underlyingAssetIds = new uint256[](3);
        derivedAM.addAsset(asset, assetId, underlyingAssets, underlyingAssetIds);

        uint256[] memory underlyingAssetsAmounts = new uint256[](3);
        underlyingAssetsAmounts[0] = amount0;
        underlyingAssetsAmounts[1] = amount1;
        underlyingAssetsAmounts[2] = rewards;
        derivedAM.setUnderlyingAssetsAmounts(underlyingAssetsAmounts);

        // And: State is persisted.
        derivedAM.setUsdExposureProtocol(creditor, type(uint112).max, 0);
        registry.setAssetModule(underlyingAssetA, address(primaryAM));
        registry.setAssetModule(underlyingAssetB, address(primaryAM));
        primaryAM.setExposure(creditor, underlyingAssetA, 0, 0, type(uint112).max);
        primaryAM.setExposure(creditor, underlyingAssetB, 0, 0, type(uint112).max);

        // And: Both underlying assets are priced.
        {
            addMockedOracle(PRIMARY_AM_ORACLE_ID, 0, bytes16("A"), bytes16("USD"), true);
            uint80[] memory oracleIds = new uint80[](1);
            oracleIds[0] = uint80(PRIMARY_AM_ORACLE_ID);
            bool[] memory baseToQuoteAsset = new bool[](1);
            baseToQuoteAsset[0] = true;
            bytes32 sequence = BitPackingLib.pack(baseToQuoteAsset, oracleIds);
            primaryAM.setAssetInformation(underlyingAssetA, 0, 1, sequence);
            primaryAM.setAssetInformation(underlyingAssetB, 0, 1, sequence);
        }

        // When: "_processDeposit" is called.
        bytes32 assetKey = derivedAM.getKeyFromAsset(asset, assetId);
        derivedAM.processDeposit(creditor, assetKey, 1);

        // Then: The exposure to the duplicated underlying asset is the sum of both occurrences.
        (uint112 lastExposureA,,,) = primaryAM.riskParams(creditor, derivedAM.getKeyFromAsset(underlyingAssetA, 0));
        assertEq(lastExposureA, amount0 + rewards);

        // And: The exposure to the non-duplicated underlying asset is correct.
        (uint112 lastExposureB,,,) = primaryAM.riskParams(creditor, derivedAM.getKeyFromAsset(underlyingAssetB, 0));
        assertEq(lastExposureB, amount1);
    }
}
