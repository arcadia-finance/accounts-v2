/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { CallsMock } from "./CallsMock.sol";

contract AssetModuleCallsMock {
    /* //////////////////////////////////////////////////////////////
                                CONSTANTS
    ////////////////////////////////////////////////////////////// */

    CallsMock internal immutable CALLS;

    /* //////////////////////////////////////////////////////////////
                                CONSTRUCTOR
    ////////////////////////////////////////////////////////////// */

    constructor(address calls) {
        CALLS = CallsMock(calls);
    }

    /* //////////////////////////////////////////////////////////////
                                LOGIC
    ////////////////////////////////////////////////////////////// */

    fallback() external {
        (uint256 word0, uint256 word1, bool reverts) = CALLS.answerCall(keccak256(msg.data));
        bytes memory result = abi.encode(word0, word1);
        assembly ("memory-safe") {
            if reverts { revert(add(result, 32), mload(result)) }
            return(add(result, 32), mload(result))
        }
    }
}
