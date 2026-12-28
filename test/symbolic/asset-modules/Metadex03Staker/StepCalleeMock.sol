/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { Vm } from "../../../../lib/forge-std/src/Vm.sol";

contract StepCalleeMock {
    /* //////////////////////////////////////////////////////////////
                                CONSTANTS
    ////////////////////////////////////////////////////////////// */

    address internal immutable STEPS;
    Vm internal constant VM = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));

    /* //////////////////////////////////////////////////////////////
                                STORAGE
    ////////////////////////////////////////////////////////////// */

    mapping(uint256 step => mapping(bytes4 selector => Answer)) internal answers;

    enum Kind {
        Empty,
        Reverts,
        View,
        Word
    }

    struct Answer {
        bytes32 dataHash;
        bytes32 word;
        Kind kind;
    }

    /* //////////////////////////////////////////////////////////////
                                ERRORS
    ////////////////////////////////////////////////////////////// */

    error UnexpectedCall();

    /* //////////////////////////////////////////////////////////////
                                CONSTRUCTOR
    ////////////////////////////////////////////////////////////// */

    constructor(address steps) {
        STEPS = steps;
    }

    /* //////////////////////////////////////////////////////////////
                                LOGIC
    ////////////////////////////////////////////////////////////// */

    fallback() external {
        uint256 step = uint256(VM.load(STEPS, 0));
        Answer memory answer = answers[step][msg.sig];
        if (answer.dataHash != keccak256(msg.data)) revert UnexpectedCall();
        bytes32 word = answer.word;
        if (answer.kind == Kind.Reverts) {
            assembly ("memory-safe") {
                mstore(0, word)
                revert(0, 32)
            }
        }
        if (answer.kind != Kind.View) VM.store(STEPS, 0, bytes32(step + 1));
        if (answer.kind == Kind.Empty) return;
        assembly ("memory-safe") {
            mstore(0, word)
            return(0, 32)
        }
    }
}
