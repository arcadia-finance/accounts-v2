/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { BitPackingLib } from "../../../src/libraries/BitPackingLib.sol";
import { Symbolic_Test } from "../Symbolic.t.sol";

/**
 * @notice Symbolic tests for the library "BitPackingLib".
 */
contract BitPackingLib_Symbolic_Test is Symbolic_Test {
    /* //////////////////////////////////////////////////////////////
                                  TESTS
    ////////////////////////////////////////////////////////////// */

    function prove_pack_PutsEveryOracleInItsOwn81Bits(bool[3] memory directions, uint80[3] memory oracles) public pure {
        for (uint256 length; length <= 3; ++length) {
            // Given: Any sequence of up to three oracles.
            bool[] memory boolValues = new bool[](length);
            uint80[] memory uintValues = new uint80[](length);
            uint256 expected = length;
            for (uint256 i; i < length; ++i) {
                boolValues[i] = directions[i];
                uintValues[i] = oracles[i];
                expected += ((uint256(oracles[i]) << 1) + (directions[i] ? 1 : 0)) << (2 + 81 * i);
            }

            // When: Packing it.
            bytes32 packedData = BitPackingLib.pack(boolValues, uintValues);

            // Then: The word is the length and one direction and id per 81 bits.
            assertEq(uint256(packedData), expected);
        }
    }

    function prove_unpack_ReadsTheLengthAndEveryOracleOfAnyWord(bytes32 packedData) public pure {
        // Given: Any word.
        // When: Unpacking it.
        (bool[] memory boolValues, uint256[] memory uintValues) = BitPackingLib.unpack(packedData);

        // And: Memory is allocated after it.
        uint256[] memory next = new uint256[](8);
        assertEq(next.length, 8);

        // Then: Both arrays have the length of its two lowest bits.
        uint256 length = uint256(packedData) % 4;
        assertEq(boolValues.length, length);
        assertEq(uintValues.length, length);

        // And: Every entry is read from its own 81 bits.
        for (uint256 i; i < length; ++i) {
            uint256 entry = (uint256(packedData) >> (2 + 81 * i)) % 2 ** 81;
            assertEq(boolValues[i], entry % 2 == 1);
            assertEq(uintValues[i], entry / 2);
        }
    }

    function prove_unpack_ReturnsWhatWasPacked(bool[3] memory directions, uint80[3] memory oracles) public pure {
        for (uint256 length; length <= 3; ++length) {
            // Given: Any packed sequence of up to three oracles.
            bool[] memory boolValues = new bool[](length);
            uint80[] memory uintValues = new uint80[](length);
            for (uint256 i; i < length; ++i) {
                boolValues[i] = directions[i];
                uintValues[i] = oracles[i];
            }
            bytes32 packedData = BitPackingLib.pack(boolValues, uintValues);

            // When: Unpacking it.
            (bool[] memory unpackedDirections, uint256[] memory unpackedOracles) = BitPackingLib.unpack(packedData);

            // Then: It is the same sequence.
            assertEq(unpackedDirections.length, length);
            assertEq(unpackedOracles.length, length);
            for (uint256 i; i < length; ++i) {
                assertEq(unpackedDirections[i], directions[i]);
                assertEq(unpackedOracles[i], oracles[i]);
            }
        }
    }
}
