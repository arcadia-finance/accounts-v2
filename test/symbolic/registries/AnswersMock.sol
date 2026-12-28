/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

contract AnswersMock {
    /* //////////////////////////////////////////////////////////////
                                STORAGE
    ////////////////////////////////////////////////////////////// */

    mapping(bytes32 dataHash => Answer) public answers;

    struct Answer {
        uint256 word0;
        uint256 word1;
        uint256 word2;
        bool reverts;
    }

    /* //////////////////////////////////////////////////////////////
                                LOGIC
    ////////////////////////////////////////////////////////////// */

    function setAnswer(bytes memory data, Answer memory answer) external {
        answers[keccak256(data)] = answer;
    }

    function getAnswer(bytes memory data) external view returns (Answer memory answer) {
        answer = answers[keccak256(data)];
    }

    fallback() external {
        Answer memory answer = answers[keccak256(msg.data)];
        bytes memory result = abi.encode(answer.word0, answer.word1, answer.word2);
        bool reverts = answer.reverts;
        assembly ("memory-safe") {
            if reverts { revert(add(result, 32), mload(result)) }
            return(add(result, 32), mload(result))
        }
    }
}
