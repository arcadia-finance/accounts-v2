/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { ExternalCallsMock } from "./ExternalCallsMock.sol";

contract CalleeMock {
    /* //////////////////////////////////////////////////////////////
                                CONSTANTS
    ////////////////////////////////////////////////////////////// */

    ExternalCallsMock internal immutable CALLS;

    /* //////////////////////////////////////////////////////////////
                                CONSTRUCTOR
    ////////////////////////////////////////////////////////////// */

    constructor(address calls) {
        CALLS = ExternalCallsMock(calls);
    }

    /* //////////////////////////////////////////////////////////////
                                LOGIC
    ////////////////////////////////////////////////////////////// */

    fallback() external payable {
        ExternalCallsMock.Answer memory answer = CALLS.answerCall(msg.sig, keccak256(msg.data), msg.value);
        bytes32 reason = answer.reason;
        bytes memory result = answer.result;
        if (answer.reverts) {
            assembly ("memory-safe") {
                mstore(0, reason)
                revert(0, 32)
            }
        }
        assembly ("memory-safe") {
            return(add(result, 32), mload(result))
        }
    }
}
