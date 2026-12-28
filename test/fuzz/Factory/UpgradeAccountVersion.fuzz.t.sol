/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { AccountErrors } from "../../../src/libraries/Errors.sol";
import { Constants } from "../../utils/Constants.sol";
import { Factory } from "../../../src/Factory.sol";
import { Factory_Fuzz_Test } from "./_Factory.fuzz.t.sol";
import { FactoryErrors } from "../../../src/libraries/Errors.sol";

/**
 * @notice Fuzz tests for the function "upgradeAccountVersion" of contract "Factory".
 */
contract UpgradeAccountVersion_Factory_Fuzz_Test is Factory_Fuzz_Test {
    /* ///////////////////////////////////////////////////////////////
                              SETUP
    /////////////////////////////////////////////////////////////// */

    function setUp() public override {
        Factory_Fuzz_Test.setUp();
    }

    /*//////////////////////////////////////////////////////////////
                              TESTS
    //////////////////////////////////////////////////////////////*/
    function testFuzz_Revert_upgradeAccountVersion_NonOwner(
        address nonOwner,
        uint256 version,
        bytes32[] calldata proofs
    ) public {
        vm.assume(nonOwner != users.accountOwner);

        vm.startPrank(nonOwner);
        vm.expectRevert(FactoryErrors.OnlyAccountOwner.selector);
        factory.upgradeAccountVersion(address(account), version, proofs);
        vm.stopPrank();
    }

    function testFuzz_Revert_upgradeAccountVersion_NonAccount(
        address sender,
        address nonAccount,
        uint256 version,
        bytes32[] calldata proofs
    ) public {
        // Given: An address that is not an Account.
        vm.assume(sender != address(0));
        vm.assume(!factory.isAccount(nonAccount));

        // When: sender upgrades the address.
        // Then: It reverts.
        vm.prank(sender);
        vm.expectRevert(FactoryErrors.OnlyAccountOwner.selector);
        factory.upgradeAccountVersion(nonAccount, version, proofs);
    }

    function testFuzz_Revert_upgradeAccountVersion_BlockedVersion(bytes32[] calldata proofs) public {
        vm.prank(users.owner);
        factory.blockAccountVersion(2);

        vm.startPrank(users.accountOwner);
        vm.expectRevert(FactoryErrors.AccountVersionBlocked.selector);
        factory.upgradeAccountVersion(address(account), 2, proofs);
        vm.stopPrank();
    }

    function testFuzz_Revert_upgradeAccountVersion_VersionNotAllowed(uint256 version, bytes32[] calldata proofs)
        public
    {
        version = bound(version, factory.latestAccountVersion() + 1, type(uint256).max);

        vm.startPrank(users.accountOwner);
        vm.expectRevert(FactoryErrors.InvalidUpgrade.selector);
        factory.upgradeAccountVersion(address(account), version, proofs);
        vm.stopPrank();
    }

    function testFuzz_Revert_upgradeAccountVersion_InAuction(uint256 openDebt, address liquidationInitiator) public {
        // Given: An Account with an open position.
        vm.prank(users.accountOwner);
        account.openMarginAccount(address(creditorStable1));
        openDebt = bound(openDebt, 1, type(uint256).max - account.minimumMargin());
        creditorStable1.setOpenPosition(address(account), openDebt);

        // And: The Account is in an auction.
        vm.prank(account.liquidator());
        account.startLiquidation(liquidationInitiator);

        // When: accountOwner upgrades the Account.
        // Then: It reverts.
        bytes32[] memory proofs = new bytes32[](1);
        proofs[0] = Constants.PROOF_4_TO_5;
        vm.prank(users.accountOwner);
        vm.expectRevert(AccountErrors.AccountInAuction.selector);
        factory.upgradeAccountVersion(address(account), 4, proofs);
    }

    function testFuzz_Success_upgradeAccountVersion() public {
        bytes32[] memory proofs = new bytes32[](1);
        proofs[0] = Constants.PROOF_4_TO_5;

        // When: "users.accountOwner" Upgrade the account to Version 4.
        vm.startPrank(users.accountOwner);
        vm.expectEmit(address(factory));
        emit Factory.AccountUpgraded(address(account), 4);
        factory.upgradeAccountVersion(address(account), 4, proofs);
        vm.stopPrank();
    }
}
