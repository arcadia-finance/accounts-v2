/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

contract ExternalCallsMock {
    /* //////////////////////////////////////////////////////////////
                                STORAGE
    ////////////////////////////////////////////////////////////// */

    Answer[] internal answers;
    ViewAnswer[] internal viewAnswers;
    Call[] public calls;

    struct Answer {
        bool reverts;
        bytes32 reason;
        bytes result;
    }

    struct Call {
        address callee;
        uint256 value;
        bytes32 dataHash;
    }

    struct ViewAnswer {
        address callee;
        bytes4 selector;
        bytes32 dataHash;
        uint256 callsLength;
        Answer answer;
    }

    /* //////////////////////////////////////////////////////////////
                                ERRORS
    ////////////////////////////////////////////////////////////// */

    error UnexpectedCall();

    /* //////////////////////////////////////////////////////////////
                                LOGIC
    ////////////////////////////////////////////////////////////// */

    function addAnswer(Answer memory answer) external {
        answers.push(answer);
    }

    function addViewAnswer(address callee, bytes memory data, uint256 callsLength_, Answer memory answer) external {
        viewAnswers.push(
            ViewAnswer({
                callee: callee,
                selector: bytes4(data),
                dataHash: keccak256(data),
                callsLength: callsLength_,
                answer: answer
            })
        );
    }

    function callsLength() external view returns (uint256) {
        return calls.length;
    }

    function answerCall(bytes4 selector, bytes32 dataHash, uint256 value) external returns (Answer memory answer) {
        bool isView;
        for (uint256 i; i < viewAnswers.length; ++i) {
            if (viewAnswers[i].callee != msg.sender || viewAnswers[i].selector != selector) continue;
            isView = true;
            if (viewAnswers[i].callsLength != calls.length || viewAnswers[i].dataHash != dataHash) continue;
            return viewAnswers[i].answer;
        }
        if (isView) revert UnexpectedCall();

        answer = answers[calls.length];
        calls.push(Call({ callee: msg.sender, value: value, dataHash: dataHash }));
    }
}
