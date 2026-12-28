/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { AccountErrors } from "../../../../src/libraries/Errors.sol";
import { AccountsGuard } from "../../../../src/accounts/helpers/AccountsGuard.sol";
import { AccountV5 } from "../../../../src/accounts/AccountV5.sol";
import { AccountV5_Fuzz_Test } from "./_AccountV5.fuzz.t.sol";

/**
 * @notice Fuzz tests for the function "setNumeraire" of contract "AccountV5".
 */
contract SetNumeraire_AccountV5_Fuzz_Test is AccountV5_Fuzz_Test {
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
    function testFuzz_Revert_setNumeraire_NonAuthorized(address unprivilegedAddress_) public {
        vm.assume(unprivilegedAddress_ != users.accountOwner);

        vm.startPrank(unprivilegedAddress_);
        vm.expectRevert(AccountErrors.OnlyOwner.selector);
        accountExtension.setNumeraire(address(mockERC20.token1));
        vm.stopPrank();
    }

    function testFuzz_Revert_setNumeraire_Paused(address numeraire_) public {
        // Given: The Accounts Guard is paused.
        vm.prank(users.owner);
        accountsGuard.setPauseFlag(true);

        // When: accountOwner calls "setNumeraire" on the Account.
        // Then: It reverts.
        vm.prank(users.accountOwner);
        vm.expectRevert(AccountsGuard.Paused.selector);
        accountExtension.setNumeraire(numeraire_);
    }

    function testFuzz_Revert_setNumeraire_Reentered() public {
        // Reentrancy guard is in locked state.
        accountsGuard.setAccount(address(1));

        vm.prank(users.accountOwner);
        vm.expectRevert(AccountsGuard.Reentered.selector);
        accountExtension.setNumeraire(address(mockERC20.token1));
    }

    function testFuzz_Revert_setNumeraire_CreditorSet() public {
        vm.prank(users.accountOwner);
        accountExtension.openMarginAccount(address(creditorStable1));

        vm.startPrank(users.accountOwner);
        vm.expectRevert(AccountErrors.CreditorAlreadySet.selector);
        accountExtension.setNumeraire(address(mockERC20.token1));
        vm.stopPrank();

        assertEq(accountExtension.numeraire(), address(mockERC20.stable1));
    }

    function testFuzz_Revert_setNumeraire_NumeraireNotFound(address numeraire_) public {
        vm.assume(numeraire_ != address(0));
        vm.assume(!registry.inRegistry(numeraire_));

        vm.startPrank(users.accountOwner);
        vm.expectRevert(AccountErrors.NumeraireNotFound.selector);
        accountExtension.setNumeraire(numeraire_);
        vm.stopPrank();
    }

    function testFuzz_Revert_setNumeraire_ZeroAddress() public {
        vm.prank(users.accountOwner);
        vm.expectRevert(AccountErrors.NumeraireNotFound.selector);
        accountExtension.setNumeraire(address(0));
    }

    function testFuzz_Success_setNumeraire() public {
        vm.startPrank(users.accountOwner);
        vm.expectEmit(true, true, true, true);
        emit AccountV5.NumeraireSet(address(mockERC20.token1));
        accountExtension.setNumeraire(address(mockERC20.token1));
        vm.stopPrank();

        assertEq(accountExtension.numeraire(), address(mockERC20.token1));
    }
}
