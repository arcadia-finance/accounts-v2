/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { AccountErrors } from "../../../../src/libraries/Errors.sol";
import { AccountsGuard } from "../../../../src/accounts/helpers/AccountsGuard.sol";
import { AccountV5_Fuzz_Test } from "./_AccountV5.fuzz.t.sol";

/**
 * @notice Fuzz tests for the function "increaseOpenPosition" of contract "AccountV5".
 */
// forge-lint: disable-next-item(unsafe-typecast)
contract IncreaseOpenPosition_AccountV5_Fuzz_Test is AccountV5_Fuzz_Test {
    /* ///////////////////////////////////////////////////////////////
                              SETUP
    /////////////////////////////////////////////////////////////// */

    function setUp() public override {
        AccountV5_Fuzz_Test.setUp();
    }

    /*//////////////////////////////////////////////////////////////
                              TESTS
    //////////////////////////////////////////////////////////////*/
    function testFuzz_Revert_increaseOpenPosition_NonCreditor(address nonCreditor, uint256 openPosition) public {
        // Given: Caller is not the Creditor.
        vm.assume(nonCreditor != address(creditorStable1));

        // When: Caller calls "increaseOpenPosition" on the Account.
        // Then: It reverts.
        vm.prank(nonCreditor);
        vm.expectRevert(AccountErrors.OnlyCreditor.selector);
        accountExtension.increaseOpenPosition(openPosition);
    }

    function testFuzz_Revert_increaseOpenPosition_Paused(uint256 openPosition) public {
        // Given: The Accounts Guard is paused.
        vm.prank(users.owner);
        accountsGuard.setPauseFlag(true);

        // When: The Creditor calls "increaseOpenPosition" on the Account.
        // Then: It reverts.
        vm.prank(address(creditorStable1));
        vm.expectRevert(AccountsGuard.Paused.selector);
        accountExtension.increaseOpenPosition(openPosition);
    }

    function testFuzz_Revert_increaseOpenPosition_Reentered(uint256 openPosition) public {
        // Given: Reentrancy guard is in locked state.
        accountsGuard.setAccount(address(1));

        // When: The Creditor calls "increaseOpenPosition" on the Account.
        // Then: It reverts.
        vm.prank(address(creditorStable1));
        vm.expectRevert(AccountsGuard.Reentered.selector);
        accountExtension.increaseOpenPosition(openPosition);
    }

    function testFuzz_Revert_increaseOpenPosition_InAuction(uint256 openPosition) public {
        // Given: The Account is in an auction.
        accountExtension.setInAuction();

        // When: The Creditor calls "increaseOpenPosition" on the Account.
        // Then: It reverts.
        vm.prank(address(creditorStable1));
        vm.expectRevert(AccountErrors.AccountInAuction.selector);
        accountExtension.increaseOpenPosition(openPosition);
    }

    function testFuzz_Revert_increaseOpenPosition_AccountUnhealthy(
        uint112 collateralValue,
        uint96 minimumMargin,
        uint256 openPosition
    ) public {
        // Given: An Account with collateral (the collateral value of stable1 is 1:1 its amount).
        collateralValue = uint112(bound(collateralValue, 0, type(uint112).max - 1));
        depositErc20InAccount(mockERC20.stable1, collateralValue, users.accountOwner, address(accountExtension));
        accountExtension.setMinimumMargin(minimumMargin);

        // And: The open position plus the minimum margin is bigger than the collateral value.
        openPosition = bound(
            openPosition,
            collateralValue > minimumMargin ? collateralValue - minimumMargin + 1 : 1,
            type(uint256).max - minimumMargin
        );

        // When: The Creditor calls "increaseOpenPosition" on the Account.
        // Then: It reverts.
        vm.prank(address(creditorStable1));
        vm.expectRevert(AccountErrors.AccountUnhealthy.selector);
        accountExtension.increaseOpenPosition(openPosition);
    }

    function testFuzz_Success_increaseOpenPosition_ZeroOpenPosition(
        uint112 collateralValue,
        uint96 minimumMargin,
        uint32 time
    ) public {
        // Given: An Account with collateral.
        collateralValue = uint112(bound(collateralValue, 0, type(uint112).max - 1));
        depositErc20InAccount(mockERC20.stable1, collateralValue, users.accountOwner, address(accountExtension));
        accountExtension.setMinimumMargin(minimumMargin);
        vm.warp(time);

        // When: The Creditor calls "increaseOpenPosition" with a zero open position.
        vm.prank(address(creditorStable1));
        uint256 accountVersion = accountExtension.increaseOpenPosition(0);

        // Then: The Account version is returned.
        assertEq(accountVersion, 5);

        // And: lastActionTimestamp is updated.
        assertEq(accountExtension.lastActionTimestamp(), time);
    }

    function testFuzz_Success_increaseOpenPosition_Healthy(
        uint112 collateralValue,
        uint96 minimumMargin,
        uint256 openPosition,
        uint32 time
    ) public {
        // Given: An Account with collateral (the collateral value of stable1 is 1:1 its amount).
        collateralValue = uint112(bound(collateralValue, uint256(minimumMargin) + 1, type(uint112).max - 1));
        depositErc20InAccount(mockERC20.stable1, collateralValue, users.accountOwner, address(accountExtension));
        accountExtension.setMinimumMargin(minimumMargin);

        // And: The open position plus the minimum margin is at most the collateral value.
        openPosition = bound(openPosition, 1, collateralValue - minimumMargin);

        // And: The oracle of stable1 is active.
        time = uint32(bound(time, block.timestamp, type(uint32).max));
        vm.warp(time);
        vm.prank(users.transmitter);
        mockOracles.stable1ToUsd.transmit(int256(rates.stable1ToUsd));

        // When: The Creditor calls "increaseOpenPosition" on the Account.
        vm.prank(address(creditorStable1));
        uint256 accountVersion = accountExtension.increaseOpenPosition(openPosition);

        // Then: The Account version is returned.
        assertEq(accountVersion, 5);

        // And: lastActionTimestamp is updated.
        assertEq(accountExtension.lastActionTimestamp(), time);
    }
}
