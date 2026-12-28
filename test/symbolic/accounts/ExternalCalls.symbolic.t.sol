/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { ExternalCallsMock } from "./ExternalCallsMock.sol";
import { Symbolic_Test } from "../Symbolic.t.sol";
import { Vm } from "../../../lib/forge-std/src/Vm.sol";

/**
 * @notice Common logic of the symbolic tests that check the external calls of a contract.
 */
abstract contract ExternalCalls_Symbolic_Test is Symbolic_Test {
    /* //////////////////////////////////////////////////////////////
                                 STRUCTS
    ////////////////////////////////////////////////////////////// */

    struct Revert {
        bool reverts;
        bytes32 reason;
    }

    struct Expected {
        address[] callees;
        bytes32[] dataHashes;
        uint256 callsLength;
        bool reverts;
        bytes result;
    }

    /* //////////////////////////////////////////////////////////////
                             TEST CONTRACTS
    ////////////////////////////////////////////////////////////// */

    ExternalCallsMock internal calls;

    /* //////////////////////////////////////////////////////////////
                                  SETUP
    ////////////////////////////////////////////////////////////// */

    function setUp() public virtual {
        calls = new ExternalCallsMock();
    }

    /* //////////////////////////////////////////////////////////////
                              HELPER FUNCTIONS
    ////////////////////////////////////////////////////////////// */

    function addAnswer(Revert memory answer, bytes memory result) internal {
        // Stages the answer to the next call that is not a view call.
        calls.addAnswer(ExternalCallsMock.Answer({ reverts: answer.reverts, reason: answer.reason, result: result }));
    }

    function addViewAnswer(
        address callee,
        bytes memory data,
        uint256 callsLength,
        Revert memory answer,
        bytes memory result
    ) internal {
        // Stages the answer to a view call that is made after a given number of calls.
        calls.addViewAnswer(
            callee,
            data,
            callsLength,
            ExternalCallsMock.Answer({ reverts: answer.reverts, reason: answer.reason, result: result })
        );
    }

    function toFlags(bool[4] memory values) internal pure returns (bool[4] memory flags) {
        for (uint256 i; i < 4; ++i) {
            if (values[i]) flags[i] = true;
        }
    }

    function newExpected() internal pure returns (Expected memory expected) {
        expected.callees = new address[](16);
        expected.dataHashes = new bytes32[](16);
    }

    function expectRevert(Expected memory expected, bytes memory result) internal pure {
        if (expected.reverts) return;
        expected.reverts = true;
        expected.result = result;
    }

    function expectRevertWhen(Expected memory expected, bool condition, bytes memory result) internal pure {
        if (!expected.reverts && condition) expectRevert(expected, result);
    }

    function expectCall(
        Expected memory expected,
        address callee,
        bytes memory data,
        Revert memory answer,
        bytes memory result
    ) internal {
        // Stages the answer to the next call and keeps the call, unless an earlier one reverts.
        if (expected.reverts) return;
        addAnswer(answer, result);
        expected.callees[expected.callsLength] = callee;
        expected.dataHashes[expected.callsLength] = keccak256(data);
        ++expected.callsLength;
        if (answer.reverts) expectRevert(expected, abi.encode(answer.reason));
    }

    function expectView(
        Expected memory expected,
        address callee,
        bytes memory data,
        Revert memory answer,
        bytes memory result
    ) internal {
        // Stages the answer to a view call after the calls so far, unless an earlier one reverts.
        if (expected.reverts) return;
        addViewAnswer(callee, data, expected.callsLength, answer, result);
        if (answer.reverts) expectRevert(expected, abi.encode(answer.reason));
    }

    function assertExpected(Expected memory expected, bool success, bytes memory result, uint256 index, uint256 value)
        internal
        view
    {
        assertEq(success, !expected.reverts);
        if (!success) {
            assertEq(keccak256(result), keccak256(expected.result));
            return;
        }
        assertEq(calls.callsLength(), expected.callsLength);
        for (uint256 i; i < expected.callsLength; ++i) {
            (address callee, uint256 value_, bytes32 dataHash) = calls.calls(i);
            assertEq(callee, expected.callees[i]);
            assertEq(value_, i == index ? value : 0);
            assertEq(dataHash, expected.dataHashes[i]);
        }
    }

    function assertExpected(Expected memory expected, bool success, bytes memory result) internal view {
        assertExpected(expected, success, result, type(uint256).max, 0);
    }

    function assertCall(uint256 index, address callee, uint256 value, bytes memory data) internal view {
        (address callee_, uint256 value_, bytes32 dataHash) = calls.calls(index);
        assertEq(callee_, callee);
        assertEq(value_, value);
        assertEq(dataHash, keccak256(data));
    }

    function assertLog(
        Vm.Log memory log,
        address emitter,
        bytes32 selector,
        address topic1,
        address topic2,
        bytes memory data
    ) internal pure {
        assertEq(log.emitter, emitter);
        assertEq(log.topics.length, 3);
        assertEq(log.topics[0], selector);
        assertEq(log.topics[1], toWord(topic1));
        assertEq(log.topics[2], toWord(topic2));
        assertEq(keccak256(log.data), keccak256(data));
    }

    function assertLog(Vm.Log memory log, address emitter, bytes32 selector, address topic1, bytes memory data)
        internal
        pure
    {
        assertEq(log.emitter, emitter);
        assertEq(log.topics.length, 2);
        assertEq(log.topics[0], selector);
        assertEq(log.topics[1], toWord(topic1));
        assertEq(keccak256(log.data), keccak256(data));
    }
}
