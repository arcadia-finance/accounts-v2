/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

contract CallsMock {
    /* //////////////////////////////////////////////////////////////
                                STORAGE
    ////////////////////////////////////////////////////////////// */

    Answer[] internal answers;
    Call[] public calls;

    struct Answer {
        uint256 word0;
        uint256 word1;
        bool reverts;
    }

    struct Call {
        bytes32 dataHash;
        address callee;
    }

    /* //////////////////////////////////////////////////////////////
                                LOGIC
    ////////////////////////////////////////////////////////////// */

    function addAnswer(Answer memory answer) external {
        answers.push(answer);
    }

    function callsLength() external view returns (uint256) {
        return calls.length;
    }

    function answerCall(bytes32 dataHash) external returns (uint256 word0, uint256 word1, bool reverts) {
        Answer memory answer = answers[calls.length];
        calls.push(Call({ dataHash: dataHash, callee: msg.sender }));
        return (answer.word0, answer.word1, answer.reverts);
    }
}
