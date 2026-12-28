/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { Account_Symbolic_Test } from "./Account.symbolic.t.sol";
import { AccountErrors } from "../../../src/libraries/Errors.sol";
import { CalleeMock } from "./CalleeMock.sol";
import { IAccount } from "../../../src/interfaces/IAccount.sol";

/**
 * @notice Common logic of the symbolic tests of the Accounts that do not use a Registry or a Creditor.
 */
abstract contract AccountSpot_Symbolic_Test is Account_Symbolic_Test {
    /* //////////////////////////////////////////////////////////////
                             TEST CONTRACTS
    ////////////////////////////////////////////////////////////// */

    address internal implementation;
    address internal newImplementation;

    /* //////////////////////////////////////////////////////////////
                                 STORAGE
    ////////////////////////////////////////////////////////////// */

    uint256 internal version;

    /* //////////////////////////////////////////////////////////////
                                  SETUP
    ////////////////////////////////////////////////////////////// */

    function setUp() public virtual override {
        super.setUp();
        newImplementation = address(new CalleeMock(address(calls)));
    }

    /* //////////////////////////////////////////////////////////////
                                  TESTS
    ////////////////////////////////////////////////////////////// */

    function prove_initialize_WritesOnlyTheOwnerAndTheRegistryForTheFactory(
        State memory state,
        address[4] memory addresses,
        Revert[2] memory answers
    ) public {
        // Given: Any state, and a guard that gives any answer.
        setState(state);
        addAnswer(answers[0], "");
        addAnswer(answers[1], "");

        // When: Any caller initialises the account.
        (bool success, bytes memory result) =
            callAccount(addresses[0], abi.encodeCall(IAccount.initialize, (addresses[1], addresses[2], addresses[3])));

        // Then: It reverts at its first failing check.
        bytes memory expected;
        if (addresses[0] != factory) expected = abi.encodeWithSelector(AccountErrors.OnlyFactory.selector);
        else if (answers[0].reverts) expected = abi.encode(answers[0].reason);
        else if (addresses[2] == address(0)) expected = abi.encodeWithSelector(AccountErrors.InvalidRegistry.selector);
        else if (answers[1].reverts) expected = abi.encode(answers[1].reason);
        assertRevert(success, result, expected);
        if (!success) return;

        // And: Else only the owner and the registry are written, with a check of the pause.
        assertLocked(true, 2);
        state.owner = addresses[1];
        state.registry = addresses[2];
        assertState(state);
    }

    function prove_upgradeAccount_WritesTheImplementationAndTheRegistryForTheFactory(
        State memory state,
        address caller,
        address newRegistry,
        uint256 newVersion,
        bytes32 data,
        Revert[3] memory answers
    ) public {
        // Given: Any state, and a guard and a new implementation that give any answer.
        setState(state);
        addAnswer(answers[0], "");
        addAnswer(answers[1], "");
        addAnswer(answers[2], "");

        // When: Any caller upgrades the account.
        (bool success, bytes memory result) = callAccount(
            caller,
            abi.encodeCall(
                IAccount.upgradeAccount, (newImplementation, newRegistry, newVersion, abi.encodePacked(data))
            )
        );

        // Then: It reverts at its first failing check.
        bytes memory expected;
        if (caller != factory) expected = abi.encodeWithSelector(AccountErrors.OnlyFactory.selector);
        else if (answers[0].reverts) expected = abi.encode(answers[0].reason);
        else if (answers[1].reverts) expected = abi.encode(answers[1].reason);
        else if (answers[2].reverts) expected = abi.encode(answers[2].reason);
        assertRevert(success, result, expected);
        if (!success) return;

        // And: Else the hook of the new implementation runs, without a check of the pause.
        assertLocked(false, 3);
        bytes memory call_ =
            abi.encodeCall(IAccount.upgradeHook, (implementation, address(0), version, abi.encodePacked(data)));
        assertCall(1, account, 0, call_);

        // And: Only the implementation, the registry and the last action are written.
        state.registry = newRegistry;
        state.lastActionTimestamp = uint32(state.timestamp);
        bytes32[] memory others = new bytes32[](1);
        others[0] = IMPLEMENTATION_SLOT;
        assertState(state, others);
        assertEq(vm.load(account, IMPLEMENTATION_SLOT), toWord(newImplementation));
    }

    function prove_transferOwnership_WritesOnlyTheOwnerForTheFactoryAfterTheCoolDown(
        State memory state,
        address caller,
        address newOwner,
        Revert[2] memory answers
    ) public {
        // Given: Any state, and a guard that gives any answer.
        setState(state);
        addAnswer(answers[0], "");
        addAnswer(answers[1], "");

        // When: Any caller transfers the ownership.
        (bool success, bytes memory result) =
            callAccount(caller, abi.encodeCall(IAccount.transferOwnership, (newOwner)));

        // Then: It reverts at its first failing check.
        bytes memory expected;
        if (caller != factory) {
            expected = abi.encodeWithSelector(AccountErrors.OnlyFactory.selector);
        } else if (answers[0].reverts) {
            expected = abi.encode(answers[0].reason);
        } else if (state.timestamp <= uint256(state.lastActionTimestamp) + 300) {
            expected = abi.encodeWithSelector(AccountErrors.CoolDownPeriodNotPassed.selector);
        } else if (answers[1].reverts) {
            expected = abi.encode(answers[1].reason);
        }
        assertRevert(success, result, expected);
        if (!success) return;

        // And: Else only the owner is written, without a check of the pause.
        assertLocked(false, 2);
        state.owner = newOwner;
        assertState(state);
    }
}
