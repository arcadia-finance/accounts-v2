/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { RegistryErrors } from "../../../../src/libraries/Errors.sol";
import { RegistryL1_Fuzz_Test } from "./_RegistryL1.fuzz.t.sol";

import { BitPackingLib } from "../../../../src/libraries/BitPackingLib.sol";
import { OracleModuleMock } from "../../../utils/mocks/oracle-modules/OracleModuleMock.sol";

/**
 * @notice Fuzz tests for the function "checkOracleSequence" of contract "RegistryL1".
 */
// forge-lint: disable-next-item(unsafe-typecast)
contract CheckOracleSequence_RegistryL1_Fuzz_Test is RegistryL1_Fuzz_Test {
    /* ///////////////////////////////////////////////////////////////
                              SETUP
    /////////////////////////////////////////////////////////////// */

    function setUp() public override {
        RegistryL1_Fuzz_Test.setUp();

        oracleModule = new OracleModuleMock(users.owner, address(registry_));
    }

    /*//////////////////////////////////////////////////////////////
                         HELPER FUNCTIONS
    //////////////////////////////////////////////////////////////*/

    function getOracleSequence(uint256 length, bool[3] memory baseToQuoteAsset, uint80[3] memory oracles)
        public
        pure
        returns (bytes32 oracleSequence)
    {
        bool[] memory directions_ = new bool[](length);
        uint80[] memory oracles_ = new uint80[](length);
        for (uint256 i; i < length; ++i) {
            directions_[i] = baseToQuoteAsset[i];
            oracles_[i] = oracles[i];

            // Oracles must be unique.
            for (uint256 j; j < i; ++j) {
                vm.assume(oracles_[i] != oracles_[j]);
            }
        }

        oracleSequence = BitPackingLib.pack(directions_, oracles_);
    }

    /*//////////////////////////////////////////////////////////////
                              TESTS
    //////////////////////////////////////////////////////////////*/

    function testFuzz_Revert_checkOracleSequence_ZeroOracles(bytes32 oracleSequence) public {
        // Given: length of oracles is zero (two rightmost bits are zero)
        oracleSequence = oracleSequence << 2;

        vm.expectRevert(RegistryErrors.Min1Oracle.selector);
        registry_.checkOracleSequence(oracleSequence);
    }

    function testFuzz_Revert_checkOracleSequence_UnknownOracle(bool direction, uint80 oracleId) public {
        // Given: An oracle not added to the "RegistryL1".
        oracleId = uint80(bound(oracleId, registry_.getOracleCounter(), type(uint80).max));

        uint80[] memory oraclesIds = new uint80[](1);
        oraclesIds[0] = oracleId;
        bool[] memory baseToQuoteAsset = new bool[](1);
        baseToQuoteAsset[0] = direction;

        bytes32 oracleSequence = BitPackingLib.pack(baseToQuoteAsset, oraclesIds);

        vm.expectRevert(bytes(""));
        registry_.checkOracleSequence(oracleSequence);
    }

    function testFuzz_Revert_checkOracleSequence_UnknownOracleAfterFirst(
        uint256 length,
        uint256 index,
        bool[3] memory baseToQuoteAsset,
        uint80[3] memory oracles
    ) public {
        // Given: The oracle at "index" is not added to the "RegistryL1".
        length = bound(length, 2, 3);
        index = bound(index, 1, length - 1);
        oracles[index] = uint80(bound(oracles[index], registry_.getOracleCounter(), type(uint80).max));
        bytes32 oracleSequence = getOracleSequence(length, baseToQuoteAsset, oracles);

        // And: The oracles before "index" are active and have matching assets.
        bytes16[3] memory assets = [bytes16("A"), bytes16("B"), bytes16("C")];
        for (uint256 i; i < index; ++i) {
            (bytes16 baseAsset, bytes16 quoteAsset) =
                baseToQuoteAsset[i] ? (assets[i], assets[i + 1]) : (assets[i + 1], assets[i]);
            addMockedOracle(oracles[i], 0, baseAsset, quoteAsset, true);
        }

        vm.expectRevert(bytes(""));
        registry_.checkOracleSequence(oracleSequence);
    }

    function testFuzz_Success_checkOracleSequence_Negative_InactiveOracle(
        uint256 length,
        bool[3] memory baseToQuoteAsset,
        uint80[3] memory oracles
    ) public {
        length = bound(length, 1, 3);
        bytes32 oracleSequence = getOracleSequence(length, baseToQuoteAsset, oracles);

        bytes16 baseAsset;
        bytes16 quoteAsset;
        // Set first oracle to inactive
        if (length == 1) {
            (baseAsset, quoteAsset) =
                baseToQuoteAsset[0] ? (bytes16("A"), bytes16("USD")) : (bytes16("USD"), bytes16("A"));
            addMockedOracle(oracles[0], 0, baseAsset, quoteAsset, false);
        } else {
            (baseAsset, quoteAsset) = baseToQuoteAsset[0] ? (bytes16("A"), bytes16("B")) : (bytes16("B"), bytes16("A"));
            addMockedOracle(oracles[0], 0, baseAsset, quoteAsset, false);
            if (length == 2) {
                (baseAsset, quoteAsset) =
                    baseToQuoteAsset[1] ? (bytes16("B"), bytes16("USD")) : (bytes16("USD"), bytes16("B"));
                addMockedOracle(oracles[1], 0, baseAsset, quoteAsset, true);
            } else {
                (baseAsset, quoteAsset) =
                    baseToQuoteAsset[1] ? (bytes16("B"), bytes16("C")) : (bytes16("C"), bytes16("B"));
                addMockedOracle(oracles[1], 0, baseAsset, quoteAsset, true);
                (baseAsset, quoteAsset) =
                    baseToQuoteAsset[2] ? (bytes16("C"), bytes16("USD")) : (bytes16("USD"), bytes16("C"));
                addMockedOracle(oracles[2], 0, baseAsset, quoteAsset, true);
            }
        }

        bool success = registry_.checkOracleSequence(oracleSequence);

        assertFalse(success);
    }

    function testFuzz_Success_checkOracleSequence_Negative_InactiveOracleAfterFirst(
        uint256 length,
        uint256 index,
        bool[3] memory baseToQuoteAsset,
        uint80[3] memory oracles
    ) public {
        length = bound(length, 2, 3);
        bytes32 oracleSequence = getOracleSequence(length, baseToQuoteAsset, oracles);

        // Given: Only the oracle at "index" is inactive.
        index = bound(index, 1, length - 1);

        // And: All oracles have matching assets and the last asset is USD.
        bytes16[4] memory assets = [bytes16("A"), bytes16("B"), bytes16("C"), bytes16("")];
        assets[length] = bytes16("USD");
        for (uint256 i; i < length; ++i) {
            (bytes16 baseAsset, bytes16 quoteAsset) =
                baseToQuoteAsset[i] ? (assets[i], assets[i + 1]) : (assets[i + 1], assets[i]);
            addMockedOracle(oracles[i], 0, baseAsset, quoteAsset, i != index);
        }

        bool success = registry_.checkOracleSequence(oracleSequence);

        assertFalse(success);
    }

    function testFuzz_Success_checkOracleSequence_Negative_NonMatchingConsecutiveAssets(
        uint256 length,
        bool[3] memory baseToQuoteAsset,
        uint80[3] memory oracles,
        bytes16 otherAsset
    ) public {
        vm.assume(otherAsset != "B");
        length = bound(length, 2, 3);
        bytes32 oracleSequence = getOracleSequence(length, baseToQuoteAsset, oracles);

        (bytes16 baseAsset, bytes16 quoteAsset) =
            baseToQuoteAsset[0] ? (bytes16("A"), bytes16("B")) : (bytes16("B"), bytes16("A"));
        addMockedOracle(oracles[0], 0, baseAsset, quoteAsset, true);
        if (length == 2) {
            (baseAsset, quoteAsset) = baseToQuoteAsset[1] ? (otherAsset, bytes16("USD")) : (bytes16("USD"), otherAsset);
            addMockedOracle(oracles[1], 0, baseAsset, quoteAsset, true);
        } else {
            (baseAsset, quoteAsset) = baseToQuoteAsset[1] ? (otherAsset, bytes16("C")) : (bytes16("C"), otherAsset);
            addMockedOracle(oracles[1], 0, baseAsset, quoteAsset, true);
            (baseAsset, quoteAsset) =
                baseToQuoteAsset[2] ? (bytes16("C"), bytes16("USD")) : (bytes16("USD"), bytes16("C"));
            addMockedOracle(oracles[2], 0, baseAsset, quoteAsset, true);
        }

        bool success = registry_.checkOracleSequence(oracleSequence);

        assertFalse(success);
    }

    function testFuzz_Success_checkOracleSequence_Negative_LastBaseAssetNotUsd(
        uint256 length,
        bool[3] memory baseToQuoteAsset,
        uint80[3] memory oracles,
        bytes16 otherAsset
    ) public {
        vm.assume(otherAsset != "USD");
        length = bound(length, 1, 3);
        bytes32 oracleSequence = getOracleSequence(length, baseToQuoteAsset, oracles);

        bytes16 baseAsset;
        bytes16 quoteAsset;
        if (length == 1) {
            (baseAsset, quoteAsset) = baseToQuoteAsset[0] ? (bytes16("A"), otherAsset) : (otherAsset, bytes16("A"));
            addMockedOracle(oracles[0], 0, baseAsset, quoteAsset, true);
        } else {
            (baseAsset, quoteAsset) = baseToQuoteAsset[0] ? (bytes16("A"), bytes16("B")) : (bytes16("B"), bytes16("A"));
            addMockedOracle(oracles[0], 0, baseAsset, quoteAsset, true);
            if (length == 2) {
                (baseAsset, quoteAsset) = baseToQuoteAsset[1] ? (bytes16("B"), otherAsset) : (otherAsset, bytes16("B"));
                addMockedOracle(oracles[1], 0, baseAsset, quoteAsset, true);
            } else {
                (baseAsset, quoteAsset) =
                    baseToQuoteAsset[1] ? (bytes16("B"), bytes16("C")) : (bytes16("C"), bytes16("B"));
                addMockedOracle(oracles[1], 0, baseAsset, quoteAsset, true);
                (baseAsset, quoteAsset) = baseToQuoteAsset[2] ? (bytes16("C"), otherAsset) : (otherAsset, bytes16("C"));
                addMockedOracle(oracles[2], 0, baseAsset, quoteAsset, true);
            }
        }

        bool success = registry_.checkOracleSequence(oracleSequence);

        assertFalse(success);
    }

    function testFuzz_Success_checkOracleSequence(
        uint256 length,
        bool[3] memory baseToQuoteAsset,
        uint80[3] memory oracles
    ) public {
        length = bound(length, 1, 3);
        bytes32 oracleSequence = getOracleSequence(length, baseToQuoteAsset, oracles);

        bytes16 baseAsset;
        bytes16 quoteAsset;
        if (length == 1) {
            (baseAsset, quoteAsset) =
                baseToQuoteAsset[0] ? (bytes16("A"), bytes16("USD")) : (bytes16("USD"), bytes16("A"));
            addMockedOracle(oracles[0], 0, baseAsset, quoteAsset, true);
        } else {
            (baseAsset, quoteAsset) = baseToQuoteAsset[0] ? (bytes16("A"), bytes16("B")) : (bytes16("B"), bytes16("A"));
            addMockedOracle(oracles[0], 0, baseAsset, quoteAsset, true);
            if (length == 2) {
                (baseAsset, quoteAsset) =
                    baseToQuoteAsset[1] ? (bytes16("B"), bytes16("USD")) : (bytes16("USD"), bytes16("B"));
                addMockedOracle(oracles[1], 0, baseAsset, quoteAsset, true);
            } else {
                (baseAsset, quoteAsset) =
                    baseToQuoteAsset[1] ? (bytes16("B"), bytes16("C")) : (bytes16("C"), bytes16("B"));
                addMockedOracle(oracles[1], 0, baseAsset, quoteAsset, true);
                (baseAsset, quoteAsset) =
                    baseToQuoteAsset[2] ? (bytes16("C"), bytes16("USD")) : (bytes16("USD"), bytes16("C"));
                addMockedOracle(oracles[2], 0, baseAsset, quoteAsset, true);
            }
        }

        bool success = registry_.checkOracleSequence(oracleSequence);

        assertTrue(success);
    }
}
