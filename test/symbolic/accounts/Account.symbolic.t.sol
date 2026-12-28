/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { CalleeMock } from "./CalleeMock.sol";
import { ExternalCalls_Symbolic_Test } from "./ExternalCalls.symbolic.t.sol";
import { IAccountsGuard } from "../../../src/interfaces/IAccountsGuard.sol";

/**
 * @notice Common logic of the symbolic tests of the Accounts.
 */
abstract contract Account_Symbolic_Test is ExternalCalls_Symbolic_Test {
    /* //////////////////////////////////////////////////////////////
                                CONSTANTS
    ////////////////////////////////////////////////////////////// */

    bytes32 internal constant AUCTION_SLOT = bytes32(uint256(0));
    bytes32 internal constant REGISTRY_SLOT = bytes32(uint256(1));
    bytes32 internal constant OWNER_SLOT = bytes32(uint256(2));
    bytes32 internal constant CREDITOR_SLOT = bytes32(uint256(3));
    bytes32 internal constant NUMERAIRE_SLOT = bytes32(uint256(4));
    bytes32 internal constant IMPLEMENTATION_SLOT = bytes32(uint256(keccak256("eip1967.proxy.implementation")) - 1);

    /* //////////////////////////////////////////////////////////////
                                 STRUCTS
    ////////////////////////////////////////////////////////////// */

    struct State {
        bool inAuction;
        uint8 locked;
        uint32 lastActionTimestamp;
        uint64 timestamp;
        address liquidator;
        uint96 minimumMargin;
        address registry;
        address owner;
        address creditor;
        address numeraire;
    }

    struct Assets {
        address[3] addresses;
        uint256[3] ids;
        uint256[3] amounts;
    }

    /* //////////////////////////////////////////////////////////////
                             TEST CONTRACTS
    ////////////////////////////////////////////////////////////// */

    address internal account;
    address internal accountsGuard;
    address internal creditor;
    address internal factory;
    address internal registry;

    /* //////////////////////////////////////////////////////////////
                                  SETUP
    ////////////////////////////////////////////////////////////// */

    function setUp() public virtual override {
        super.setUp();
        accountsGuard = address(new CalleeMock(address(calls)));
        creditor = address(new CalleeMock(address(calls)));
        factory = address(new CalleeMock(address(calls)));
        registry = address(new CalleeMock(address(calls)));
    }

    /* //////////////////////////////////////////////////////////////
                              HELPER FUNCTIONS
    ////////////////////////////////////////////////////////////// */

    function auctionWord(State memory state) internal pure returns (bytes32 word) {
        word = bytes32(
            uint256(uint160(state.liquidator)) << 48 | uint256(state.lastActionTimestamp) << 16 | uint256(state.locked)
                << 8 | uint256(toWord(state.inAuction))
        );
    }

    function registryWord(State memory state) internal pure returns (bytes32 word) {
        word = bytes32(uint256(uint160(state.registry)) << 96 | uint256(state.minimumMargin));
    }

    function setState(State memory state) internal {
        // Stages any value of the first five storage words, and any time.
        vm.warp(state.timestamp);
        vm.store(account, AUCTION_SLOT, auctionWord(state));
        vm.store(account, REGISTRY_SLOT, registryWord(state));
        vm.store(account, OWNER_SLOT, toWord(state.owner));
        vm.store(account, CREDITOR_SLOT, toWord(state.creditor));
        vm.store(account, NUMERAIRE_SLOT, toWord(state.numeraire));
    }

    function elementSlot(uint256 slot, uint256 index) internal pure returns (bytes32) {
        return addToSlot(keccak256(abi.encode(slot)), index);
    }

    function erc20BalanceSlot(address asset) internal pure returns (bytes32) {
        return keccak256(abi.encode(asset, 10));
    }

    function erc1155BalanceSlot(address asset, uint256 id) internal pure returns (bytes32) {
        return keccak256(abi.encode(id, keccak256(abi.encode(asset, 11))));
    }

    function isAssetManagerSlot(address owner, address assetManager) internal pure returns (bytes32) {
        return keccak256(abi.encode(assetManager, keccak256(abi.encode(owner, 13))));
    }

    function setAssets(Assets memory assets) internal {
        // Stages one stored asset of every type, with any contract, id and balance.
        assets.ids[0] = 0;
        assets.amounts[1] = 1;
        for (uint256 slot = 5; slot < 10; ++slot) {
            vm.store(account, bytes32(slot), bytes32(uint256(1)));
        }
        for (uint256 i; i < 3; ++i) {
            vm.store(account, elementSlot(5 + i, 0), toWord(assets.addresses[i]));
        }
        vm.store(account, elementSlot(8, 0), bytes32(assets.ids[1]));
        vm.store(account, elementSlot(9, 0), bytes32(assets.ids[2]));
        vm.store(account, erc20BalanceSlot(assets.addresses[0]), bytes32(assets.amounts[0]));
        vm.store(account, erc1155BalanceSlot(assets.addresses[2], assets.ids[2]), bytes32(assets.amounts[2]));
    }

    function toArrays(Assets memory assets)
        internal
        pure
        returns (address[] memory addresses, uint256[] memory ids, uint256[] memory amounts)
    {
        addresses = new address[](3);
        ids = new uint256[](3);
        amounts = new uint256[](3);
        for (uint256 i; i < 3; ++i) {
            addresses[i] = assets.addresses[i];
            ids[i] = assets.ids[i];
            amounts[i] = assets.amounts[i];
        }
    }

    function setOwner(State memory state, address caller, bool isOwner) internal view returns (address) {
        // Stages the test contract as owner and caller, or any owner and any other caller.
        if (isOwner) {
            state.owner = address(this);
            return address(this);
        }
        vm.assume(caller != state.owner);
        return caller;
    }

    function callAccount(address caller, bytes memory data) internal returns (bool success, bytes memory result) {
        vm.record();
        vm.recordLogs();
        vm.prank(caller);
        (success, result) = account.call(data);
    }

    function assertRevert(bool success, bytes memory result, bytes memory expected) internal pure {
        assertEq(success, expected.length == 0);
        if (!success) assertEq(keccak256(result), keccak256(expected));
    }

    function assertLocked(bool pauseCheck, uint256 callsLength) internal view {
        assertEq(calls.callsLength(), callsLength);
        assertCall(0, accountsGuard, 0, abi.encodeCall(IAccountsGuard.lock, (pauseCheck)));
        assertCall(callsLength - 1, accountsGuard, 0, abi.encodeCall(IAccountsGuard.unLock, ()));
    }

    function assertState(State memory state, bytes32[] memory others) internal view {
        assertEq(vm.load(account, AUCTION_SLOT), auctionWord(state));
        assertEq(vm.load(account, REGISTRY_SLOT), registryWord(state));
        assertEq(vm.load(account, OWNER_SLOT), toWord(state.owner));
        assertEq(vm.load(account, CREDITOR_SLOT), toWord(state.creditor));
        assertEq(vm.load(account, NUMERAIRE_SLOT), toWord(state.numeraire));
        bytes32[] memory slots = new bytes32[](5 + others.length);
        for (uint256 i; i < slots.length; ++i) {
            if (i < 5) slots[i] = bytes32(i);
            else slots[i] = others[i - 5];
        }
        assertWritesOnly(account, slots);
    }

    function assertState(State memory state) internal view {
        assertState(state, new bytes32[](0));
    }
}
