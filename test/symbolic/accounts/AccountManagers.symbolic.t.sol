/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { Account_Symbolic_Test } from "./Account.symbolic.t.sol";
import { AccountErrors } from "../../../src/libraries/Errors.sol";
import { AccountV4 } from "../../../src/accounts/AccountV4.sol";
import { AccountV5 } from "../../../src/accounts/AccountV5.sol";
import { CalleeMock } from "./CalleeMock.sol";
import { IAccountsGuard } from "../../../src/interfaces/IAccountsGuard.sol";
import { IAssetManager } from "../../../src/interfaces/IAssetManager.sol";
import { IDistributor } from "../../../src/interfaces/IDistributor.sol";
import { IMerklOperator } from "../../../src/interfaces/IMerklOperator.sol";
import { Vm } from "../../../lib/forge-std/src/Vm.sol";

/**
 * @notice Common logic of the symbolic tests for the asset managers and the operators of an Account.
 */
abstract contract AccountManagers_Symbolic_Test is Account_Symbolic_Test {
    /* //////////////////////////////////////////////////////////////
                                 STRUCTS
    ////////////////////////////////////////////////////////////// */

    struct Managers {
        address[] addresses;
        bool[] statuses;
        bytes[] datas;
    }

    /* //////////////////////////////////////////////////////////////
                             TEST CONTRACTS
    ////////////////////////////////////////////////////////////// */

    address internal distributor;
    address[2] internal managers;

    /* //////////////////////////////////////////////////////////////
                                  SETUP
    ////////////////////////////////////////////////////////////// */

    function setUp() public virtual override {
        super.setUp();
        distributor = address(new CalleeMock(address(calls)));
        managers[0] = address(new CalleeMock(address(calls)));
        managers[1] = address(new CalleeMock(address(calls)));
    }

    /* //////////////////////////////////////////////////////////////
                              HELPER FUNCTIONS
    ////////////////////////////////////////////////////////////// */

    function toLengths(uint256[4] memory lengths, uint256 count) internal pure returns (uint256[4] memory lengths_) {
        // Stages array lengths of zero and one.
        for (uint256 i; i < count; ++i) {
            vm.assume(lengths[i] < 2);
            if (lengths[i] == 1) lengths_[i] = 1;
        }
    }

    /* //////////////////////////////////////////////////////////////
                                  TESTS
    ////////////////////////////////////////////////////////////// */

    function prove_removeAssetManager_ClearsOnlyTheAssetManagerOfTheCaller(
        State memory state,
        address[2] memory addresses,
        bool isAssetManager,
        Revert[2] memory answers
    ) public {
        // Given: Any state and flag of the asset manager, and a guard that gives any answer.
        setState(state);
        bytes32[] memory others = new bytes32[](1);
        others[0] = isAssetManagerSlot(addresses[0], addresses[1]);
        vm.store(account, others[0], toWord(isAssetManager));
        addAnswer(answers[0], "");
        addAnswer(answers[1], "");

        // When: Any caller removes the asset manager.
        (bool success, bytes memory result) =
            callAccount(addresses[0], abi.encodeCall(AccountV5.removeAssetManager, (addresses[1])));

        // Then: It reverts only with the guard.
        bytes memory expected;
        if (answers[0].reverts) expected = abi.encode(answers[0].reason);
        else if (answers[1].reverts) expected = abi.encode(answers[1].reason);
        assertRevert(success, result, expected);
        if (!success) return;

        // And: Else only the flag of the caller is cleared, without a check of the pause.
        assertLocked(false, 2);
        assertEq(vm.load(account, others[0]), 0);
        assertState(state, others);
        Vm.Log[] memory logs = vm.getRecordedLogs();
        assertEq(logs.length, 1);
        assertLog(logs[0], account, AccountV5.AssetManagerSet.selector, addresses[0], addresses[1], abi.encode(false));
    }

    function prove_setAssetManagers_RevertsAtItsFirstFailingCheck(
        State memory state,
        address caller,
        bool isOwner,
        address assetManager,
        bool[2] memory statuses,
        uint256[4] memory lengths,
        Revert[2] memory answers
    ) public {
        // Given: Any state, arrays of at most one element, and a guard that gives any answer.
        caller = setOwner(state, caller, isOwner);
        setState(state);
        lengths = toLengths(lengths, 3);
        address[] memory assetManagers = new address[](lengths[0]);
        bool[] memory newStatuses = new bool[](lengths[1]);
        if (lengths[0] == 1) assetManagers[0] = assetManager;
        if (lengths[1] == 1) newStatuses[0] = statuses[1];
        bytes32[] memory others = new bytes32[](1);
        others[0] = isAssetManagerSlot(caller, assetManager);
        vm.store(account, others[0], toWord(statuses[0]));
        addAnswer(answers[0], "");
        addAnswer(answers[1], "");

        // When: Any caller sets the asset managers, without data for them.
        (bool success, bytes memory result) = callAccount(
            caller, abi.encodeCall(AccountV5.setAssetManagers, (assetManagers, newStatuses, new bytes[](lengths[2])))
        );

        // Then: It reverts at its first failing check.
        bytes memory expected;
        if (!isOwner) {
            expected = abi.encodeWithSelector(AccountErrors.OnlyOwner.selector);
        } else if (answers[0].reverts) {
            expected = abi.encode(answers[0].reason);
        } else if (lengths[0] != lengths[1] || lengths[0] != lengths[2]) {
            expected = abi.encodeWithSelector(AccountErrors.LengthMismatch.selector);
        } else if (answers[1].reverts) {
            expected = abi.encode(answers[1].reason);
        }
        assertRevert(success, result, expected);
        if (!success) return;

        // And: Else only the flag of the caller and the last action are written.
        assertLocked(true, 2);
        state.lastActionTimestamp = uint32(state.timestamp);
        assertState(state, others);
        if (lengths[0] == 1) statuses[0] = statuses[1];
        assertEq(vm.load(account, others[0]), toWord(statuses[0]));
    }

    function prove_setAssetManagers_SetsEveryStatusAndCallsTheManagersWithData(
        State memory state,
        bool isSame,
        bool[2] memory statuses,
        bool[2] memory withData,
        bytes32[2] memory datas,
        Revert[2] memory answers
    ) public {
        // Given: Two asset managers, the same or not, with any status, with or without data.
        state.owner = address(this);
        setState(state);
        Managers memory given =
            Managers({ addresses: new address[](2), statuses: new bool[](2), datas: new bytes[](2) });
        Revert memory answer;
        addAnswer(answer, "");
        for (uint256 i; i < 2; ++i) {
            given.addresses[i] = managers[isSame ? 0 : i];
            given.statuses[i] = statuses[i];
            if (withData[i]) given.datas[i] = abi.encodePacked(datas[i]);
            if (withData[i]) addAnswer(answers[i], "");
        }
        addAnswer(answer, "");

        // When: The owner sets them.
        (bool success, bytes memory result) = callAccount(
            address(this), abi.encodeCall(AccountV5.setAssetManagers, (given.addresses, given.statuses, given.datas))
        );

        // Then: It reverts at the first asset manager with data that reverts.
        bytes memory expected;
        if (withData[0] && answers[0].reverts) expected = abi.encode(answers[0].reason);
        else if (withData[1] && answers[1].reverts) expected = abi.encode(answers[1].reason);
        assertRevert(success, result, expected);
        if (!success) return;

        // And: Else every asset manager has its last status, and those with data are called.
        bytes32[] memory others = new bytes32[](2);
        uint256 index = 1;
        Vm.Log[] memory logs = vm.getRecordedLogs();
        assertEq(logs.length, 2);
        for (uint256 i; i < 2; ++i) {
            others[i] = isAssetManagerSlot(address(this), given.addresses[i]);
            bytes memory data = abi.encode(statuses[i]);
            assertLog(logs[i], account, AccountV5.AssetManagerSet.selector, address(this), given.addresses[i], data);
            if (!withData[i]) continue;
            data = abi.encodeCall(IAssetManager.onSetAssetManager, (address(this), statuses[i], given.datas[i]));
            assertCall(index, given.addresses[i], 0, data);
            ++index;
        }
        assertLocked(true, index + 1);
        state.lastActionTimestamp = uint32(state.timestamp);
        assertState(state, others);
        assertEq(vm.load(account, others[1]), toWord(statuses[1]));
        if (!isSame) assertEq(vm.load(account, others[0]), toWord(statuses[0]));
    }

    function prove_removeMerklOperator_TogglesOnlyAnOperatorThatIsSet(
        State memory state,
        address caller,
        bool isOwner,
        address operator,
        uint256 status,
        Revert[4] memory answers
    ) public {
        // Given: Any state and status of the operator, and any answers.
        caller = setOwner(state, caller, isOwner);
        setState(state);
        addAnswer(answers[0], "");
        bytes memory call_ = abi.encodeCall(IDistributor.operators, (account, operator));
        addViewAnswer(distributor, call_, 1, answers[1], abi.encode(status));
        if (status > 0) addAnswer(answers[2], "");
        addAnswer(answers[3], "");

        // When: Any caller removes the operator.
        (bool success, bytes memory result) =
            callAccount(caller, abi.encodeCall(AccountV5.removeMerklOperator, (operator)));

        // Then: It reverts at its first failing check.
        bytes memory expected;
        if (!isOwner) expected = abi.encodeWithSelector(AccountErrors.OnlyOwner.selector);
        else if (answers[0].reverts) expected = abi.encode(answers[0].reason);
        else if (answers[1].reverts) expected = abi.encode(answers[1].reason);
        else if (status > 0 && answers[2].reverts) expected = abi.encode(answers[2].reason);
        else if (answers[3].reverts) expected = abi.encode(answers[3].reason);
        assertRevert(success, result, expected);
        if (!success) return;

        // And: Else the distributor toggles it only when it is set, and nothing is written.
        assertLocked(false, status > 0 ? 3 : 2);
        call_ = abi.encodeCall(IDistributor.toggleOperator, (account, operator));
        if (status > 0) assertCall(1, distributor, 0, call_);
        assertState(state);
        Vm.Log[] memory logs = vm.getRecordedLogs();
        assertEq(logs.length, 1);
        assertLog(logs[0], account, AccountV5.MerklOperatorSet.selector, operator, abi.encode(false));
    }

    function prove_setMerklOperators_RevertsAtItsFirstFailingCheck(
        State memory state,
        address caller,
        bool isOwner,
        address[3] memory addresses,
        uint256[4] memory lengths,
        Revert[2] memory answers,
        Revert memory setClaimRecipient
    ) public {
        // Given: Any state, arrays of at most one element, and any answers.
        caller = setOwner(state, caller, isOwner);
        setState(state);
        lengths = toLengths(lengths, 4);
        address[] memory operators = new address[](lengths[0]);
        address[] memory tokens = new address[](lengths[3]);
        if (lengths[0] == 1) operators[0] = addresses[0];
        if (lengths[3] == 1) tokens[0] = addresses[1];
        Revert memory answer;
        bytes memory call_ = abi.encodeCall(IDistributor.operators, (account, addresses[0]));
        addViewAnswer(distributor, call_, 1, answer, abi.encode(0));
        addAnswer(answers[0], "");
        if (lengths[3] == 1) addAnswer(setClaimRecipient, "");
        addAnswer(answers[1], "");

        // When: Any caller keeps the operators unset, without data for them.
        call_ = abi.encodeCall(
            AccountV5.setMerklOperators,
            (operators, new bool[](lengths[1]), new bytes[](lengths[2]), addresses[2], tokens)
        );
        (bool success, bytes memory result) = callAccount(caller, call_);

        // Then: It reverts at its first failing check.
        bytes memory expected;
        if (!isOwner) {
            expected = abi.encodeWithSelector(AccountErrors.OnlyOwner.selector);
        } else if (answers[0].reverts) {
            expected = abi.encode(answers[0].reason);
        } else if (lengths[0] != lengths[1] || lengths[0] != lengths[2]) {
            expected = abi.encodeWithSelector(AccountErrors.LengthMismatch.selector);
        } else if (lengths[3] == 1 && setClaimRecipient.reverts) {
            expected = abi.encode(setClaimRecipient.reason);
        } else if (answers[1].reverts) {
            expected = abi.encode(answers[1].reason);
        }
        assertRevert(success, result, expected);
        if (!success) return;

        // And: Else the recipient is set for the token, and only the last action is written.
        assertLocked(true, 2 + lengths[3]);
        call_ = abi.encodeCall(IDistributor.setClaimRecipient, (addresses[2], addresses[1]));
        if (lengths[3] == 1) assertCall(1, distributor, 0, call_);
        state.lastActionTimestamp = uint32(state.timestamp);
        assertState(state);
    }

    function prove_setMerklOperators_TogglesTheChangedOperatorsAndCallsThoseWithData(
        State memory state,
        bool[2] memory statuses,
        uint256[2] memory currentStatuses,
        bool[2] memory withData,
        bytes32[2] memory datas,
        Revert[6] memory answers
    ) public {
        // Given: Two operators with any statuses, with or without data, and any answers.
        state.owner = address(this);
        setState(state);
        Managers memory given =
            Managers({ addresses: new address[](2), statuses: new bool[](2), datas: new bytes[](2) });
        Expected memory expected = newExpected();
        Revert memory answer;
        expectCall(expected, accountsGuard, abi.encodeCall(IAccountsGuard.lock, (true)), answer, "");
        for (uint256 i; i < 2; ++i) {
            given.addresses[i] = managers[i];
            given.statuses[i] = statuses[i];
            if (withData[i]) given.datas[i] = abi.encodePacked(datas[i]);
            bytes memory call_ = abi.encodeCall(IDistributor.operators, (account, managers[i]));
            expectView(expected, distributor, call_, answers[3 * i], abi.encode(currentStatuses[i]));
            call_ = abi.encodeCall(IDistributor.toggleOperator, (account, managers[i]));
            if (statuses[i] != (currentStatuses[i] > 0)) {
                expectCall(expected, distributor, call_, answers[3 * i + 1], "");
            }
            call_ = abi.encodeCall(IMerklOperator.onSetMerklOperator, (address(this), statuses[i], given.datas[i]));
            if (withData[i]) expectCall(expected, managers[i], call_, answers[3 * i + 2], "");
        }
        expectCall(expected, accountsGuard, abi.encodeCall(IAccountsGuard.unLock, ()), answer, "");

        // When: The owner sets them.
        (bool success, bytes memory result) = callAccount(
            address(this),
            abi.encodeCall(
                AccountV5.setMerklOperators,
                (given.addresses, given.statuses, given.datas, address(0), new address[](0))
            )
        );

        // Then: The distributor toggles the changed ones, and those with data are called.
        assertExpected(expected, success, result);
        if (!success) return;

        // And: Both statuses are emitted, and only the last action is written.
        Vm.Log[] memory logs = vm.getRecordedLogs();
        assertEq(logs.length, 2);
        for (uint256 i; i < 2; ++i) {
            assertLog(
                logs[i], account, AccountV5.MerklOperatorSet.selector, given.addresses[i], abi.encode(given.statuses[i])
            );
        }
        state.lastActionTimestamp = uint32(state.timestamp);
        assertState(state);
    }

    function prove_onERC721Received_onERC1155Received_ReturnTheirSelector(
        address[3] memory addresses,
        uint256[2] memory values,
        bytes32 data
    ) public {
        // Given: Any caller and arguments.
        // When: Receiving a token.
        bytes[2] memory accountCalls = [
            abi.encodeCall(AccountV5.onERC721Received, (addresses[1], addresses[2], values[0], abi.encodePacked(data))),
            abi.encodeCall(
                AccountV5.onERC1155Received, (addresses[1], addresses[2], values[0], values[1], abi.encodePacked(data))
            )
        ];
        bytes4[2] memory selectors = [bytes4(0x150b7a02), bytes4(0xf23a6e61)];
        for (uint256 i; i < 2; ++i) {
            vm.prank(addresses[0]);
            (bool success, bytes memory result) = account.staticcall(accountCalls[i]);

            // Then: The selector of the function is returned.
            assertTrue(success);
            assertEq(result, abi.encode(selectors[i]));
        }
    }

    function prove_fallback_RevertsForAnUnknownFunction(bytes32 data, uint128 value) public {
        // Given: Calldata of one byte, of three, and with a selector the account does not have.
        bytes[3] memory accountCalls =
            [abi.encodePacked(bytes1(data)), abi.encodePacked(bytes3(data)), abi.encodePacked(hex"ffffffff", data)];
        vm.deal(address(this), value);
        for (uint256 i; i < 3; ++i) {
            // When: Calling the account with any value.
            (bool success, bytes memory result) = account.call{ value: value }(accountCalls[i]);

            // Then: It reverts, without a reason when it gets a value.
            assertFalse(success);
            if (value > 0) assertEq(result, "");
            else assertEq(result, abi.encodeWithSelector(AccountErrors.NoFallback.selector));
        }
    }
}

/**
 * @notice Symbolic tests for the asset managers and the operators of the contract "AccountV4".
 */
/// forge-config: default.symbolic.max_depth = 100000
contract AccountV4_Managers_Symbolic_Test is AccountManagers_Symbolic_Test {
    /* //////////////////////////////////////////////////////////////
                                  SETUP
    ////////////////////////////////////////////////////////////// */

    function setUp() public override {
        super.setUp();
        account = address(new AccountV4(factory, accountsGuard, distributor));
    }
}

/**
 * @notice Symbolic tests for the asset managers and the operators of the contract "AccountV5".
 */
/// forge-config: default.symbolic.max_depth = 100000
contract AccountV5_Managers_Symbolic_Test is AccountManagers_Symbolic_Test {
    /* //////////////////////////////////////////////////////////////
                                  SETUP
    ////////////////////////////////////////////////////////////// */

    function setUp() public override {
        super.setUp();
        account = address(new AccountV5(factory, accountsGuard, distributor));
    }
}
