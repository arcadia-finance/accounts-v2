/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { BaseGuardian } from "../../../src/guardians/BaseGuardian.sol";
import { GuardianErrors } from "../../../src/libraries/Errors.sol";
import { RegistryGuardian } from "../../../src/guardians/RegistryGuardian.sol";
import { RegistryGuardianExtension } from "../../utils/extensions/RegistryGuardianExtension.sol";
import { Symbolic_Test } from "../Symbolic.t.sol";

/**
 * @notice Symbolic tests for the abstract contracts "BaseGuardian" and "RegistryGuardian".
 */
contract RegistryGuardian_Symbolic_Test is Symbolic_Test {
    /* //////////////////////////////////////////////////////////////
                                 STRUCTS
    ////////////////////////////////////////////////////////////// */

    struct GuardianState {
        address caller;
        address owner;
        address guardian;
        uint96 pauseTimestamp;
        bool withdrawPaused;
        bool depositPaused;
        uint96 timestamp;
        bytes32 otherSlot;
        bytes32 otherWord;
    }

    /* //////////////////////////////////////////////////////////////
                             TEST CONTRACTS
    ////////////////////////////////////////////////////////////// */

    RegistryGuardianExtension internal registryGuardian;

    /* //////////////////////////////////////////////////////////////
                                  SETUP
    ////////////////////////////////////////////////////////////// */

    function setUp() public {
        registryGuardian = new RegistryGuardianExtension(address(this));
    }

    /* //////////////////////////////////////////////////////////////
                              HELPER FUNCTIONS
    ////////////////////////////////////////////////////////////// */

    function setGuardianState(GuardianState memory state) internal {
        // Stages any owner, guardian, last pause, flags and time.
        vm.assume(uint256(state.otherSlot) > 1);
        vm.store(address(registryGuardian), state.otherSlot, state.otherWord);
        vm.store(address(registryGuardian), 0, bytes32(uint256(state.pauseTimestamp) << 160 | uint160(state.owner)));
        vm.store(address(registryGuardian), bytes32(uint256(1)), toWord(state.guardian));
        registryGuardian.setFlags(state.withdrawPaused, state.depositPaused);
        vm.warp(state.timestamp);
    }

    function assertGuardianState(GuardianState memory state) internal view {
        assertEq(registryGuardian.owner(), state.owner);
        assertEq(registryGuardian.guardian(), state.guardian);
        assertEq(registryGuardian.pauseTimestamp(), state.pauseTimestamp);
        assertEq(registryGuardian.withdrawPaused(), state.withdrawPaused);
        assertEq(registryGuardian.depositPaused(), state.depositPaused);
        assertEq(vm.load(address(registryGuardian), state.otherSlot), state.otherWord);
    }

    /* //////////////////////////////////////////////////////////////
                                  TESTS
    ////////////////////////////////////////////////////////////// */

    function prove_constructor_SetsTheOwnerWithoutAGuardianOrAPause(address owner) public {
        // Given: Any owner.
        // When: Deploying the contract.
        RegistryGuardianExtension deployed = new RegistryGuardianExtension(owner);

        // Then: It has the owner, no guardian and no pause.
        assertEq(deployed.owner(), owner);
        assertEq(deployed.guardian(), address(0));
        assertEq(deployed.pauseTimestamp(), 0);
        assertFalse(deployed.withdrawPaused());
        assertFalse(deployed.depositPaused());
    }

    function prove_transferOwnership_ReplacesTheOwnerForTheOwner(GuardianState memory state, address newOwner) public {
        // Given: Any state.
        setGuardianState(state);

        // When: The caller transfers the ownership.
        vm.prank(state.caller);
        (bool success, bytes memory result) =
            address(registryGuardian).call(abi.encodeWithSignature("transferOwnership(address)", newOwner));

        // Then: Only the owner can.
        assertEq(success, state.caller == state.owner);
        if (!success) assertEq(result, toError("UNAUTHORIZED"));

        // And: Nothing else changes.
        if (success) state.owner = newOwner;
        assertGuardianState(state);
    }

    function prove_changeGuardian_ReplacesTheGuardianForTheOwner(GuardianState memory state, address newGuardian)
        public
    {
        // Given: Any state.
        setGuardianState(state);

        // When: The caller changes the guardian.
        vm.prank(state.caller);
        (bool success, bytes memory result) =
            address(registryGuardian).call(abi.encodeCall(BaseGuardian.changeGuardian, (newGuardian)));

        // Then: Only the owner can.
        assertEq(success, state.caller == state.owner);
        if (!success) assertEq(result, toError("UNAUTHORIZED"));

        // And: Nothing else changes.
        if (success) state.guardian = newGuardian;
        assertGuardianState(state);
    }

    function prove_pause_PausesForTheGuardianLaterThan1441MinutesAfterTheLastPause(GuardianState memory state) public {
        // Given: Any state.
        setGuardianState(state);

        // When: The caller pauses.
        vm.prank(state.caller);
        (bool success, bytes memory result) = address(registryGuardian).call(abi.encodeCall(BaseGuardian.pause, ()));

        // Then: It reverts at its first failing check.
        bool passed = state.timestamp > uint256(state.pauseTimestamp) + 1441 * 60;
        assertEq(success, state.caller == state.guardian && passed);
        if (state.caller != state.guardian) {
            assertEq(result, abi.encodeWithSelector(GuardianErrors.OnlyGuardian.selector));
        } else if (!passed) {
            assertEq(result, abi.encodeWithSelector(GuardianErrors.CoolDownPeriodNotPassed.selector));
        } else {
            // And: Else both flags are set and the time is stored.
            (state.pauseTimestamp, state.withdrawPaused, state.depositPaused) = (state.timestamp, true, true);
        }
        assertGuardianState(state);
    }

    function prove_unpause_WithFlags_ClearsButNeverSetsAFlagForTheOwner(
        GuardianState memory state,
        bool withdrawPaused,
        bool depositPaused
    ) public {
        // Given: Any state.
        setGuardianState(state);

        // When: The caller unpauses.
        vm.prank(state.caller);
        (bool success, bytes memory result) =
            address(registryGuardian).call(abi.encodeWithSignature("unpause(bool,bool)", withdrawPaused, depositPaused));

        // Then: Only the owner can.
        assertEq(success, state.caller == state.owner);
        if (!success) {
            assertEq(result, toError("UNAUTHORIZED"));
        } else {
            // And: A flag stays set only when it was set and is asked to stay.
            state.withdrawPaused = state.withdrawPaused && withdrawPaused;
            state.depositPaused = state.depositPaused && depositPaused;
        }
        assertGuardianState(state);
    }

    function prove_unpause_ClearsOnlyTheWithdrawFlagLaterThan1440MinutesAfterTheLastPause(GuardianState memory state)
        public
    {
        // Given: Any state.
        setGuardianState(state);

        // When: Any caller unpauses.
        vm.prank(state.caller);
        (bool success, bytes memory result) = address(registryGuardian).call(abi.encodeWithSignature("unpause()"));

        // Then: Only the time decides.
        assertEq(success, state.timestamp > uint256(state.pauseTimestamp) + 1440 * 60);
        if (success) state.withdrawPaused = false;
        else assertEq(result, abi.encodeWithSelector(GuardianErrors.CoolDownPeriodNotPassed.selector));

        // And: Deposits stay paused.
        assertGuardianState(state);
    }

    function prove_pause_unpause_AnyoneCanReopenWithdrawalsForOneMinuteBeforeTheNextPause(
        GuardianState memory state,
        uint96 newTimestamp
    ) public {
        // Given: A guardian that pauses later than 1,441 minutes after the last pause.
        setGuardianState(state);
        vm.assume(state.timestamp > uint256(state.pauseTimestamp) + 1441 * 60);
        vm.prank(state.guardian);
        (bool success,) = address(registryGuardian).call(abi.encodeCall(BaseGuardian.pause, ()));
        assertTrue(success);

        // When: More than 1,440 and at most 1,441 minutes pass.
        vm.assume(newTimestamp > uint256(state.timestamp) + 1440 * 60);
        vm.assume(newTimestamp <= uint256(state.timestamp) + 1441 * 60);
        vm.warp(newTimestamp);

        // Then: The guardian cannot pause again.
        vm.prank(state.guardian);
        (success,) = address(registryGuardian).call(abi.encodeCall(BaseGuardian.pause, ()));
        assertFalse(success);

        // And: Any caller can reopen withdrawals.
        vm.prank(state.caller);
        (success,) = address(registryGuardian).call(abi.encodeWithSignature("unpause()"));
        assertTrue(success);
        assertFalse(RegistryGuardian(address(registryGuardian)).withdrawPaused());
    }
}
