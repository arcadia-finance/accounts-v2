/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { AccountErrors } from "../../../src/libraries/Errors.sol";
import { AccountV5 } from "../../../src/accounts/AccountV5.sol";
import { AccountV5Extension } from "../../utils/extensions/AccountV5Extension.sol";
import { BadERC721TokenReceiver } from "../../utils/mocks/BadERC721TokenReceiver.sol";
import { ERC721, ERC721TokenReceiver } from "../../../lib/solmate/src/tokens/ERC721.sol";
import { Factory_Fuzz_Test } from "./_Factory.fuzz.t.sol";
import { FactoryErrors } from "../../../src/libraries/Errors.sol";
import { stdError } from "../../../lib/forge-std/src/StdError.sol";

/**
 * @notice Fuzz tests for the functions "(safe)TransferFrom" of contract "Factory".
 */
contract TransferFrom_Factory_Fuzz_Test is Factory_Fuzz_Test {
    /* ///////////////////////////////////////////////////////////////
                             VARIABLES
    /////////////////////////////////////////////////////////////// */

    AccountV5 internal otherAccount;
    uint256 internal coolDownPeriod;

    /* ///////////////////////////////////////////////////////////////
                              SETUP
    /////////////////////////////////////////////////////////////// */

    function setUp() public override {
        Factory_Fuzz_Test.setUp();

        AccountV5Extension account_ = new AccountV5Extension(address(factory), address(accountsGuard), address(0));
        coolDownPeriod = account_.getCoolDownPeriod();

        // Given: More than one Account is deployed.
        vm.prank(users.accountOwner);
        otherAccount = AccountV5(factory.createAccount(1001, 5, address(0)));
    }

    /*//////////////////////////////////////////////////////////////
                          HELPER FUNCTIONS
    //////////////////////////////////////////////////////////////*/

    function coolDownPeriodPassed(address account_, uint32 lastActionTimestamp, uint32 timePassed) public {
        AccountV5 _account_ = AccountV5(account_);
        // forge-lint: disable-next-item(unsafe-typecast)
        timePassed = uint32(bound(timePassed, coolDownPeriod + 1, type(uint32).max));

        vm.warp(lastActionTimestamp);

        // Update the lastActionTimestamp.
        vm.prank(_account_.owner());
        _account_.withdraw(new address[](0), new uint256[](0), new uint256[](0));

        vm.warp(uint256(lastActionTimestamp) + timePassed);
    }

    /*//////////////////////////////////////////////////////////////
                              TESTS
    //////////////////////////////////////////////////////////////*/
    function testFuzz_Revert_SFT1_ToZeroAddress(
        address owner,
        uint32 salt,
        uint32 lastActionTimestamp,
        uint32 timePassed
    ) public {
        // Given: No Account is deployed with the same salt.
        salt = uint32(bound(salt, 1002, type(uint32).max));
        vm.assume(owner != address(0));

        vm.broadcast(owner);
        address newAccount = factory.createAccount(salt, 5, address(0));

        coolDownPeriodPassed(newAccount, lastActionTimestamp, timePassed);

        vm.prank(owner);
        vm.expectRevert("INVALID_RECIPIENT");
        factory.safeTransferFrom(owner, address(0), newAccount);
    }

    function testFuzz_Revert_SFT1_ToAccount(address owner, uint32 salt, uint32 lastActionTimestamp, uint32 timePassed)
        public
    {
        // Given: No Account is deployed with the same salt.
        salt = uint32(bound(salt, 1002, type(uint32).max));
        vm.assume(owner != address(0));

        vm.broadcast(owner);
        address newAccount = factory.createAccount(salt, 5, address(0));

        coolDownPeriodPassed(newAccount, lastActionTimestamp, timePassed);

        vm.prank(owner);
        vm.expectRevert(FactoryErrors.InvalidRecipient.selector);
        factory.safeTransferFrom(owner, newAccount, newAccount);
    }

    function testFuzz_Revert_SFT1_CallerNotOwner(
        address owner,
        address caller,
        address to,
        uint32 salt,
        uint32 lastActionTimestamp,
        uint32 timePassed
    ) public {
        // Given: No Account is deployed with the same salt.
        salt = uint32(bound(salt, 1002, type(uint32).max));
        vm.assume(owner != address(0));
        vm.assume(owner != caller);
        vm.assume(caller != address(0));
        vm.assume(to != address(0));

        vm.broadcast(owner);
        address newAccount = factory.createAccount(salt, 5, address(0));

        vm.assume(to != newAccount);

        coolDownPeriodPassed(newAccount, lastActionTimestamp, timePassed);

        vm.prank(caller);
        vm.expectRevert("NOT_AUTHORIZED");
        factory.safeTransferFrom(owner, to, newAccount);
    }

    function testFuzz_Revert_SFT2_ZeroId(address sender, address from, address to) public {
        // Given: An id that is zero.
        uint256 id = 0;

        // When: sender transfers the id.
        // Then: It reverts.
        vm.prank(sender);
        vm.expectRevert(stdError.arithmeticError);
        factory.safeTransferFrom(from, to, id);
    }

    function testFuzz_Revert_SFT2_NonExistingId(address sender, address from, address to, uint256 id) public {
        // Given: An id that is bigger than the number of Accounts.
        id = bound(id, factory.allAccountsLength() + 1, type(uint256).max);

        // When: sender transfers the id.
        // Then: It reverts.
        vm.prank(sender);
        vm.expectRevert(stdError.indexOOBError);
        factory.safeTransferFrom(from, to, id);
    }

    function testFuzz_Revert_SFT2_ToZeroAddress(
        address owner,
        uint32 salt,
        uint32 lastActionTimestamp,
        uint32 timePassed
    ) public {
        // Given: No Account is deployed with the same salt.
        salt = uint32(bound(salt, 1002, type(uint32).max));
        vm.assume(owner != address(0));

        vm.broadcast(owner);
        address newAccount = factory.createAccount(salt, 5, address(0));

        coolDownPeriodPassed(newAccount, lastActionTimestamp, timePassed);

        uint256 latestId = factory.allAccountsLength();
        vm.prank(owner);
        vm.expectRevert("INVALID_RECIPIENT");
        factory.safeTransferFrom(owner, address(0), latestId);
    }

    function testFuzz_Revert_SFT2_InvalidRecipient(
        address owner,
        uint32 salt,
        uint32 lastActionTimestamp,
        uint32 timePassed
    ) public {
        // Given: No Account is deployed with the same salt.
        salt = uint32(bound(salt, 1002, type(uint32).max));
        vm.assume(owner != address(0));

        vm.broadcast(owner);
        address newAccount = factory.createAccount(salt, 5, address(0));

        coolDownPeriodPassed(newAccount, lastActionTimestamp, timePassed);

        uint256 latestId = factory.allAccountsLength();
        vm.prank(owner);
        vm.expectRevert(FactoryErrors.InvalidRecipient.selector);
        factory.safeTransferFrom(owner, newAccount, latestId);
    }

    function testFuzz_Revert_SFT2_CallerNotOwner(
        address owner,
        address caller,
        address to,
        uint32 salt,
        uint32 lastActionTimestamp,
        uint32 timePassed
    ) public {
        // Given: No Account is deployed with the same salt.
        salt = uint32(bound(salt, 1002, type(uint32).max));
        vm.assume(owner != address(0));
        vm.assume(owner != caller);
        vm.assume(caller != address(0));
        vm.assume(to != address(0));

        vm.broadcast(owner);
        address newAccount = factory.createAccount(salt, 5, address(0));

        vm.assume(to != newAccount);

        coolDownPeriodPassed(newAccount, lastActionTimestamp, timePassed);

        uint256 latestId = factory.allAccountsLength();
        vm.prank(caller);
        vm.expectRevert("NOT_AUTHORIZED");
        factory.safeTransferFrom(owner, to, latestId);
    }

    function testFuzz_Revert_SFT3_ZeroId(address sender, address from, address to, bytes calldata data) public {
        // Given: An id that is zero.
        uint256 id = 0;

        // When: sender transfers the id.
        // Then: It reverts.
        vm.prank(sender);
        vm.expectRevert(stdError.arithmeticError);
        factory.safeTransferFrom(from, to, id, data);
    }

    function testFuzz_Revert_SFT3_NonExistingId(
        address sender,
        address from,
        address to,
        uint256 id,
        bytes calldata data
    ) public {
        // Given: An id that is bigger than the number of Accounts.
        id = bound(id, factory.allAccountsLength() + 1, type(uint256).max);

        // When: sender transfers the id.
        // Then: It reverts.
        vm.prank(sender);
        vm.expectRevert(stdError.indexOOBError);
        factory.safeTransferFrom(from, to, id, data);
    }

    function testFuzz_Revert_SFT3_ToZeroAddress(
        address owner,
        uint32 salt,
        uint32 lastActionTimestamp,
        uint32 timePassed
    ) public {
        // Given: No Account is deployed with the same salt.
        salt = uint32(bound(salt, 1002, type(uint32).max));
        vm.assume(owner != address(0));

        vm.broadcast(owner);
        address newAccount = factory.createAccount(salt, 5, address(0));

        coolDownPeriodPassed(newAccount, lastActionTimestamp, timePassed);

        uint256 latestId = factory.allAccountsLength();
        vm.prank(owner);
        vm.expectRevert("INVALID_RECIPIENT");
        factory.safeTransferFrom(owner, address(0), latestId, "");
    }

    function testFuzz_Revert_SFT3_ToAccount(address owner, uint32 salt, uint32 lastActionTimestamp, uint32 timePassed)
        public
    {
        // Given: No Account is deployed with the same salt.
        salt = uint32(bound(salt, 1002, type(uint32).max));
        vm.assume(owner != address(0));

        vm.broadcast(owner);
        address newAccount = factory.createAccount(salt, 5, address(0));

        coolDownPeriodPassed(newAccount, lastActionTimestamp, timePassed);

        uint256 latestId = factory.allAccountsLength();
        vm.prank(owner);
        vm.expectRevert(FactoryErrors.InvalidRecipient.selector);
        factory.safeTransferFrom(owner, newAccount, latestId, "");
    }

    function testFuzz_Revert_SFT3_CallerNotOwner(
        address owner,
        address caller,
        address to,
        uint32 salt,
        uint32 lastActionTimestamp,
        uint32 timePassed
    ) public {
        // Given: No Account is deployed with the same salt.
        salt = uint32(bound(salt, 1002, type(uint32).max));
        vm.assume(owner != address(0));
        vm.assume(owner != caller);
        vm.assume(caller != address(0));
        vm.assume(to != address(0));

        vm.broadcast(owner);
        address newAccount = factory.createAccount(salt, 5, address(0));

        vm.assume(to != newAccount);

        coolDownPeriodPassed(newAccount, lastActionTimestamp, timePassed);

        uint256 latestId = factory.allAccountsLength();
        vm.prank(caller);
        vm.expectRevert("NOT_AUTHORIZED");
        factory.safeTransferFrom(owner, to, latestId, "");
    }

    function testFuzz_Revert_TransferFrom_ToZeroAddress(
        address owner,
        uint32 salt,
        uint32 lastActionTimestamp,
        uint32 timePassed
    ) public {
        // Given: No Account is deployed with the same salt.
        salt = uint32(bound(salt, 1002, type(uint32).max));
        vm.assume(owner != address(0));

        vm.broadcast(owner);
        address newAccount = factory.createAccount(salt, 5, address(0));

        coolDownPeriodPassed(newAccount, lastActionTimestamp, timePassed);

        uint256 latestId = factory.allAccountsLength();
        vm.prank(owner);
        vm.expectRevert("INVALID_RECIPIENT");
        // forge-lint: disable-next-line(erc20-unchecked-transfer)
        factory.transferFrom(owner, address(0), latestId);
    }

    function testFuzz_Revert_TransferFrom_ToAccount(
        address owner,
        uint32 salt,
        uint32 lastActionTimestamp,
        uint32 timePassed
    ) public {
        // Given: No Account is deployed with the same salt.
        salt = uint32(bound(salt, 1002, type(uint32).max));
        vm.assume(owner != address(0));

        vm.broadcast(owner);
        address newAccount = factory.createAccount(salt, 5, address(0));

        coolDownPeriodPassed(newAccount, lastActionTimestamp, timePassed);

        uint256 latestId = factory.allAccountsLength();
        vm.prank(owner);
        vm.expectRevert(FactoryErrors.InvalidRecipient.selector);
        // forge-lint: disable-next-line(erc20-unchecked-transfer)
        factory.transferFrom(owner, newAccount, latestId);
    }

    function testFuzz_Revert_TransferFrom_CallerNotOwner(
        address owner,
        address caller,
        address to,
        uint32 salt,
        uint32 lastActionTimestamp,
        uint32 timePassed
    ) public {
        // Given: No Account is deployed with the same salt.
        salt = uint32(bound(salt, 1002, type(uint32).max));
        vm.assume(owner != address(0));
        vm.assume(owner != caller);
        vm.assume(caller != address(0));
        vm.assume(to != address(0));

        vm.broadcast(owner);
        address newAccount = factory.createAccount(salt, 5, address(0));

        vm.assume(to != newAccount);

        coolDownPeriodPassed(newAccount, lastActionTimestamp, timePassed);

        uint256 latestId = factory.allAccountsLength();
        vm.prank(caller);
        vm.expectRevert("NOT_AUTHORIZED");
        // forge-lint: disable-next-line(erc20-unchecked-transfer)
        factory.transferFrom(owner, to, latestId);
    }

    function testFuzz_Revert_SFT1_NonAccount(address sender, address from, address to, address nonAccount) public {
        // Given: An address that is not an Account.
        vm.assume(!factory.isAccount(nonAccount));
        vm.assume(to != nonAccount);

        // When: sender transfers the address.
        // Then: It reverts.
        vm.prank(sender);
        vm.expectRevert(stdError.arithmeticError);
        factory.safeTransferFrom(from, to, nonAccount);
    }

    function testFuzz_Revert_TransferFrom_ZeroId(address sender, address from, address to) public {
        // Given: An id that is zero.
        uint256 id = 0;

        // When: sender transfers the id.
        // Then: It reverts.
        vm.prank(sender);
        vm.expectRevert(stdError.arithmeticError);
        // forge-lint: disable-next-line(erc20-unchecked-transfer)
        factory.transferFrom(from, to, id);
    }

    function testFuzz_Revert_TransferFrom_NonExistingId(address sender, address from, address to, uint256 id) public {
        // Given: An id that is bigger than the number of Accounts.
        id = bound(id, factory.allAccountsLength() + 1, type(uint256).max);

        // When: sender transfers the id.
        // Then: It reverts.
        vm.prank(sender);
        vm.expectRevert(stdError.indexOOBError);
        // forge-lint: disable-next-line(erc20-unchecked-transfer)
        factory.transferFrom(from, to, id);
    }

    function testFuzz_Revert_transferAccount_CoolDownPeriodNotPassed(
        uint8 method,
        address to,
        uint32 lastActionTimestamp,
        uint256 timePassed,
        bytes calldata data
    ) public {
        vm.assume(to != address(account));
        uint256 id = factory.accountIndex(address(account));

        // Given: accountOwner did an action with the Account.
        vm.warp(lastActionTimestamp);
        vm.prank(users.accountOwner);
        account.withdraw(new address[](0), new uint256[](0), new uint256[](0));

        // And: The cool-down period did not pass.
        timePassed = bound(timePassed, 0, coolDownPeriod);
        vm.warp(lastActionTimestamp + timePassed);

        // When: accountOwner transfers the Account.
        // Then: It reverts.
        vm.prank(users.accountOwner);
        vm.expectRevert(AccountErrors.CoolDownPeriodNotPassed.selector);
        transferAccount(method, users.accountOwner, to, address(account), id, data);
    }

    function testFuzz_Revert_transferAccount_InAuction(
        uint8 method,
        address to,
        uint256 openDebt,
        address liquidationInitiator,
        bytes calldata data
    ) public {
        vm.assume(to != address(account));
        uint256 id = factory.accountIndex(address(account));

        // Given: An Account with an open position.
        vm.prank(users.accountOwner);
        account.openMarginAccount(address(creditorStable1));
        openDebt = bound(openDebt, 1, type(uint256).max - account.minimumMargin());
        creditorStable1.setOpenPosition(address(account), openDebt);

        // And: The Account is in an auction.
        vm.prank(account.liquidator());
        account.startLiquidation(liquidationInitiator);

        // When: accountOwner transfers the Account.
        // Then: It reverts.
        vm.prank(users.accountOwner);
        vm.expectRevert(AccountErrors.AccountInAuction.selector);
        transferAccount(method, users.accountOwner, to, address(account), id, data);
    }

    function testFuzz_Revert_transferAccount_FromNotOwner(
        uint8 method,
        address from,
        address to,
        uint32 lastActionTimestamp,
        uint32 timePassed,
        bytes calldata data
    ) public {
        vm.assume(to != address(account));
        uint256 id = factory.accountIndex(address(account));

        // Given: "from" is not the owner of the Account.
        vm.assume(from != users.accountOwner);

        // And: The cool-down period did pass.
        coolDownPeriodPassed(address(account), lastActionTimestamp, timePassed);

        // When: accountOwner transfers the Account.
        // Then: It reverts.
        vm.prank(users.accountOwner);
        vm.expectRevert("WRONG_FROM");
        transferAccount(method, from, to, address(account), id, data);
    }

    function testFuzz_Revert_safeTransferFrom_UnsafeRecipient(
        uint8 method,
        bytes4 response,
        uint32 lastActionTimestamp,
        uint32 timePassed,
        bytes calldata data
    ) public {
        method = uint8(bound(method, 0, 2));
        uint256 id = factory.accountIndex(address(account));

        // Given: A contract that does not return the selector of onERC721Received.
        vm.assume(response != ERC721TokenReceiver.onERC721Received.selector);
        BadERC721TokenReceiver to = new BadERC721TokenReceiver();
        vm.mockCall(
            address(to), abi.encodeWithSelector(ERC721TokenReceiver.onERC721Received.selector), abi.encode(response)
        );

        // And: The cool-down period did pass.
        coolDownPeriodPassed(address(account), lastActionTimestamp, timePassed);

        // When: accountOwner transfers the Account to the contract.
        // Then: It reverts.
        vm.prank(users.accountOwner);
        vm.expectRevert("UNSAFE_RECIPIENT");
        transferAccount(method, users.accountOwner, address(to), address(account), id, data);
    }

    function testFuzz_Success_transferAccount_NotByOwner(
        uint8 method,
        bool isOperator,
        address caller,
        address to,
        uint32 lastActionTimestamp,
        uint32 timePassed,
        bytes calldata data
    ) public canReceiveERC721(to) {
        vm.assume(to != address(0));
        vm.assume(to != address(account));
        vm.assume(to != users.accountOwner);
        vm.assume(caller != users.accountOwner);
        uint256 id = factory.accountIndex(address(account));

        // Given: The caller is approved for the Account, or for all Accounts of accountOwner.
        vm.prank(users.accountOwner);
        if (isOperator) factory.setApprovalForAll(caller, true);
        else factory.approve(caller, id);

        // And: The cool-down period did pass.
        coolDownPeriodPassed(address(account), lastActionTimestamp, timePassed);
        uint256 balanceOwner = factory.balanceOf(users.accountOwner);
        uint256 balanceTo = factory.balanceOf(to);

        // When: The caller transfers the Account.
        // Then: The correct event is emitted.
        vm.prank(caller);
        vm.expectEmit(address(factory));
        emit ERC721.Transfer(users.accountOwner, to, id);
        transferAccount(method, users.accountOwner, to, address(account), id, data);

        // And: Factory and Account have the same new owner.
        assertEq(factory.ownerOf(id), to);
        assertEq(account.owner(), to);
        assertEq(factory.balanceOf(users.accountOwner), balanceOwner - 1);
        assertEq(factory.balanceOf(to), balanceTo + 1);

        // And: The approval for the Account is removed.
        assertEq(factory.getApproved(id), address(0));
    }

    function testFuzz_Success_safeTransferFrom_ToContract(
        uint8 method,
        uint32 lastActionTimestamp,
        uint32 timePassed,
        bytes calldata data
    ) public {
        method = uint8(bound(method, 0, 2));
        uint256 id = factory.accountIndex(address(account));

        // Given: A contract that returns the selector of onERC721Received.
        address to = address(new BadERC721TokenReceiver());
        bytes memory receivedCall = abi.encodeCall(
            ERC721TokenReceiver.onERC721Received,
            (users.accountOwner, users.accountOwner, id, method == 2 ? data : bytes(""))
        );
        vm.mockCall(to, receivedCall, abi.encode(ERC721TokenReceiver.onERC721Received.selector));

        // And: The cool-down period did pass.
        coolDownPeriodPassed(address(account), lastActionTimestamp, timePassed);

        // When: accountOwner transfers the Account to the contract.
        // Then: The contract is called.
        vm.expectCall(to, receivedCall);
        vm.prank(users.accountOwner);
        transferAccount(method, users.accountOwner, to, address(account), id, data);

        // And: The contract is the owner of the Account.
        assertEq(factory.ownerOf(id), to);
        assertEq(account.owner(), to);
    }

    function testFuzz_Success_TransferFrom_ToContractWithoutReceiver(uint32 lastActionTimestamp, uint32 timePassed)
        public
    {
        uint256 id = factory.accountIndex(address(account));

        // Given: A contract that does not return the selector of onERC721Received.
        address to = address(new BadERC721TokenReceiver());

        // And: The cool-down period did pass.
        coolDownPeriodPassed(address(account), lastActionTimestamp, timePassed);

        // When: accountOwner transfers the Account to the contract.
        vm.prank(users.accountOwner);
        // forge-lint: disable-next-line(erc20-unchecked-transfer)
        factory.transferFrom(users.accountOwner, to, id);

        // Then: The contract is the owner of the Account.
        assertEq(factory.ownerOf(id), to);
        assertEq(account.owner(), to);
    }

    function testFuzz_Success_STF1(
        address owner,
        address to,
        uint32 salt,
        uint32 lastActionTimestamp,
        uint32 timePassed
    ) public canReceiveERC721(to) {
        // Given: No Account is deployed with the same salt.
        salt = uint32(bound(salt, 1002, type(uint32).max));
        vm.assume(owner != address(0));

        vm.broadcast(owner);
        address newAccount = factory.createAccount(salt, 5, address(0));

        coolDownPeriodPassed(newAccount, lastActionTimestamp, timePassed);

        vm.prank(owner);
        factory.safeTransferFrom(owner, to, newAccount);

        assertEq(factory.ownerOfAccount(newAccount), to);
        assertEq(AccountV5(newAccount).owner(), to);
        assertEq(account.owner(), users.accountOwner);
        assertEq(otherAccount.owner(), users.accountOwner);
    }

    function testFuzz_Success_SFT2(
        address owner,
        address to,
        uint32 salt,
        uint32 lastActionTimestamp,
        uint32 timePassed
    ) public canReceiveERC721(to) {
        // Given: No Account is deployed with the same salt.
        salt = uint32(bound(salt, 1002, type(uint32).max));
        vm.assume(owner != address(0));

        vm.broadcast(owner);
        address newAccount = factory.createAccount(salt, 5, address(0));

        vm.assume(to != newAccount);

        coolDownPeriodPassed(newAccount, lastActionTimestamp, timePassed);

        uint256 latestId = factory.allAccountsLength();
        vm.prank(owner);
        factory.safeTransferFrom(owner, to, latestId);

        assertEq(factory.ownerOfAccount(newAccount), to);
        assertEq(AccountV5(newAccount).owner(), to);
        assertEq(account.owner(), users.accountOwner);
        assertEq(otherAccount.owner(), users.accountOwner);
    }

    function testFuzz_Success_SFT3(
        address owner,
        address to,
        uint32 salt,
        uint32 lastActionTimestamp,
        uint32 timePassed
    ) public canReceiveERC721(to) {
        // Given: No Account is deployed with the same salt.
        salt = uint32(bound(salt, 1002, type(uint32).max));
        vm.assume(owner != address(0));

        vm.broadcast(owner);
        address newAccount = factory.createAccount(salt, 5, address(0));

        vm.assume(to != newAccount);

        coolDownPeriodPassed(newAccount, lastActionTimestamp, timePassed);

        uint256 latestId = factory.allAccountsLength();
        vm.prank(owner);
        factory.safeTransferFrom(owner, to, latestId, "");

        assertEq(factory.ownerOfAccount(newAccount), to);
        assertEq(AccountV5(newAccount).owner(), to);
        assertEq(account.owner(), users.accountOwner);
        assertEq(otherAccount.owner(), users.accountOwner);
    }

    function testFuzz_Success_TransferFrom(
        address owner,
        address to,
        uint32 salt,
        uint32 lastActionTimestamp,
        uint32 timePassed
    ) public canReceiveERC721(to) {
        // Given: No Account is deployed with the same salt.
        salt = uint32(bound(salt, 1002, type(uint32).max));
        vm.assume(owner != address(0));

        vm.broadcast(owner);
        address newAccount = factory.createAccount(salt, 5, address(0));

        vm.assume(to != newAccount);

        coolDownPeriodPassed(newAccount, lastActionTimestamp, timePassed);

        uint256 latestId = factory.allAccountsLength();
        vm.prank(owner);
        // forge-lint: disable-next-line(erc20-unchecked-transfer)
        factory.transferFrom(owner, to, latestId);

        assertEq(factory.ownerOfAccount(newAccount), to);
        assertEq(AccountV5(newAccount).owner(), to);
        assertEq(account.owner(), users.accountOwner);
        assertEq(otherAccount.owner(), users.accountOwner);
    }
}
