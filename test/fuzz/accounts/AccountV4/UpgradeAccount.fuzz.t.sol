/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { AccountErrors } from "../../../../src/libraries/Errors.sol";
import { AccountsGuard } from "../../../../src/accounts/helpers/AccountsGuard.sol";
import { AccountV5 } from "../../../../src/accounts/AccountV5.sol";
import { AccountV4_Fuzz_Test } from "./_AccountV4.fuzz.t.sol";
import { Constants } from "../../../utils/Constants.sol";
import { Factory } from "../../../../src/Factory.sol";

/**
 * @notice Fuzz tests for the function "upgradeAccount" of contract "AccountV4".
 */
contract UpgradeAccount_AccountV4_Fuzz_Test is AccountV4_Fuzz_Test {
    /* ///////////////////////////////////////////////////////////////
                              SETUP
    /////////////////////////////////////////////////////////////// */

    function setUp() public override {
        AccountV4_Fuzz_Test.setUp();

        // Set the accountSpot version in the Factory.
        vm.startPrank(users.owner);
        accountV5Logic = new AccountV5(address(factory), address(accountsGuard), address(0));
        vm.stopPrank();
    }

    /*//////////////////////////////////////////////////////////////
                              TESTS
    //////////////////////////////////////////////////////////////*/
    function testFuzz_Revert_upgradeAccount_NonFactory(
        address newImplementation,
        address newRegistry,
        uint256 newVersion,
        address nonFactory,
        bytes calldata data
    ) public {
        vm.assume(nonFactory != address(factory));

        // Should revert if not called by the Factory.
        vm.startPrank(nonFactory);
        vm.expectRevert(AccountErrors.OnlyFactory.selector);
        accountSpot.upgradeAccount(newImplementation, newRegistry, newVersion, data);
        vm.stopPrank();
    }

    function testFuzz_Revert_upgradeAccount_Reentered(
        address newImplementation,
        address newRegistry,
        uint256 newVersion,
        bytes calldata data
    ) public {
        // Reentrancy guard is in locked state.
        accountsGuard.setAccount(address(1));

        // Should revert if the reentrancy guard is locked.
        vm.startPrank(address(factory));
        vm.expectRevert(AccountsGuard.Reentered.selector);
        accountSpot.upgradeAccount(newImplementation, newRegistry, newVersion, data);
        vm.stopPrank();
    }

    function testFuzz_Success_upgradeAccount_Paused(uint32 time) public {
        // Given: The Accounts Guard is paused.
        vm.prank(users.owner);
        accountsGuard.setPauseFlag(true);

        // When: accountOwner upgrades the Account.
        vm.warp(time);
        bytes32[] memory proofs = new bytes32[](1);
        proofs[0] = Constants.PROOF_5_TO_4;
        vm.prank(users.accountOwner);
        factory.upgradeAccountVersion(address(accountSpot), 5, proofs);

        // Then: The Account version is updated.
        assertEq(accountSpot.ACCOUNT_VERSION(), 5);
    }

    function testFuzz_Success_upgradeAccountVersion(uint32 time) public {
        bytes32[] memory proofs = new bytes32[](1);
        proofs[0] = Constants.PROOF_5_TO_4;

        vm.warp(time);

        // When: "users.accountOwner" Upgrade the account to AccountV5Logic.
        // Then: The hook on the new logic is called with the old parameters.
        vm.expectCall(
            address(accountSpot),
            abi.encodeCall(accountSpot.upgradeHook, (address(accountSpotLogic), address(0), 4, bytes("")))
        );
        vm.startPrank(users.accountOwner);
        vm.expectEmit();
        emit Factory.AccountUpgraded(address(accountSpot), 5);
        factory.upgradeAccountVersion(address(accountSpot), 5, proofs);
        vm.stopPrank();

        // And: The Account version is updated.
        assertEq(accountSpot.ACCOUNT_VERSION(), 5);

        // And: lastActionTimestamp is updated.
        assertEq(accountSpot.lastActionTimestamp(), time);

        // And: registry is valid
        assertEq(accountSpot.registry(), address(registry));
    }
}
