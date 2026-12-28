/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { RegistryL2_Fuzz_Test } from "./_RegistryL2.fuzz.t.sol";

import { BitPackingLib } from "../../../../src/libraries/BitPackingLib.sol";
import { OracleModuleMock } from "../../../utils/mocks/oracle-modules/OracleModuleMock.sol";

/**
 * @notice Fuzz tests for the function "getRateInUsd" of contract "RegistryL2".
 */
contract GetRateInUsd_RegistryL2_Fuzz_Test is RegistryL2_Fuzz_Test {
    /* ///////////////////////////////////////////////////////////////
                              SETUP
    /////////////////////////////////////////////////////////////// */

    function setUp() public override {
        RegistryL2_Fuzz_Test.setUp();

        oracleModule = new OracleModuleMock(users.owner, address(registry));
    }

    /*//////////////////////////////////////////////////////////////
                              TESTS
    //////////////////////////////////////////////////////////////*/

    function testFuzz_Revert_getRateInUsd_UnknownOracle(bool direction, uint80 oracleId) public {
        // Given: An oracle not added to the "RegistryL2".
        oracleId = uint80(bound(oracleId, registry.getOracleCounter(), type(uint80).max));

        uint80[] memory oraclesIds = new uint80[](1);
        oraclesIds[0] = oracleId;
        bool[] memory baseToQuoteAsset = new bool[](1);
        baseToQuoteAsset[0] = direction;
        bytes32 oracleSequence = BitPackingLib.pack(baseToQuoteAsset, oraclesIds);

        vm.expectRevert(bytes(""));
        registry.getRateInUsd(oracleSequence);
    }

    function testFuzz_Revert_getRateInUsd_BaseAssetToQuoteAsset_Overflow(uint80 oracleId, uint256 rate) public {
        rate = bound(rate, type(uint256).max / 1e18 + 1, type(uint256).max);

        // forge-lint: disable-next-line(unsafe-typecast)
        addMockedOracle(oracleId, rate, bytes16("A"), bytes16("USD"), true);

        uint80[] memory oraclesIds = new uint80[](1);
        oraclesIds[0] = oracleId;
        bool[] memory baseToQuoteAsset = new bool[](1);
        baseToQuoteAsset[0] = true;
        bytes32 oracleSequence = BitPackingLib.pack(baseToQuoteAsset, oraclesIds);

        vm.expectRevert(bytes(""));
        registry.getRateInUsd(oracleSequence);
    }

    function testFuzz_Revert_getRateInUsd_QuoteAssetToBaseAsset_ZeroRate(uint80 oracleId) public {
        // Given: The oracle has a rate of zero.
        // forge-lint: disable-next-line(unsafe-typecast)
        addMockedOracle(oracleId, 0, bytes16("A"), bytes16("USD"), true);

        uint80[] memory oraclesIds = new uint80[](1);
        oraclesIds[0] = oracleId;
        bool[] memory baseToQuoteAsset = new bool[](1);
        baseToQuoteAsset[0] = false;
        bytes32 oracleSequence = BitPackingLib.pack(baseToQuoteAsset, oraclesIds);

        vm.expectRevert(bytes(""));
        registry.getRateInUsd(oracleSequence);
    }

    function testFuzz_Success_getRateInUsd_ZeroOracles(bytes32 oracleSequence) public view {
        // Given: length of oracles is zero (two rightmost bits are zero)
        oracleSequence = oracleSequence << 2;

        uint256 actualRate = registry.getRateInUsd(oracleSequence);
        assertEq(actualRate, 1e18);
    }

    function testFuzz_Success_getRateInUsd_BaseAssetToQuoteAsset(uint80 oracleId, uint256 rate) public {
        rate = bound(rate, 0, type(uint256).max / 1e18);

        // forge-lint: disable-next-line(unsafe-typecast)
        addMockedOracle(oracleId, rate, bytes16("A"), bytes16("USD"), true);

        uint256 expectedRate = rate;

        uint80[] memory oraclesIds = new uint80[](1);
        oraclesIds[0] = oracleId;
        bool[] memory baseToQuoteAsset = new bool[](1);
        baseToQuoteAsset[0] = true;
        bytes32 oracleSequence = BitPackingLib.pack(baseToQuoteAsset, oraclesIds);

        uint256 actualRate = registry.getRateInUsd(oracleSequence);
        assertEq(actualRate, expectedRate);
    }

    function testFuzz_Success_getRateInUsd_QuoteAssetToBaseAsset(uint80 oracleId, uint256 rate) public {
        rate = bound(rate, 1, type(uint256).max);

        // forge-lint: disable-next-line(unsafe-typecast)
        addMockedOracle(oracleId, rate, bytes16("A"), bytes16("USD"), true);

        uint256 expectedRate = 1e36 / rate;

        uint80[] memory oraclesIds = new uint80[](1);
        oraclesIds[0] = oracleId;
        bool[] memory baseToQuoteAsset = new bool[](1);
        baseToQuoteAsset[0] = false;
        bytes32 oracleSequence = BitPackingLib.pack(baseToQuoteAsset, oraclesIds);

        uint256 actualRate = registry.getRateInUsd(oracleSequence);
        assertEq(actualRate, expectedRate);
    }

    function testFuzz_Success_getRateInUsd_MultipleOracles(
        uint256 length,
        bool[3] memory directions,
        uint80[3] memory oracles,
        uint256[3] memory oracleRates
    ) public {
        // Given: A sequence of two or three oracles.
        length = bound(length, 2, 3);
        uint80[] memory oraclesIds = new uint80[](length);
        bool[] memory baseToQuoteAsset = new bool[](length);

        uint256 expectedRate = 1e18;
        for (uint256 i; i < length; ++i) {
            oraclesIds[i] = oracles[i];
            baseToQuoteAsset[i] = directions[i];

            // And: Oracles are unique.
            for (uint256 j; j < i; ++j) {
                vm.assume(oracles[i] != oracles[j]);
            }

            // And: The rate does not overflow.
            if (directions[i]) {
                oracleRates[i] = bound(
                    oracleRates[i], 0, expectedRate == 0 ? type(uint256).max : type(uint256).max / expectedRate
                );
                expectedRate = expectedRate * oracleRates[i] / 1e18;
            } else {
                oracleRates[i] = bound(
                    oracleRates[i], expectedRate * 1e18 / (type(uint256).max / 1e18) + 1, expectedRate * 1e18 + 1
                );
                expectedRate = expectedRate * 1e18 / oracleRates[i];
            }

            // forge-lint: disable-next-line(unsafe-typecast)
            addMockedOracle(oracles[i], oracleRates[i], bytes16("A"), bytes16("USD"), true);
        }
        bytes32 oracleSequence = BitPackingLib.pack(baseToQuoteAsset, oraclesIds);

        uint256 actualRate = registry.getRateInUsd(oracleSequence);
        assertEq(actualRate, expectedRate);
    }
}
