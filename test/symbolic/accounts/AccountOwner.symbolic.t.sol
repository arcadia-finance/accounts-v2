/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { AccountErrors, FactoryErrors } from "../../../src/libraries/Errors.sol";
import { AccountsGuard } from "../../../src/accounts/helpers/AccountsGuard.sol";
import { AccountV4 } from "../../../src/accounts/AccountV4.sol";
import { AccountV5 } from "../../../src/accounts/AccountV5.sol";
import { Factory } from "../../../src/Factory.sol";
import { Symbolic_Test } from "../Symbolic.t.sol";

/**
 * @notice Symbolic tests for the owner of an Account and the owner of its NFT.
 */
contract AccountOwner_Symbolic_Test is Symbolic_Test {
    /* //////////////////////////////////////////////////////////////
                                CONSTANTS
    ////////////////////////////////////////////////////////////// */

    bytes32 internal constant AUCTION_SLOT = bytes32(uint256(0));
    bytes32 internal constant ACCOUNT_OWNER_SLOT = bytes32(uint256(2));
    bytes32 internal constant IMPLEMENTATION_SLOT = bytes32(uint256(keccak256("eip1967.proxy.implementation")) - 1);

    /* //////////////////////////////////////////////////////////////
                                 STRUCTS
    ////////////////////////////////////////////////////////////// */

    struct State {
        address owner;
        address liquidator;
        bool inAuction;
        uint32 lastActionTimestamp;
        uint32 timestamp;
    }

    struct Transfer {
        address caller;
        address from;
        address to;
        address approved;
        bool isApprovedForAll;
    }

    /* //////////////////////////////////////////////////////////////
                             TEST CONTRACTS
    ////////////////////////////////////////////////////////////// */

    address internal account;
    address internal accountV4;
    Factory internal factory;

    /* //////////////////////////////////////////////////////////////
                                  SETUP
    ////////////////////////////////////////////////////////////// */

    function setUp() public {
        factory = new Factory(address(this));
        AccountsGuard accountsGuard = new AccountsGuard(address(this), address(factory));
        AccountV5 implementation = new AccountV5(address(factory), address(accountsGuard), address(0));
        vm.store(address(factory), bytes32(uint256(7)), bytes32(uint256(1) << 168));
        bytes32 slot = keccak256(abi.encode(1, 13));
        vm.store(address(factory), slot, toWord(address(this)));
        vm.store(address(factory), addToSlot(slot, 1), toWord(address(implementation)));
        account = factory.createAccount(0, 0, address(0));
        accountV4 = address(new AccountV4(address(factory), address(accountsGuard), address(0)));
    }

    /* //////////////////////////////////////////////////////////////
                              HELPER FUNCTIONS
    ////////////////////////////////////////////////////////////// */

    function setState(State memory state) internal {
        // Stages any owner of the account and its NFT, liquidator, auction, last action and time.
        vm.warp(state.timestamp);
        vm.store(
            account,
            AUCTION_SLOT,
            bytes32(
                uint256(uint160(state.liquidator)) << 48 | uint256(state.lastActionTimestamp) << 16
                    | uint256(toWord(state.inAuction))
            )
        );
        vm.store(account, ACCOUNT_OWNER_SLOT, toWord(state.owner));
        vm.store(address(factory), keccak256(abi.encode(1, 2)), toWord(state.owner));
    }

    function assertOwner(address owner) internal view {
        assertEq(vm.load(account, ACCOUNT_OWNER_SLOT), toWord(owner));
        assertEq(vm.load(address(factory), keccak256(abi.encode(1, 2))), toWord(owner));
    }

    function transferAccount(State memory state, Transfer memory transfer, uint256 index, bool isAccountV4) internal {
        // Stages the state and the transfer, and asserts its first failing check or the new owner.
        vm.assume(index < 4);
        vm.assume(transfer.to.code.length == 0);
        setState(state);
        vm.store(address(factory), keccak256(abi.encode(1, 4)), toWord(transfer.approved));
        vm.store(
            address(factory),
            keccak256(abi.encode(transfer.caller, keccak256(abi.encode(transfer.from, 5)))),
            toWord(transfer.isApprovedForAll)
        );

        bytes memory call_;
        if (index == 0) {
            call_ = abi.encodeWithSignature("transferFrom(address,address,uint256)", transfer.from, transfer.to, 1);
        } else if (index == 1) {
            call_ = abi.encodeWithSignature("safeTransferFrom(address,address,uint256)", transfer.from, transfer.to, 1);
        } else if (index == 2) {
            call_ = abi.encodeWithSignature(
                "safeTransferFrom(address,address,uint256,bytes)", transfer.from, transfer.to, 1, ""
            );
        } else {
            call_ = abi.encodeWithSignature(
                "safeTransferFrom(address,address,address)", transfer.from, transfer.to, account
            );
        }
        vm.prank(transfer.caller);
        (bool success, bytes memory result) = address(factory).call(call_);

        bytes memory expected;
        if (state.inAuction && !isAccountV4) {
            expected = abi.encodeWithSelector(AccountErrors.AccountInAuction.selector);
        } else if (state.timestamp <= uint256(state.lastActionTimestamp) + 300) {
            expected = abi.encodeWithSelector(AccountErrors.CoolDownPeriodNotPassed.selector);
        } else if (transfer.from != state.owner) {
            expected = toError("WRONG_FROM");
        } else if (transfer.to == address(0)) {
            expected = toError("INVALID_RECIPIENT");
        } else if (
            transfer.caller != transfer.from && !transfer.isApprovedForAll && transfer.caller != transfer.approved
        ) {
            expected = toError("NOT_AUTHORIZED");
        }
        assertEq(success, expected.length == 0);
        if (!success) assertEq(keccak256(result), keccak256(expected));

        assertOwner(success ? transfer.to : state.owner);
    }

    /* //////////////////////////////////////////////////////////////
                                  TESTS
    ////////////////////////////////////////////////////////////// */

    function prove_transferFrom_safeTransferFrom_OfAnAccountV4_KeepOneOwnerOfTheAccountAndItsNft(
        State memory state,
        Transfer memory transfer,
        uint256 index
    ) public {
        // Given: An AccountV4 with any state and approvals, a recipient without code.
        vm.store(account, IMPLEMENTATION_SLOT, toWord(accountV4));

        // When: Any caller transfers the account with one of the four functions.
        // Then: It reverts in the cool-down and without approval.
        // And: The account and its NFT have the same owner, the recipient only after a transfer.
        transferAccount(state, transfer, index, true);
    }

    function prove_transferFrom_safeTransferFrom_OfAnAccountV5_KeepOneOwnerOfTheAccountAndItsNft(
        State memory state,
        Transfer memory transfer,
        uint256 index
    ) public {
        // Given: An AccountV5 with any state and approvals, a recipient without code.
        // When: Any caller transfers the account with one of the four functions.
        // Then: It reverts in an auction, in the cool-down, and without approval.
        // And: The account and its NFT have the same owner, the recipient only after a transfer.
        transferAccount(state, transfer, index, false);
    }

    function prove_auctionBoughtIn_safeTransferAccount_KeepOneOwnerOfTheAccountAndItsNft(
        State memory state,
        address caller,
        address recipient
    ) public {
        // Given: Any owner, liquidator, auction, last action, time and recipient without code.
        vm.assume(recipient.code.length == 0);
        setState(state);

        // When: Any caller buys the account in.
        vm.prank(caller);
        (bool success, bytes memory result) = account.call(abi.encodeCall(AccountV5.auctionBoughtIn, (recipient)));

        // Then: It reverts unless the liquidator calls, and for the zero address.
        bytes memory expected;
        if (caller != state.liquidator) {
            expected = abi.encodeWithSelector(AccountErrors.OnlyLiquidator.selector);
        } else if (recipient == address(0)) {
            expected = abi.encodeWithSelector(FactoryErrors.InvalidRecipient.selector);
        }
        assertEq(success, expected.length == 0);
        if (!success) assertEq(keccak256(result), keccak256(expected));

        // And: The account and its NFT have the same owner, the recipient only after the call.
        assertOwner(success ? recipient : state.owner);
    }
}
