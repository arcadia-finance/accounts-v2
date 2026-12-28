/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { AbstractPrimaryAM_Fuzz_Test } from "./_AbstractPrimaryAM.fuzz.t.sol";
import { AssetModule } from "../../../../src/asset-modules/abstracts/AbstractAM.sol";
import { stdError } from "../../../../lib/forge-std/src/StdError.sol";

/**
 * @notice Fuzz tests for the function "processDirectDeposit" of contract "AbstractPrimaryAM".
 */
// forge-lint: disable-next-item(unsafe-typecast)
contract ProcessDirectDeposit_AbstractPrimaryAM_Fuzz_Test is AbstractPrimaryAM_Fuzz_Test {
    /* ///////////////////////////////////////////////////////////////
                              SETUP
    /////////////////////////////////////////////////////////////// */

    function setUp() public override {
        AbstractPrimaryAM_Fuzz_Test.setUp();
    }

    /*//////////////////////////////////////////////////////////////
                              TESTS
    //////////////////////////////////////////////////////////////*/
    function testFuzz_Revert_processDirectDeposit_NonRegistry(
        PrimaryAMAssetState memory assetState,
        address unprivilegedAddress_,
        uint256 amount
    ) public {
        // Given: "caller" is not the Registry.
        vm.assume(unprivilegedAddress_ != address(registry));

        // And: The value of the exposure does not overflow.
        assetState.assetUnit = uint64(bound(assetState.assetUnit, 1, type(uint64).max));
        assetState.rateInUsd = bound(assetState.rateInUsd, 0, type(uint256).max / 1e18);

        // And: State is persisted.
        setPrimaryAMAssetState(assetState);

        // When: "amount" is deposited.
        // Then: The transaction reverts with AssetModule.OnlyRegistry.selector.
        vm.startPrank(unprivilegedAddress_);
        vm.expectRevert(AssetModule.OnlyRegistry.selector);
        assetModule.processDirectDeposit(assetState.creditor, assetState.asset, assetState.assetId, amount);
        vm.stopPrank();
    }

    function testFuzz_Revert_processDirectDeposit_ExposureOverflow(
        PrimaryAMAssetState memory assetState,
        uint256 amount
    ) public {
        // Given: "exposureAsset" overflows (test-case).
        assetState.exposureAssetLast = uint112(bound(assetState.exposureAssetLast, 1, type(uint112).max));
        amount = bound(amount, type(uint256).max - assetState.exposureAssetLast + 1, type(uint256).max);

        // And: The value of the exposure does not overflow.
        assetState.assetUnit = uint64(bound(assetState.assetUnit, 1, type(uint64).max));
        assetState.rateInUsd = bound(assetState.rateInUsd, 0, type(uint256).max / 1e18);

        // And: State is persisted.
        setPrimaryAMAssetState(assetState);

        // When: "amount" is deposited.
        // Then: The transaction reverts with an arithmetic overflow.
        vm.startPrank(address(registry));
        vm.expectRevert(stdError.arithmeticError);
        assetModule.processDirectDeposit(assetState.creditor, assetState.asset, assetState.assetId, amount);
        vm.stopPrank();
    }

    function testFuzz_Revert_processDirectDeposit_OverExposure(PrimaryAMAssetState memory assetState, uint256 amount)
        public
    {
        // Given: "exposureAssetLast" does not overflow.
        amount = bound(amount, 0, type(uint256).max - assetState.exposureAssetLast);
        uint256 expectedExposure = assetState.exposureAssetLast + amount;

        // And: "exposureAsset" is bigger or equal as "exposureAssetMax" (test-case).
        assetState.exposureAssetMax = uint112(bound(assetState.exposureAssetMax, 0, expectedExposure));

        // And: The value of the exposure does not overflow.
        assetState.assetUnit = uint64(bound(assetState.assetUnit, 1, type(uint64).max));
        assetState.rateInUsd = bound(assetState.rateInUsd, 0, type(uint256).max / 1e18);

        // And: State is persisted.
        setPrimaryAMAssetState(assetState);

        // When: "amount" is deposited.
        // Then: The transaction reverts with AssetModule.ExposureNotInLimits.selector.
        vm.startPrank(address(registry));
        vm.expectRevert(AssetModule.ExposureNotInLimits.selector);
        assetModule.processDirectDeposit(assetState.creditor, assetState.asset, assetState.assetId, amount);
        vm.stopPrank();
    }

    function testFuzz_Success_processDirectDeposit(PrimaryAMAssetState memory assetState, uint256 amount) public {
        // Given: "exposureAsset" is strictly smaller than "exposureAssetMax" (test-case).
        assetState.exposureAssetLast = uint112(bound(assetState.exposureAssetLast, 0, type(uint112).max - 1));
        amount = bound(amount, 0, type(uint112).max - assetState.exposureAssetLast - 1);
        uint256 expectedExposure = assetState.exposureAssetLast + amount;
        assetState.exposureAssetMax =
            uint112(bound(assetState.exposureAssetMax, expectedExposure + 1, type(uint112).max));

        // And: The value of the exposure does not overflow.
        assetState.assetUnit = uint64(bound(assetState.assetUnit, 1, type(uint64).max));
        assetState.rateInUsd = bound(assetState.rateInUsd, 0, type(uint256).max / 1e18);

        // And: State is persisted.
        setPrimaryAMAssetState(assetState);

        // When: "amount" is deposited.
        vm.prank(address(registry));
        uint256 recursiveCalls =
            assetModule.processDirectDeposit(assetState.creditor, assetState.asset, assetState.assetId, amount);

        assertEq(recursiveCalls, 1);

        // Then: assetExposure is updated.
        bytes32 assetKey = bytes32(abi.encodePacked(assetState.assetId, assetState.asset));
        (uint128 actualExposure,,,) = assetModule.riskParams(assetState.creditor, assetKey);

        assertEq(actualExposure, expectedExposure);
    }
}
