/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { ArcadiaOracle } from "../../../utils/mocks/oracles/ArcadiaOracle.sol";
import { ChainlinkOM_Fuzz_Test } from "./_ChainlinkOM.fuzz.t.sol";
import { OracleModule } from "../../../../src/oracle-modules/abstracts/AbstractOM.sol";
import { RevertingOracle } from "../../../utils/mocks/oracles/RevertingOracle.sol";
import { stdError } from "../../../../lib/forge-std/src/StdError.sol";

/**
 * @notice Fuzz tests for the function "getRate" of contract "ChainlinkOM".
 */
// forge-lint: disable-next-item(unsafe-typecast)
contract GetRate_ChainlinkOM_Fuzz_Test is ChainlinkOM_Fuzz_Test {
    /* ///////////////////////////////////////////////////////////////
                              SETUP
    /////////////////////////////////////////////////////////////// */

    function setUp() public override {
        ChainlinkOM_Fuzz_Test.setUp();
    }

    /*//////////////////////////////////////////////////////////////
                              TESTS
    //////////////////////////////////////////////////////////////*/
    function testFuzz_Revert_getRate_NotInRegistry(uint80 oracleId) public {
        // Given: An oracle not added to the "Registry".
        oracleId = uint80(bound(oracleId, registry.getOracleCounter(), type(uint80).max));

        vm.expectRevert(bytes(""));
        chainlinkOM.getRate(oracleId);
    }

    function testFuzz_Revert_getRate_CutOffTimeAboveTimestamp(
        uint256 timestamp,
        uint32 cutOffTime,
        uint80 roundId,
        uint256 rate,
        uint256 updatedAt
    ) public {
        // Given: An oracle with a cut-off time above the block timestamp.
        timestamp = bound(timestamp, 0, type(uint32).max - 1);
        vm.warp(timestamp);
        cutOffTime = uint32(bound(cutOffTime, timestamp + 1, type(uint32).max));
        vm.prank(users.owner);
        uint256 oracleId = chainlinkOM.addOracle(address(mockOracles.token3ToToken4), "TOKEN3", "TOKEN4", cutOffTime);

        // And: The last round has a non-zero roundId and no negative answer.
        roundId = uint80(bound(roundId, 1, type(uint80).max));
        rate = bound(rate, 0, uint256(type(int256).max));
        vm.mockCall(
            address(mockOracles.token3ToToken4),
            abi.encodeWithSelector(ArcadiaOracle.latestRoundData.selector),
            abi.encode(roundId, int256(rate), updatedAt, updatedAt, roundId)
        );

        // When: Calling getRate(oracleId).
        // Then: It reverts with an arithmetic underflow.
        vm.expectRevert(stdError.arithmeticError);
        chainlinkOM.getRate(oracleId);
    }

    function testFuzz_Revert_getRate_InactiveOracle() public {
        RevertingOracle revertingOracle = new RevertingOracle();

        vm.prank(users.owner);
        uint256 oracleId = chainlinkOM.addOracle(address(revertingOracle), "REVERT", "USD", 2 days);

        vm.expectRevert(OracleModule.InactiveOracle.selector);
        chainlinkOM.getRate(oracleId);
    }

    function testFuzz_Revert_getRate_ZeroRoundId(uint256 rate, uint256 updatedAt, uint32 cutOffTime) public {
        // Given: oracle staleness-check does not underflow.
        cutOffTime = uint32(bound(cutOffTime, 1, block.timestamp));
        vm.prank(users.owner);
        uint256 oracleId = chainlinkOM.addOracle(address(mockOracles.token3ToToken4), "TOKEN3", "TOKEN4", cutOffTime);

        // And: The last round is not stale and has a positive answer, but has a zero roundId.
        rate = bound(rate, 0, uint256(type(int256).max));
        updatedAt = bound(updatedAt, block.timestamp - cutOffTime + 1, block.timestamp);
        vm.mockCall(
            address(mockOracles.token3ToToken4),
            abi.encodeWithSelector(ArcadiaOracle.latestRoundData.selector),
            abi.encode(uint80(0), int256(rate), updatedAt, updatedAt, uint80(0))
        );

        vm.expectRevert(OracleModule.InactiveOracle.selector);
        chainlinkOM.getRate(oracleId);
    }

    function testFuzz_Revert_getRate_NegativeAnswer(int256 answer, uint32 cutOffTime) public {
        // Given: oracle staleness-check does not underflow.
        cutOffTime = uint32(bound(cutOffTime, 1, block.timestamp));
        vm.prank(users.owner);
        uint256 oracleId = chainlinkOM.addOracle(address(mockOracles.token3ToToken4), "TOKEN3", "TOKEN4", cutOffTime);

        // And: The last round has a negative answer.
        answer = bound(answer, type(int256).min, -1);
        vm.prank(users.transmitter);
        mockOracles.token3ToToken4.transmit(answer);

        vm.expectRevert(OracleModule.InactiveOracle.selector);
        chainlinkOM.getRate(oracleId);
    }

    function testFuzz_Revert_getRate_StaleOracle(uint256 rate, uint32 timePassed, uint32 cutOffTime) public {
        vm.prank(users.owner);
        uint256 oracleId = chainlinkOM.addOracle(address(mockOracles.token3ToToken4), "TOKEN3", "TOKEN4", cutOffTime);

        rate = bound(rate, 0, uint256(type(int256).max));
        vm.prank(users.transmitter);
        mockOracles.token3ToToken4.transmit(int256(rate));

        // Given: The last round is at least "cutOffTime" old.
        timePassed = uint32(bound(timePassed, cutOffTime, type(uint32).max));
        vm.warp(block.timestamp + timePassed);

        vm.expectRevert(OracleModule.InactiveOracle.selector);
        chainlinkOM.getRate(oracleId);
    }

    function testFuzz_Revert_getRate_FuturePrice(uint80 roundId, uint256 rate, uint256 updatedAt, uint32 cutOffTime)
        public
    {
        // Given: oracle staleness-check does not underflow.
        cutOffTime = uint32(bound(cutOffTime, 1, block.timestamp));
        vm.prank(users.owner);
        uint256 oracleId = chainlinkOM.addOracle(address(mockOracles.token3ToToken4), "TOKEN3", "TOKEN4", cutOffTime);

        // And: The last round is updated in the future.
        roundId = uint80(bound(roundId, 1, type(uint80).max));
        rate = bound(rate, 0, uint256(type(int256).max));
        updatedAt = bound(updatedAt, block.timestamp + 1, type(uint256).max);
        vm.mockCall(
            address(mockOracles.token3ToToken4),
            abi.encodeWithSelector(ArcadiaOracle.latestRoundData.selector),
            abi.encode(roundId, int256(rate), updatedAt, updatedAt, roundId)
        );

        vm.expectRevert(OracleModule.InactiveOracle.selector);
        chainlinkOM.getRate(oracleId);
    }

    function testFuzz_Success_getRate_Overflow(uint8 decimals, uint256 rate) public {
        decimals = uint8(bound(decimals, 0, 17));
        rate = bound(rate, type(uint256).max / 10 ** (18 - decimals) + 1, uint256(type(int256).max));

        ArcadiaOracle oracle = new ArcadiaOracle(decimals, "STABLE1 / USD");
        oracle.setOffchainTransmitter(users.transmitter);
        vm.prank(users.transmitter);
        oracle.transmit(int256(rate));

        vm.prank(users.owner);
        uint256 oracleId = chainlinkOM.addOracle(address(oracle), "STABLE1", "USD", 2 days);

        uint256 actualRate = chainlinkOM.getRate(oracleId);
        // Overflows but does not revert.
        assertFalse(actualRate / 10 ** (18 - decimals) == rate);
    }

    function testFuzz_Success_getRate_NoOverflow(uint8 decimals, uint256 rate) public {
        decimals = uint8(bound(decimals, 0, 18));
        uint256 maxRate = type(uint256).max / 10 ** (18 - decimals);
        if (maxRate > uint256(type(int256).max)) maxRate = uint256(type(int256).max);
        rate = bound(rate, 0, maxRate);

        ArcadiaOracle oracle = new ArcadiaOracle(decimals, "STABLE1 / USD");
        oracle.setOffchainTransmitter(users.transmitter);
        vm.prank(users.transmitter);
        oracle.transmit(int256(rate));

        vm.prank(users.owner);
        uint256 oracleId = chainlinkOM.addOracle(address(oracle), "STABLE1", "USD", 2 days);

        uint256 actualRate = chainlinkOM.getRate(oracleId);

        uint256 expectedRate = rate * 10 ** (18 - decimals);
        assertEq(actualRate, expectedRate);
    }
}
