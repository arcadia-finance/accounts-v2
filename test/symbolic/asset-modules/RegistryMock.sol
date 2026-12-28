/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { Vm } from "../../../lib/forge-std/src/Vm.sol";

contract RegistryMock {
    /* //////////////////////////////////////////////////////////////
                                CONSTANTS
    ////////////////////////////////////////////////////////////// */

    Vm internal constant VM = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));

    /* //////////////////////////////////////////////////////////////
                                STORAGE
    ////////////////////////////////////////////////////////////// */

    Answer[] internal answers;
    bytes32[] public calls;
    bytes32 internal slot;

    struct Answer {
        uint256 recursiveCalls;
        uint256 usdExposure;
        bytes32 word;
        bool reverts;
    }

    /* //////////////////////////////////////////////////////////////
                                LOGIC
    ////////////////////////////////////////////////////////////// */

    function setSlot(bytes32 slot_) external {
        slot = slot_;
    }

    function addAnswer(Answer memory answer) external {
        answers.push(answer);
    }

    function callsLength() external view returns (uint256) {
        return calls.length;
    }

    function getUsdValueExposureToUnderlyingAssetAfterDeposit(address, address, uint256, uint256, int256)
        external
        returns (uint256 recursiveCalls, uint256 usdExposure)
    {
        (recursiveCalls, usdExposure) = answerCall();
    }

    function getUsdValueExposureToUnderlyingAssetAfterWithdrawal(address, address, uint256, uint256, int256)
        external
        returns (uint256 usdExposure)
    {
        (, usdExposure) = answerCall();
    }

    function answerCall() internal returns (uint256 recursiveCalls, uint256 usdExposure) {
        Answer memory answer = answers[calls.length];
        if (answer.reverts) {
            bytes memory reason = abi.encode(answer.word);
            assembly ("memory-safe") {
                revert(add(reason, 32), mload(reason))
            }
        }
        calls.push(keccak256(msg.data));
        VM.store(msg.sender, slot, answer.word);
        return (answer.recursiveCalls, answer.usdExposure);
    }
}
