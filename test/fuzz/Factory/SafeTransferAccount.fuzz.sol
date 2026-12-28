/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { BadERC721TokenReceiver } from "../../utils/mocks/BadERC721TokenReceiver.sol";
import { ERC721, ERC721TokenReceiver } from "../../../lib/solmate/src/tokens/ERC721.sol";
import { Factory_Fuzz_Test } from "./_Factory.fuzz.t.sol";
import { FactoryErrors } from "../../../src/libraries/Errors.sol";

/**
 * @notice Fuzz tests for the functions "safeTransferAccount" of contract "Factory".
 */
contract SafeTransferAccount_Factory_Fuzz_Test is Factory_Fuzz_Test {
    /* ///////////////////////////////////////////////////////////////
                              SETUP
    /////////////////////////////////////////////////////////////// */

    function setUp() public override {
        Factory_Fuzz_Test.setUp();
    }

    /*//////////////////////////////////////////////////////////////
                              TESTS
    //////////////////////////////////////////////////////////////*/
    function testFuzz_Revert_safeTransferAccount_ToZeroAddress(address sender) public {
        vm.prank(sender);
        vm.expectRevert(FactoryErrors.InvalidRecipient.selector);
        factory.safeTransferAccount(address(0));
    }

    function testFuzz_Revert_safeTransferAccount_ToAccount() public {
        vm.prank(address(account));
        vm.expectRevert(FactoryErrors.InvalidRecipient.selector);
        factory.safeTransferAccount(address(account));
    }

    function testFuzz_Revert_safeTransferAccount_NonAccount(address sender, address to) public {
        vm.assume(to != address(0));
        vm.assume(to != address(account));
        vm.assume(to != sender);
        vm.assume(sender != address(account));

        vm.prank(sender);
        vm.expectRevert(FactoryErrors.OnlyAccount.selector);
        factory.safeTransferAccount(to);
    }

    function testFuzz_Revert_safeTransferAccount_UnsafeRecipient(bytes4 response) public {
        // Given: A contract that does not return the selector of onERC721Received.
        vm.assume(response != ERC721TokenReceiver.onERC721Received.selector);
        BadERC721TokenReceiver contract_ = new BadERC721TokenReceiver();
        vm.mockCall(
            address(contract_),
            abi.encodeWithSelector(ERC721TokenReceiver.onERC721Received.selector),
            abi.encode(response)
        );

        // When: The Account is transferred to the contract.
        // Then: The transaction reverts with UnsafeRecipient
        vm.prank(address(account));
        vm.expectRevert(FactoryErrors.UnsafeRecipient.selector);
        factory.safeTransferAccount(address(contract_));
    }

    function testFuzz_Success_safeTransferAccount(address to, address approved) public canReceiveERC721(to) {
        vm.assume(to != users.accountOwner);
        vm.assume(to != address(0));
        vm.assume(to != address(account));

        uint256 balanceOwnerBefore = factory.balanceOf(users.accountOwner);
        uint256 balanceToBefore = factory.balanceOf(to);
        uint256 id = factory.accountIndex(address(account));
        vm.prank(users.accountOwner);
        factory.approve(approved, id);

        vm.prank(address(account));
        vm.expectEmit();
        emit ERC721.Transfer(users.accountOwner, to, id);
        factory.safeTransferAccount(to);

        assertEq(factory.ownerOfAccount(address(account)), to);
        assertEq(factory.balanceOf(users.accountOwner), balanceOwnerBefore - 1);
        assertEq(factory.balanceOf(to), balanceToBefore + 1);
        assertEq(factory.getApproved(id), address(0));
    }

    function testFuzz_Success_safeTransferAccount_ToContract() public {
        uint256 id = factory.accountIndex(address(account));

        // Given: A contract that returns the selector of onERC721Received.
        address to = address(new BadERC721TokenReceiver());
        bytes memory receivedCall =
            abi.encodeCall(ERC721TokenReceiver.onERC721Received, (address(account), users.accountOwner, id, ""));
        vm.mockCall(to, receivedCall, abi.encode(ERC721TokenReceiver.onERC721Received.selector));

        // When: The Account is transferred to the contract.
        // Then: The contract is called.
        vm.expectCall(to, receivedCall);
        vm.prank(address(account));
        factory.safeTransferAccount(to);

        // And: The contract is the owner of the Account.
        assertEq(factory.ownerOf(id), to);
    }
}
