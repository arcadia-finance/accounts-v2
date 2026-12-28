/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

contract OracleAnswerMock {
    /* //////////////////////////////////////////////////////////////
                                STORAGE
    ////////////////////////////////////////////////////////////// */

    uint256 internal oracleId;
    Answer internal answer;

    struct Answer {
        bytes16 baseAsset;
        bytes16 quoteAsset;
        uint256 rate;
        bool active;
        bool reverts;
    }

    /* //////////////////////////////////////////////////////////////
                                ERRORS
    ////////////////////////////////////////////////////////////// */

    error UnexpectedOracle();

    /* //////////////////////////////////////////////////////////////
                                LOGIC
    ////////////////////////////////////////////////////////////// */

    function setAnswer(uint256 oracleId_, Answer memory answer_) external {
        oracleId = oracleId_;
        answer = answer_;
    }

    function assetPair(uint256 oracleId_) external view returns (bytes16 baseAsset, bytes16 quoteAsset) {
        if (oracleId_ != oracleId) revert UnexpectedOracle();
        return (answer.baseAsset, answer.quoteAsset);
    }

    function isActive(uint256 oracleId_) external view returns (bool) {
        checkAnswer(oracleId_);
        return answer.active;
    }

    function getRate(uint256 oracleId_) external view returns (uint256) {
        checkAnswer(oracleId_);
        return answer.rate;
    }

    function checkAnswer(uint256 oracleId_) internal view {
        if (oracleId_ != oracleId) revert UnexpectedOracle();
        if (answer.reverts) {
            bytes32 reason = bytes32(answer.rate);
            assembly ("memory-safe") {
                mstore(0, reason)
                revert(0, 32)
            }
        }
    }
}
