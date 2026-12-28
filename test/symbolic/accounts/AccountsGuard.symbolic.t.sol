/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { AccountsGuard } from "../../../src/accounts/helpers/AccountsGuard.sol";
import { AccountsMock } from "./AccountsMock.sol";
import { Owned } from "../../../lib/solmate/src/auth/Owned.sol";
import { Symbolic_Test } from "../Symbolic.t.sol";
import { Vm } from "../../../lib/forge-std/src/Vm.sol";

/**
 * @notice Symbolic tests for the contract "AccountsGuard".
 */
contract AccountsGuard_Symbolic_Test is Symbolic_Test {
    /* //////////////////////////////////////////////////////////////
                                CONSTANTS
    ////////////////////////////////////////////////////////////// */

    bytes32 internal constant OWNER_SLOT = bytes32(uint256(0));
    bytes32 internal constant GUARDIAN_SLOT = bytes32(uint256(1));

    /* //////////////////////////////////////////////////////////////
                                 STRUCTS
    ////////////////////////////////////////////////////////////// */

    struct State {
        address owner;
        address guardian;
        bool paused;
        bytes32 otherSlot;
        bytes32 otherWord;
    }

    /* //////////////////////////////////////////////////////////////
                             TEST CONTRACTS
    ////////////////////////////////////////////////////////////// */

    AccountsGuard internal accountsGuard;
    AccountsMock internal factory;

    /* //////////////////////////////////////////////////////////////
                                  SETUP
    ////////////////////////////////////////////////////////////// */

    function setUp() public {
        factory = new AccountsMock();
        accountsGuard = new AccountsGuard(address(this), address(factory));
    }

    /* //////////////////////////////////////////////////////////////
                              HELPER FUNCTIONS
    ////////////////////////////////////////////////////////////// */

    function setState(State memory state) internal {
        // Stages any owner, guardian, pause flag and one other word.
        vm.assume(uint256(state.otherSlot) > uint256(GUARDIAN_SLOT));
        vm.store(address(accountsGuard), state.otherSlot, state.otherWord);
        vm.store(
            address(accountsGuard),
            OWNER_SLOT,
            bytes32(uint256(state.paused ? 1 : 0) << 160 | uint256(uint160(state.owner)))
        );
        vm.store(address(accountsGuard), GUARDIAN_SLOT, toWord(state.guardian));
    }

    function setHolder(address holder) internal {
        // Stages a guard that is locked by any account, or by none for the zero address.
        if (holder == address(0)) return;
        factory.setAccount(holder, true);
        vm.prank(holder);
        accountsGuard.lock(false);
    }

    function assertState(State memory state) internal view {
        assertEq(
            vm.load(address(accountsGuard), OWNER_SLOT),
            bytes32(uint256(state.paused ? 1 : 0) << 160 | uint256(uint160(state.owner)))
        );
        assertEq(vm.load(address(accountsGuard), GUARDIAN_SLOT), toWord(state.guardian));
        assertEq(vm.load(address(accountsGuard), state.otherSlot), state.otherWord);
    }

    /* //////////////////////////////////////////////////////////////
                                  TESTS
    ////////////////////////////////////////////////////////////// */

    function prove_constructor_SetsTheOwnerAndTheFactoryAndNoGuardian(address owner, address arcadiaFactory) public {
        // Given: Any owner and factory.
        // When: Deploying the guard.
        AccountsGuard deployed;
        vm.recordLogs();
        try new AccountsGuard(owner, arcadiaFactory) returns (AccountsGuard accountsGuard_) {
            deployed = accountsGuard_;
        } catch { }

        // Then: They are set, nothing is paused and there is no guardian.
        assertTrue(address(deployed) != address(0));
        assertEq(address(deployed.ARCADIA_FACTORY()), arcadiaFactory);
        assertEq(vm.load(address(deployed), OWNER_SLOT), toWord(owner));
        assertEq(vm.load(address(deployed), GUARDIAN_SLOT), 0);

        // And: The owner is emitted.
        Vm.Log[] memory logs = vm.getRecordedLogs();
        assertEq(logs.length, 1);
        assertEq(logs[0].topics[0], Owned.OwnershipTransferred.selector);
        assertEq(logs[0].topics[1], 0);
        assertEq(logs[0].topics[2], toWord(owner));
    }

    function prove_owner_guardian_paused_ARCADIA_FACTORY_ReadTheirWords(State memory state) public {
        // Given: Any state.
        setState(state);

        // When: Reading it.
        // Then: Every value is its own part of its own word.
        assertEq(accountsGuard.owner(), state.owner);
        assertEq(accountsGuard.guardian(), state.guardian);
        assertEq(accountsGuard.paused(), state.paused);
        assertEq(address(accountsGuard.ARCADIA_FACTORY()), address(factory));
    }

    function prove_lock_RevertsAtItsFirstFailingCheckAndWritesNoStorage(
        State memory state,
        address[2] memory callers,
        bool isAccount,
        bool pauseCheck
    ) public {
        // Given: Any state, locked by any account or by none.
        setState(state);
        address holder = callers[0];
        factory.setAccount(callers[1], isAccount);
        setHolder(holder);
        isAccount = factory.isAccount(callers[1]);

        // When: Any caller locks it.
        vm.prank(callers[1]);
        (bool success, bytes memory result) =
            address(accountsGuard).call(abi.encodeCall(AccountsGuard.lock, (pauseCheck)));

        // Then: It reverts at its first failing check.
        bytes4 expected = pauseCheck && state.paused
            ? AccountsGuard.Paused.selector
            : holder != address(0)
                ? AccountsGuard.Reentered.selector
                : isAccount ? bytes4(0) : AccountsGuard.OnlyAccount.selector;
        assertEq(success, expected == bytes4(0));
        if (!success) assertEq(keccak256(result), keccak256(abi.encodePacked(expected)));

        // And: No storage is written.
        assertState(state);
    }

    function prove_unLock_RevertsUnlessTheHolderCallsAndWritesNoStorage(State memory state, address[2] memory callers)
        public
    {
        // Given: Any state, locked by any account or by none.
        setState(state);
        setHolder(callers[0]);

        // When: Any caller unlocks it.
        vm.prank(callers[1]);
        (bool success, bytes memory result) = address(accountsGuard).call(abi.encodeCall(AccountsGuard.unLock, ()));

        // Then: It reverts unless the caller holds it.
        assertEq(success, callers[1] == callers[0]);
        if (!success) assertEq(result, abi.encodeWithSelector(AccountsGuard.OnlyAccount.selector));

        // And: No storage is written.
        assertState(state);
    }

    function prove_unLock_LetsTheNextAccountLock(address[2] memory callers) public {
        // Given: A guard that any account locks and unlocks.
        vm.assume(callers[0] != address(0));
        setHolder(callers[0]);
        vm.prank(callers[0]);
        accountsGuard.unLock();

        // When: Any account locks it.
        factory.setAccount(callers[1], true);
        vm.prank(callers[1]);
        (bool success,) = address(accountsGuard).call(abi.encodeCall(AccountsGuard.lock, (true)));

        // Then: It does not revert.
        assertTrue(success);
    }

    function prove_changeGuardian_WritesOnlyTheGuardianForTheOwner(
        State memory state,
        address caller,
        address newGuardian
    ) public {
        // Given: Any state.
        setState(state);

        // When: Any caller changes the guardian.
        vm.recordLogs();
        vm.prank(caller);
        (bool success, bytes memory result) =
            address(accountsGuard).call(abi.encodeCall(AccountsGuard.changeGuardian, (newGuardian)));

        // Then: It reverts unless the owner calls.
        assertEq(success, caller == state.owner);
        if (!success) assertEq(result, toError("UNAUTHORIZED"));

        // And: Else only the guardian is written.
        if (success) state.guardian = newGuardian;
        assertState(state);

        // And: The change is emitted.
        Vm.Log[] memory logs = vm.getRecordedLogs();
        assertEq(logs.length, success ? 1 : 0);
        if (!success) return;
        assertEq(logs[0].topics[0], AccountsGuard.GuardianChanged.selector);
        assertEq(logs[0].topics[1], toWord(state.owner));
        assertEq(logs[0].topics[2], toWord(newGuardian));
    }

    function prove_pause_PausesOnceForTheGuardian(State memory state, address caller) public {
        // Given: Any state.
        setState(state);

        // When: Any caller pauses.
        vm.recordLogs();
        vm.prank(caller);
        (bool success, bytes memory result) = address(accountsGuard).call(abi.encodeCall(AccountsGuard.pause, ()));

        // Then: It reverts at its first failing check.
        bytes4 expected = caller != state.guardian
            ? AccountsGuard.OnlyGuardian.selector
            : state.paused ? AccountsGuard.Paused.selector : bytes4(0);
        assertEq(success, expected == bytes4(0));
        if (!success) assertEq(keccak256(result), keccak256(abi.encodePacked(expected)));

        // And: Else only the pause flag is set.
        if (success) state.paused = true;
        assertState(state);

        // And: The flag is emitted.
        Vm.Log[] memory logs = vm.getRecordedLogs();
        assertEq(logs.length, success ? 1 : 0);
        if (!success) return;
        assertEq(logs[0].topics[0], AccountsGuard.PauseFlagsUpdated.selector);
        assertEq(keccak256(logs[0].data), keccak256(abi.encode(true)));
    }

    function prove_setPauseFlag_WritesOnlyThePauseFlagForTheOwner(State memory state, address caller, bool paused)
        public
    {
        // Given: Any state.
        setState(state);

        // When: Any caller sets the pause flag.
        vm.recordLogs();
        vm.prank(caller);
        (bool success, bytes memory result) =
            address(accountsGuard).call(abi.encodeCall(AccountsGuard.setPauseFlag, (paused)));

        // Then: It reverts unless the owner calls.
        assertEq(success, caller == state.owner);
        if (!success) assertEq(result, toError("UNAUTHORIZED"));

        // And: Else only the pause flag is written.
        if (success) state.paused = paused;
        assertState(state);

        // And: The flag is emitted.
        Vm.Log[] memory logs = vm.getRecordedLogs();
        assertEq(logs.length, success ? 1 : 0);
        if (!success) return;
        assertEq(logs[0].topics[0], AccountsGuard.PauseFlagsUpdated.selector);
        assertEq(keccak256(logs[0].data), keccak256(abi.encode(paused)));
    }

    function prove_transferOwnership_WritesOnlyTheOwnerForTheOwner(State memory state, address caller, address newOwner)
        public
    {
        // Given: Any state.
        setState(state);

        // When: Any caller transfers the ownership.
        vm.recordLogs();
        vm.prank(caller);
        (bool success, bytes memory result) =
            address(accountsGuard).call(abi.encodeCall(Owned.transferOwnership, (newOwner)));

        // Then: It reverts unless the owner calls.
        assertEq(success, caller == state.owner);
        if (!success) assertEq(result, toError("UNAUTHORIZED"));

        // And: Else only the owner is written.
        if (success) state.owner = newOwner;
        assertState(state);

        // And: The new owner is emitted.
        Vm.Log[] memory logs = vm.getRecordedLogs();
        assertEq(logs.length, success ? 1 : 0);
        if (!success) return;
        assertEq(logs[0].topics[0], Owned.OwnershipTransferred.selector);
        assertEq(logs[0].topics[1], toWord(caller));
        assertEq(logs[0].topics[2], toWord(newOwner));
    }
}
