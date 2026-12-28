/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { AccountErrors } from "../../../../src/libraries/Errors.sol";
import { AccountsGuard } from "../../../../src/accounts/helpers/AccountsGuard.sol";
import { AccountV5 } from "../../../../src/accounts/AccountV5.sol";
import { AccountV5_Fuzz_Test } from "./_AccountV5.fuzz.t.sol";
import { AccountV5Extension } from "../../../utils/extensions/AccountV5Extension.sol";
import { StdStorage, stdStorage } from "../../../../lib/forge-std/src/Test.sol";

/**
 * @notice Fuzz tests for the function "initialize" of contract "AccountV5".
 */
contract Initialize_AccountV5_Fuzz_Test is AccountV5_Fuzz_Test {
    using stdStorage for StdStorage;
    /* ///////////////////////////////////////////////////////////////
                            TEST CONTRACTS
    /////////////////////////////////////////////////////////////// */

    AccountV5Extension internal accountNotInitialised;

    /* ///////////////////////////////////////////////////////////////
                              SETUP
    /////////////////////////////////////////////////////////////// */

    function setUp() public override {
        AccountV5_Fuzz_Test.setUp();

        accountNotInitialised = new AccountV5Extension(address(factory), address(accountsGuard), address(0));
        stdstore.target(address(factory))
            .sig(factory.isAccount.selector)
            .with_key(address(accountNotInitialised))
            .checked_write(true);
    }

    /*//////////////////////////////////////////////////////////////
                              TESTS
    //////////////////////////////////////////////////////////////*/
    function testFuzz_Revert_initialize_NotFactory(
        address notFactory,
        address owner_,
        address registry_,
        address creditor_
    ) public {
        vm.assume(notFactory != address(factory));

        vm.prank(notFactory);
        vm.expectRevert(AccountErrors.OnlyFactory.selector);
        accountNotInitialised.initialize(owner_, registry_, creditor_);
    }

    function testFuzz_Revert_initialize_Paused(address owner_, address registry_, address creditor_) public {
        // Given: The Accounts Guard is paused.
        vm.prank(users.owner);
        accountsGuard.setPauseFlag(true);

        // When: The Factory calls "initialize" on the Account.
        // Then: It reverts.
        vm.prank(address(factory));
        vm.expectRevert(AccountsGuard.Paused.selector);
        accountNotInitialised.initialize(owner_, registry_, creditor_);
    }

    function testFuzz_Revert_initialize_Reentered(address owner_, address registry_, address creditor_) public {
        // Reentrancy guard is in locked state.
        accountsGuard.setAccount(address(1));

        vm.prank(address(factory));
        vm.expectRevert(AccountsGuard.Reentered.selector);
        accountNotInitialised.initialize(owner_, registry_, creditor_);
    }

    function testFuzz_Revert_initialize_InvalidRegistry(address owner_, address creditor_) public {
        vm.prank(address(factory));
        vm.expectRevert(AccountErrors.InvalidRegistry.selector);
        accountNotInitialised.initialize(owner_, address(0), creditor_);
    }

    function testFuzz_Revert_initialize_InvalidAccountVersion(address owner_) public {
        // Given: The Creditor does not allow the Account version.
        creditorStable1.setCallResult(false);

        // When: The Factory calls "initialize" on the Account.
        // Then: It reverts.
        vm.prank(address(factory));
        vm.expectRevert(AccountErrors.InvalidAccountVersion.selector);
        accountNotInitialised.initialize(owner_, address(registry), address(creditorStable1));
    }

    function testFuzz_Revert_initialize_NumeraireNotFound(address owner_, address numeraire) public {
        // Given: The numeraire of the Creditor is not in the Registry.
        vm.assume(numeraire != address(0));
        vm.assume(!registry.inRegistry(numeraire));
        creditorStable1.setNumeraire(numeraire);

        // When: The Factory calls "initialize" on the Account.
        // Then: It reverts.
        vm.prank(address(factory));
        vm.expectRevert(AccountErrors.NumeraireNotFound.selector);
        accountNotInitialised.initialize(owner_, address(registry), address(creditorStable1));
    }

    function testFuzz_Success_initialize_WithoutCreditor(address owner_) public {
        vm.prank(address(factory));
        accountNotInitialised.initialize(owner_, address(registry), address(0));

        assertEq(accountNotInitialised.owner(), owner_);
        assertEq(accountNotInitialised.registry(), address(registry));
        assertEq(accountNotInitialised.numeraire(), address(0));
        assertEq(accountNotInitialised.creditor(), address(0));
    }

    function testFuzz_Success_initialize_WithCreditor(address owner_) public {
        vm.prank(address(factory));
        vm.expectEmit(true, true, true, true);
        emit AccountV5.NumeraireSet(address(mockERC20.stable1));
        accountNotInitialised.initialize(owner_, address(registry), address(creditorStable1));

        assertEq(accountNotInitialised.owner(), owner_);
        assertEq(accountNotInitialised.registry(), address(registry));
        assertEq(accountNotInitialised.numeraire(), address(mockERC20.stable1));
        assertEq(accountNotInitialised.creditor(), address(creditorStable1));
    }

    function testFuzz_Success_initialize_WithCreditor_Usd(address owner_) public {
        // Given: A Creditor with USD as numeraire.
        assertEq(creditorUsd.numeraire(), address(0));

        // When: The Factory calls "initialize" on the Account.
        vm.recordLogs();
        vm.prank(address(factory));
        accountNotInitialised.initialize(owner_, address(registry), address(creditorUsd));

        // Then: Only the event of the margin account is emitted.
        assertEq(vm.getRecordedLogs().length, 1);

        // And: The Creditor is set and the numeraire is USD.
        assertEq(accountNotInitialised.creditor(), address(creditorUsd));
        assertEq(accountNotInitialised.numeraire(), address(0));
    }
}
