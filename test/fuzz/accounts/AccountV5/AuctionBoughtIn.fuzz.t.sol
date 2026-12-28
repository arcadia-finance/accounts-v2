/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { AccountErrors } from "../../../../src/libraries/Errors.sol";
import { AccountsGuard } from "../../../../src/accounts/helpers/AccountsGuard.sol";
import { AccountV5_Fuzz_Test } from "./_AccountV5.fuzz.t.sol";
import { BadERC721TokenReceiver } from "../../../utils/mocks/BadERC721TokenReceiver.sol";
import { ERC721TokenReceiver } from "../../../../lib/solmate/src/tokens/ERC721.sol";
import { FactoryErrors } from "../../../../src/libraries/Errors.sol";

/**
 * @notice Fuzz tests for the "auctionBoughtIn" of contract "AccountV5".
 */
contract AuctionBoughtIn_AccountV5_Fuzz_Test is AccountV5_Fuzz_Test {
    /* ///////////////////////////////////////////////////////////////
                              SETUP
    /////////////////////////////////////////////////////////////// */

    function setUp() public override {
        AccountV5_Fuzz_Test.setUp();
    }

    /*//////////////////////////////////////////////////////////////
                              TESTS
    //////////////////////////////////////////////////////////////*/

    function testFuzz_Revert_auctionBoughtIn_nonLiquidator(address nonLiquidator, address recipient) public {
        vm.assume(nonLiquidator != accountExtension.liquidator());

        vm.prank(nonLiquidator);
        vm.expectRevert(AccountErrors.OnlyLiquidator.selector);
        accountExtension.auctionBoughtIn(recipient);
    }

    function testFuzz_Revert_auctionBoughtIn_Reentered(address recipient) public {
        // Reentrancy guard is in locked state.
        accountsGuard.setAccount(address(1));

        vm.prank(accountExtension.liquidator());
        vm.expectRevert(AccountsGuard.Reentered.selector);
        accountExtension.auctionBoughtIn(recipient);
    }

    function testFuzz_Revert_auctionBoughtIn_InvalidRecipient(bool zeroAddress) public {
        // Given: The recipient is the zero address or the Account itself.
        address recipient = zeroAddress ? address(0) : address(accountExtension);

        // When: The Liquidator calls "auctionBoughtIn" on the Account.
        // Then: It reverts.
        vm.prank(accountExtension.liquidator());
        vm.expectRevert(FactoryErrors.InvalidRecipient.selector);
        accountExtension.auctionBoughtIn(recipient);
    }

    function testFuzz_Revert_auctionBoughtIn_UnsafeRecipient(bytes4 response) public {
        // Given: A recipient that does not return the selector of onERC721Received.
        vm.assume(response != ERC721TokenReceiver.onERC721Received.selector);
        address recipient = address(new BadERC721TokenReceiver());
        vm.mockCall(
            recipient, abi.encodeWithSelector(ERC721TokenReceiver.onERC721Received.selector), abi.encode(response)
        );

        // When: The Liquidator calls "auctionBoughtIn" on the Account.
        // Then: It reverts.
        vm.prank(accountExtension.liquidator());
        vm.expectRevert(FactoryErrors.UnsafeRecipient.selector);
        accountExtension.auctionBoughtIn(recipient);
    }

    function testFuzz_Success_auctionBoughtIn_Paused(address recipient) public canReceiveERC721(recipient) {
        // Given: The recipient is not the Account itself.
        vm.assume(recipient != address(accountExtension));

        // And: The Accounts Guard is paused.
        vm.prank(users.owner);
        accountsGuard.setPauseFlag(true);

        // When: The Liquidator calls "auctionBoughtIn" on the Account.
        vm.prank(accountExtension.liquidator());
        accountExtension.auctionBoughtIn(recipient);

        // Then: Ownership of the Account is transferred to the recipient.
        assertEq(accountExtension.owner(), recipient);
    }

    function testFuzz_Success_auctionBoughtIn(address recipient) public canReceiveERC721(recipient) {
        // Given: An Account.
        uint256 id = factory.accountIndex(address(accountExtension));

        // And: recipient is not the account itself.
        vm.assume(recipient != address(accountExtension));

        // When: The Liquidator calls auctionBoughtIn.
        vm.prank(accountExtension.liquidator());
        accountExtension.auctionBoughtIn(recipient);

        // Then: Ownership of the Account is transferred to the recipient.
        assertEq(accountExtension.owner(), recipient);
        assertEq(factory.ownerOf(id), recipient);
    }

    function testFuzz_Success_auctionBoughtIn_WithinCoolDown(
        address recipient,
        uint32 lastActionTimestamp,
        uint256 timePassed
    ) public canReceiveERC721(recipient) {
        // Given: The recipient is not the Account itself.
        vm.assume(recipient != address(accountExtension));

        // And: The cool-down period of the last action did not pass.
        accountExtension.setLastActionTimestamp(lastActionTimestamp);
        timePassed = bound(timePassed, 0, accountExtension.getCoolDownPeriod());
        vm.warp(lastActionTimestamp + timePassed);

        // When: The Liquidator calls "auctionBoughtIn" on the Account.
        vm.prank(accountExtension.liquidator());
        accountExtension.auctionBoughtIn(recipient);

        // Then: Ownership of the Account is transferred to the recipient.
        assertEq(accountExtension.owner(), recipient);
    }
}
