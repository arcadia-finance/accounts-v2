/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { StepCalleeMock } from "./StepCalleeMock.sol";
import { StepsMock } from "./StepsMock.sol";
import { stdError } from "../../../../lib/forge-std/src/StdError.sol";
import { Symbolic_Test } from "../../Symbolic.t.sol";

/**
 * @notice Common logic of the symbolic tests of contracts that stake and transfer tokens.
 */
abstract contract TokenCalls_Symbolic_Test is Symbolic_Test {
    /* //////////////////////////////////////////////////////////////
                                 STRUCTS
    ////////////////////////////////////////////////////////////// */

    struct FailingCall {
        uint256 index;
        bytes32 reason;
    }

    struct TokenAnswer {
        uint256 size;
        bytes32 word;
    }

    struct Expected {
        FailingCall failingCall;
        uint256 calls;
        uint256 step;
        bool reverts;
        bytes result;
    }

    /* //////////////////////////////////////////////////////////////
                                CONSTANTS
    ////////////////////////////////////////////////////////////// */

    address internal constant CALLER = address(0xca11e7);

    /* //////////////////////////////////////////////////////////////
                             TEST CONTRACTS
    ////////////////////////////////////////////////////////////// */

    StepsMock internal steps;

    /* //////////////////////////////////////////////////////////////
                                  SETUP
    ////////////////////////////////////////////////////////////// */

    function setUp() public virtual {
        steps = new StepsMock();
    }

    /* //////////////////////////////////////////////////////////////
                              HELPER FUNCTIONS
    ////////////////////////////////////////////////////////////// */

    function setCaller(address caller) internal view {
        // Stages any caller but the zero address and the addresses the proof uses.
        vm.assume(caller != address(0) && caller.code.length == 0 && caller.balance == 0);
    }

    function expectRevert(Expected memory expected, bytes memory result) internal pure {
        if (expected.reverts) return;
        expected.reverts = true;
        expected.result = result;
    }

    function expectError(Expected memory expected, bool fails, string memory reason) internal pure {
        if (expected.reverts) return;
        if (fails) expectRevert(expected, toError(reason));
    }

    function expectError(Expected memory expected, bool fails, bytes4 selector) internal pure {
        if (expected.reverts) return;
        if (fails) expectRevert(expected, abi.encodePacked(selector));
    }

    function expectAdd(Expected memory expected, uint256 x, uint256 y) internal pure returns (uint256 sum) {
        if (expected.reverts) return 0;
        unchecked {
            sum = x + y;
        }
        if (sum < x) expectRevert(expected, stdError.arithmeticError);
    }

    function expectSub(Expected memory expected, uint256 x, uint256 y) internal pure returns (uint256 difference) {
        if (expected.reverts) return 0;
        unchecked {
            difference = x - y;
        }
        if (x < y) expectRevert(expected, stdError.arithmeticError);
    }

    function expectAdd128(Expected memory expected, uint128 x, uint128 y) internal pure returns (uint128 sum) {
        if (expected.reverts) return 0;
        unchecked {
            sum = x + y;
        }
        if (sum < x) expectRevert(expected, stdError.arithmeticError);
    }

    function setAnswer(
        Expected memory expected,
        address callee,
        bytes memory data,
        bytes32 word,
        StepCalleeMock.Kind kind
    ) internal {
        // Stages the next call, which returns the word or is the failing call.
        ++expected.calls;
        uint256 slot = uint256(keccak256(abi.encode(bytes4(data), keccak256(abi.encode(expected.step, 0)))));
        vm.store(callee, bytes32(slot), keccak256(data));
        if (expected.failingCall.index == expected.calls) {
            word = expected.failingCall.reason;
            kind = StepCalleeMock.Kind.Reverts;
            expectRevert(expected, abi.encode(word));
        } else if (kind != StepCalleeMock.Kind.View) {
            ++expected.step;
        }
        unchecked {
            vm.store(callee, bytes32(slot + 1), word);
            vm.store(callee, bytes32(slot + 2), bytes32(uint256(kind)));
        }
    }

    function expectView(Expected memory expected, address callee, bytes memory data, bytes32 word) internal {
        // Stages the next view call, unless an earlier one reverts.
        if (expected.reverts) return;
        setAnswer(expected, callee, data, word, StepCalleeMock.Kind.View);
    }

    function expectCall(Expected memory expected, address callee, bytes memory data) internal {
        // Stages the next call to a function without a result, unless an earlier one reverts.
        if (expected.reverts) return;
        setAnswer(expected, callee, data, 0, StepCalleeMock.Kind.Empty);
    }

    function expectTransfer(
        Expected memory expected,
        address token,
        bytes memory data,
        TokenAnswer memory answer,
        string memory reason
    ) internal {
        // Stages the next transfer of a token, which succeeds without data or with the word one.
        if (expected.reverts) return;
        if (answer.size == 0) {
            setAnswer(expected, token, data, 0, StepCalleeMock.Kind.Empty);
        } else {
            setAnswer(expected, token, data, answer.word, StepCalleeMock.Kind.Word);
            expectError(expected, answer.word != bytes32(uint256(1)), reason);
        }
        if (expected.failingCall.index == expected.calls) {
            expected.result = toError(reason);
        }
    }

    function expectApprove(Expected memory expected, address token, bytes memory data, TokenAnswer memory answer)
        internal
    {
        // Stages the next approval of a token, which succeeds with the word zero or one.
        if (expected.reverts) return;
        if (answer.size == 0) {
            setAnswer(expected, token, data, 0, StepCalleeMock.Kind.Empty);
            expectRevert(expected, "");
        } else {
            setAnswer(expected, token, data, answer.word, StepCalleeMock.Kind.Word);
            if (uint256(answer.word) > 1) expectRevert(expected, "");
        }
    }

    function assertExpected(Expected memory expected, bool success, bytes memory result) internal view {
        assertEq(success, !expected.reverts);
        if (success) assertEq(steps.step(), expected.step);
        else assertEq(keccak256(result), keccak256(expected.result));
    }
}
