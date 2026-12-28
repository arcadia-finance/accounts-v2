/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { AccountsGuard } from "../../../../src/accounts/helpers/AccountsGuard.sol";
import { AccountV5_Fuzz_Test } from "./_AccountV5.fuzz.t.sol";

/**
 * @notice Fuzz tests for the function "setApprovedCreditor" of contract "AccountV5".
 */
contract SetApprovedCreditor_AccountV5_Fuzz_Test is AccountV5_Fuzz_Test {
    /* ///////////////////////////////////////////////////////////////
                              SETUP
    /////////////////////////////////////////////////////////////// */

    function setUp() public override {
        AccountV5_Fuzz_Test.setUp();

        vm.prank(users.accountOwner);
        accountExtension.closeMarginAccount();
    }

    /*//////////////////////////////////////////////////////////////
                              TESTS
    //////////////////////////////////////////////////////////////*/
    function testFuzz_Revert_setApprovedCreditor_Paused(address sender, address approvedCreditor) public {
        // Given: The Accounts Guard is paused.
        vm.prank(users.owner);
        accountsGuard.setPauseFlag(true);

        // When: sender calls "setApprovedCreditor" on the Account.
        // Then: It reverts.
        vm.prank(sender);
        vm.expectRevert(AccountsGuard.Paused.selector);
        accountExtension.setApprovedCreditor(approvedCreditor);
    }

    function testFuzz_Revert_setApprovedCreditor_Reentered(address sender, address approvedCreditor) public {
        // Given: Reentrancy guard is in locked state.
        accountsGuard.setAccount(address(1));

        // When: sender calls "setApprovedCreditor" on the Account.
        // Then: Transaction should revert with AccountsGuard.Reentered.selector.
        vm.prank(sender);
        vm.expectRevert(AccountsGuard.Reentered.selector);
        accountExtension.setApprovedCreditor(approvedCreditor);
    }

    function testFuzz_Success_setApprovedCreditor(address sender, address approvedCreditor) public {
        vm.prank(sender);
        accountExtension.setApprovedCreditor(approvedCreditor);

        assertEq(accountExtension.approvedCreditor(sender), approvedCreditor);
    }
}
