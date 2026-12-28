/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { Test } from "../../lib/forge-std/src/Test.sol";

/**
 * @notice Common logic needed by all symbolic tests.
 */
abstract contract Symbolic_Test is Test {
    /* //////////////////////////////////////////////////////////////
                              HELPER FUNCTIONS
    ////////////////////////////////////////////////////////////// */

    function addToSlot(bytes32 slot, uint256 index) internal pure returns (bytes32 slot_) {
        unchecked {
            slot_ = bytes32(uint256(slot) + index);
        }
    }

    function fullMul(uint256 x, uint256 y) internal pure returns (uint256 high, uint256 low) {
        assembly ("memory-safe") {
            let mm := mulmod(x, y, not(0))
            low := mul(x, y)
            high := sub(sub(mm, low), lt(mm, low))
        }
    }

    function toError(string memory reason) internal pure returns (bytes memory result) {
        result = abi.encodeWithSignature("Error(string)", reason);
    }

    function toSlot(uint256 key, uint256 slot_) internal pure returns (bytes32 slot) {
        slot = keccak256(abi.encode(key, slot_));
    }

    function toWord(address value) internal pure returns (bytes32 word) {
        word = bytes32(uint256(uint160(value)));
    }

    function toWord(bool value) internal pure returns (bytes32 word) {
        assembly ("memory-safe") {
            word := value
        }
    }

    function assertWritesOnly(address target, bytes32[] memory slots) internal view {
        (, bytes32[] memory writes) = vm.accesses(target);
        for (uint256 i; i < writes.length; ++i) {
            bool expected;
            bytes32 write = writes[i];
            for (uint256 j; j < slots.length; ++j) {
                bytes32 slot = slots[j];
                assembly ("memory-safe") {
                    expected := or(expected, eq(write, slot))
                }
            }
            assertTrue(expected);
        }
    }
}
