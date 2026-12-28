/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { AbstractPrimaryAM_Fuzz_Test } from "./_AbstractPrimaryAM.fuzz.t.sol";
import { AssetModule } from "../../../../src/asset-modules/abstracts/AbstractAM.sol";
import { BitPackingLib } from "../../../../src/libraries/BitPackingLib.sol";
import { OracleModule } from "../../../../src/oracle-modules/abstracts/AbstractOM.sol";
import { RevertingOracle } from "../../../utils/mocks/oracles/RevertingOracle.sol";

/**
 * @notice Fuzz tests for the function "processIndirectDeposit" of contract "AbstractPrimaryAM".
 */
// forge-lint: disable-next-item(unsafe-typecast)
contract ProcessIndirectDeposit_AbstractPrimaryAM_Fuzz_Test is AbstractPrimaryAM_Fuzz_Test {
    /* ///////////////////////////////////////////////////////////////
                              SETUP
    /////////////////////////////////////////////////////////////// */

    function setUp() public override {
        AbstractPrimaryAM_Fuzz_Test.setUp();
    }

    /*//////////////////////////////////////////////////////////////
                              TESTS
    //////////////////////////////////////////////////////////////*/
    function testFuzz_Revert_processIndirectDeposit_NonRegistry(
        PrimaryAMAssetState memory assetState,
        address unprivilegedAddress_,
        uint256 exposureUpperAssetToAsset,
        int256 deltaExposureUpperAssetToAsset
    ) public {
        // Given: "caller" is not the Registry.
        vm.assume(unprivilegedAddress_ != address(registry));

        // And: The value of the exposure does not overflow.
        assetState.assetUnit = uint64(bound(assetState.assetUnit, 1, type(uint64).max));
        assetState.rateInUsd = bound(assetState.rateInUsd, 0, type(uint256).max / 1e18);
        exposureUpperAssetToAsset = bound(
            exposureUpperAssetToAsset,
            0,
            assetState.rateInUsd == 0 ? type(uint256).max : type(uint256).max / assetState.rateInUsd
        );

        // And: State is persisted.
        setPrimaryAMAssetState(assetState);

        // When: Asset is indirectly deposited.
        // Then: The transaction reverts with AssetModule.OnlyRegistry.selector.
        vm.startPrank(unprivilegedAddress_);
        vm.expectRevert(AssetModule.OnlyRegistry.selector);
        assetModule.processIndirectDeposit(
            assetState.creditor,
            assetState.asset,
            assetState.assetId,
            exposureUpperAssetToAsset,
            deltaExposureUpperAssetToAsset
        );
        vm.stopPrank();
    }

    function testFuzz_Revert_processIndirectDeposit_PositiveDelta_OverExposure(
        PrimaryAMAssetState memory assetState,
        uint256 exposureUpperAssetToAsset,
        uint256 deltaExposureUpperAssetToAsset
    ) public {
        // Given: "exposureAssetLast" does not overflow.
        assetState.exposureAssetLast = uint112(bound(assetState.exposureAssetLast, 0, type(uint112).max - 1));
        deltaExposureUpperAssetToAsset =
            bound(deltaExposureUpperAssetToAsset, 1, INT256_MAX - assetState.exposureAssetLast);
        uint256 expectedExposure = assetState.exposureAssetLast + deltaExposureUpperAssetToAsset;

        // And: "exposureAsset" is bigger or equal as "exposureAssetMax" (test-case).
        assetState.exposureAssetMax = uint112(bound(assetState.exposureAssetMax, 0, expectedExposure));

        // And: The value of the exposure does not overflow.
        assetState.assetUnit = uint64(bound(assetState.assetUnit, 1, type(uint64).max));
        assetState.rateInUsd = bound(assetState.rateInUsd, 0, type(uint256).max / 1e18);
        exposureUpperAssetToAsset = bound(
            exposureUpperAssetToAsset,
            0,
            assetState.rateInUsd == 0 ? type(uint256).max : type(uint256).max / assetState.rateInUsd
        );

        // And: State is persisted.
        setPrimaryAMAssetState(assetState);

        // When: Asset is indirectly deposited.
        // Then: The transaction reverts with AssetModule.ExposureNotInLimits.
        vm.startPrank(address(registry));
        vm.expectRevert(AssetModule.ExposureNotInLimits.selector);
        assetModule.processIndirectDeposit(
            assetState.creditor,
            assetState.asset,
            assetState.assetId,
            exposureUpperAssetToAsset,
            int256(deltaExposureUpperAssetToAsset)
        );
        vm.stopPrank();
    }

    function testFuzz_Revert_processIndirectDeposit_NegativeDelta_OverExposure(
        PrimaryAMAssetState memory assetState,
        uint256 exposureUpperAssetToAsset,
        uint256 deltaExposureUpperAssetToAsset
    ) public {
        // Given: The negated delta fits in an int256.
        deltaExposureUpperAssetToAsset = bound(deltaExposureUpperAssetToAsset, 0, INT256_MIN);

        // And: "exposureAsset" is bigger or equal as "exposureAssetMax" (test-case).
        uint256 expectedExposure;
        if (assetState.exposureAssetLast > deltaExposureUpperAssetToAsset) {
            expectedExposure = assetState.exposureAssetLast - deltaExposureUpperAssetToAsset;
        }
        assetState.exposureAssetMax = uint112(bound(assetState.exposureAssetMax, 0, expectedExposure));

        // And: The value of the exposure does not overflow.
        assetState.assetUnit = uint64(bound(assetState.assetUnit, 1, type(uint64).max));
        assetState.rateInUsd = bound(assetState.rateInUsd, 0, type(uint256).max / 1e18);
        exposureUpperAssetToAsset = bound(
            exposureUpperAssetToAsset,
            0,
            assetState.rateInUsd == 0 ? type(uint256).max : type(uint256).max / assetState.rateInUsd
        );

        // And: Negating the delta does not overflow.
        deltaExposureUpperAssetToAsset = bound(deltaExposureUpperAssetToAsset, 0, uint256(type(int256).max));
        // And: State is persisted.
        setPrimaryAMAssetState(assetState);

        // When: Asset is indirectly deposited.
        // Then: The transaction reverts with AssetModule.ExposureNotInLimits.
        vm.startPrank(address(registry));
        vm.expectRevert(AssetModule.ExposureNotInLimits.selector);
        assetModule.processIndirectDeposit(
            assetState.creditor,
            assetState.asset,
            assetState.assetId,
            exposureUpperAssetToAsset,
            -int256(deltaExposureUpperAssetToAsset)
        );
        vm.stopPrank();
    }

    function testFuzz_Revert_processIndirectDeposit_InactiveOracle(
        PrimaryAMAssetState memory assetState,
        uint256 exposureUpperAssetToAsset,
        uint256 deltaExposureUpperAssetToAsset,
        uint32 cutOffTime
    ) public {
        // Given: "exposureAsset" is strictly smaller than "exposureAssetMax".
        assetState.exposureAssetLast = uint112(bound(assetState.exposureAssetLast, 0, type(uint112).max - 2));
        deltaExposureUpperAssetToAsset =
            bound(deltaExposureUpperAssetToAsset, 1, type(uint112).max - assetState.exposureAssetLast - 1);
        assetState.exposureAssetMax = uint112(
            bound(
                assetState.exposureAssetMax,
                assetState.exposureAssetLast + deltaExposureUpperAssetToAsset + 1,
                type(uint112).max
            )
        );

        // And: State is persisted.
        assetState.assetUnit = uint64(bound(assetState.assetUnit, 1, type(uint64).max));
        setPrimaryAMAssetState(assetState);

        // And: The oracle of the asset is not active.
        RevertingOracle revertingOracle = new RevertingOracle();
        uint80[] memory oracleIds = new uint80[](1);
        vm.prank(users.owner);
        oracleIds[0] = uint80(chainlinkOM.addOracle(address(revertingOracle), "REVERT", "USD", cutOffTime));
        assetModule.setAssetInformation(
            assetState.asset, assetState.assetId, assetState.assetUnit, BitPackingLib.pack(BA_TO_QA_SINGLE, oracleIds)
        );

        // When: Asset is indirectly deposited.
        // Then: The transaction reverts with OracleModule.InactiveOracle.
        vm.startPrank(address(registry));
        vm.expectRevert(OracleModule.InactiveOracle.selector);
        assetModule.processIndirectDeposit(
            assetState.creditor,
            assetState.asset,
            assetState.assetId,
            exposureUpperAssetToAsset,
            int256(deltaExposureUpperAssetToAsset)
        );
        vm.stopPrank();
    }

    function testFuzz_Success_processIndirectDeposit_PositiveDelta(
        PrimaryAMAssetState memory assetState,
        uint256 exposureUpperAssetToAsset,
        uint256 deltaExposureUpperAssetToAsset
    ) public {
        // Given: "exposureAsset" is strictly smaller than "exposureAssetMax" (test-case).
        assetState.exposureAssetLast = uint112(bound(assetState.exposureAssetLast, 0, type(uint112).max - 2));
        deltaExposureUpperAssetToAsset =
            bound(deltaExposureUpperAssetToAsset, 1, type(uint112).max - assetState.exposureAssetLast - 1);
        uint256 expectedExposure = assetState.exposureAssetLast + deltaExposureUpperAssetToAsset;
        assetState.exposureAssetMax =
            uint112(bound(assetState.exposureAssetMax, expectedExposure + 1, type(uint112).max));

        // And: The value of the exposure does not overflow.
        assetState.assetUnit = uint64(bound(assetState.assetUnit, 1, type(uint64).max));
        assetState.rateInUsd = bound(assetState.rateInUsd, 0, type(uint256).max / 1e18);
        exposureUpperAssetToAsset = bound(
            exposureUpperAssetToAsset,
            0,
            assetState.rateInUsd == 0 ? type(uint256).max : type(uint256).max / assetState.rateInUsd
        );

        // And: State is persisted.
        setPrimaryAMAssetState(assetState);

        // When: Asset is indirectly deposited.
        vm.prank(address(registry));
        (uint256 recursiveCalls, uint256 usdExposureUpperAssetToAsset) = assetModule.processIndirectDeposit(
            assetState.creditor,
            assetState.asset,
            assetState.assetId,
            exposureUpperAssetToAsset,
            int256(deltaExposureUpperAssetToAsset)
        );

        // Then: Correct output variables are returned.
        assertEq(recursiveCalls, 1);
        assertEq(usdExposureUpperAssetToAsset, exposureUpperAssetToAsset * assetState.rateInUsd / assetState.assetUnit);

        // And: assetExposure is updated.
        bytes32 assetKey = bytes32(abi.encodePacked(assetState.assetId, assetState.asset));
        (uint128 actualExposure,,,) = assetModule.riskParams(assetState.creditor, assetKey);
        assertEq(actualExposure, expectedExposure);
    }

    function testFuzz_Success_processIndirectDeposit_NegativeDelta_DeltaSmallerThanExposureLast(
        PrimaryAMAssetState memory assetState,
        uint256 exposureUpperAssetToAsset,
        uint256 deltaExposureUpperAssetToAsset
    ) public {
        // Given: deltaExposure is smaller or equal as assetState.exposureAssetLast.
        assetState.exposureAssetLast = uint112(bound(assetState.exposureAssetLast, 0, type(uint112).max - 1));
        deltaExposureUpperAssetToAsset = bound(deltaExposureUpperAssetToAsset, 0, assetState.exposureAssetLast);
        uint256 expectedExposure = assetState.exposureAssetLast - deltaExposureUpperAssetToAsset;

        // And: "exposureAsset" is strictly smaller than "exposureAssetMax" (test-case).
        assetState.exposureAssetMax =
            uint112(bound(assetState.exposureAssetMax, expectedExposure + 1, type(uint112).max));

        // And: The value of the exposure does not overflow.
        assetState.assetUnit = uint64(bound(assetState.assetUnit, 1, type(uint64).max));
        assetState.rateInUsd = bound(assetState.rateInUsd, 0, type(uint256).max / 1e18);
        exposureUpperAssetToAsset = bound(
            exposureUpperAssetToAsset,
            0,
            assetState.rateInUsd == 0 ? type(uint256).max : type(uint256).max / assetState.rateInUsd
        );
        // And: State is persisted.
        setPrimaryAMAssetState(assetState);

        // When: Asset is indirectly deposited.
        vm.prank(address(registry));
        (uint256 recursiveCalls, uint256 usdExposureUpperAssetToAsset) = assetModule.processIndirectDeposit(
            assetState.creditor,
            assetState.asset,
            assetState.assetId,
            exposureUpperAssetToAsset,
            -int256(deltaExposureUpperAssetToAsset)
        );

        // Then: Correct output variables are returned.
        assertEq(recursiveCalls, 1);
        assertEq(usdExposureUpperAssetToAsset, exposureUpperAssetToAsset * assetState.rateInUsd / assetState.assetUnit);

        // Then: assetExposure is updated.
        bytes32 assetKey = bytes32(abi.encodePacked(assetState.assetId, assetState.asset));
        (uint128 actualExposure,,,) = assetModule.riskParams(assetState.creditor, assetKey);

        assertEq(actualExposure, expectedExposure);
    }

    function testFuzz_Success_processIndirectDeposit_NegativeDelta_DeltaGreaterThanExposureLast(
        PrimaryAMAssetState memory assetState,
        uint256 exposureUpperAssetToAsset,
        uint256 deltaExposureUpperAssetToAsset
    ) public {
        // Given: deltaExposure is bigger or equal as assetState.exposureAssetLast.
        deltaExposureUpperAssetToAsset = bound(deltaExposureUpperAssetToAsset, assetState.exposureAssetLast, INT256_MIN);

        // And: "exposureAsset" is strictly smaller than "exposureAssetMax" (test-case).
        assetState.exposureAssetMax = uint112(bound(assetState.exposureAssetMax, 1, type(uint112).max));

        // And: The value of the exposure does not overflow.
        assetState.assetUnit = uint64(bound(assetState.assetUnit, 1, type(uint64).max));
        assetState.rateInUsd = bound(assetState.rateInUsd, 0, type(uint256).max / 1e18);
        exposureUpperAssetToAsset = bound(
            exposureUpperAssetToAsset,
            0,
            assetState.rateInUsd == 0 ? type(uint256).max : type(uint256).max / assetState.rateInUsd
        );
        // And: State is persisted.
        setPrimaryAMAssetState(assetState);

        // When: Asset is indirectly deposited.
        vm.prank(address(registry));
        (uint256 recursiveCalls, uint256 usdExposureUpperAssetToAsset) = assetModule.processIndirectDeposit(
            assetState.creditor,
            assetState.asset,
            assetState.assetId,
            exposureUpperAssetToAsset,
            -int256(deltaExposureUpperAssetToAsset)
        );

        // Then: Correct output variables are returned.
        assertEq(recursiveCalls, 1);
        assertEq(usdExposureUpperAssetToAsset, exposureUpperAssetToAsset * assetState.rateInUsd / assetState.assetUnit);

        // Then: assetExposure is updated.
        bytes32 assetKey = bytes32(abi.encodePacked(assetState.assetId, assetState.asset));
        (uint128 actualExposure,,,) = assetModule.riskParams(assetState.creditor, assetKey);
        assertEq(actualExposure, 0);
    }
}
