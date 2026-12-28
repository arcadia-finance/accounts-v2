/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { ArcadiaOracle } from "../../../utils/mocks/oracles/ArcadiaOracle.sol";
import { ChainlinkOM_Fuzz_Test } from "./_ChainlinkOM.fuzz.t.sol";
import { RevertingOracle } from "../../../utils/mocks/oracles/RevertingOracle.sol";
import { stdError } from "../../../../lib/forge-std/src/StdError.sol";

/**
 * @notice Fuzz tests for the function "isActive" of contract "ChainlinkOM".
 */
// forge-lint: disable-next-item(unsafe-typecast)
contract IsActive_ChainlinkOM_Fuzz_Test is ChainlinkOM_Fuzz_Test {
    /* ///////////////////////////////////////////////////////////////
                              SETUP
    /////////////////////////////////////////////////////////////// */

    function setUp() public override {
        ChainlinkOM_Fuzz_Test.setUp();
    }

    /*//////////////////////////////////////////////////////////////
                              TESTS
    //////////////////////////////////////////////////////////////*/
    function testFuzz_Revert_isActive_NotInRegistry(address sender, uint80 oracleId) public {
        // Given: An oracle not added to the "Registry".
        oracleId = uint80(bound(oracleId, registry.getOracleCounter(), type(uint80).max));

        vm.startPrank(sender);
        vm.expectRevert(bytes(""));
        chainlinkOM.isActive(oracleId);
        vm.stopPrank();
    }

    function testFuzz_Revert_isActive_CutOffTimeAboveTimestamp(
        address sender,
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

        // When: Calling isActive(oracleId).
        // Then: It reverts with an arithmetic underflow.
        vm.startPrank(sender);
        vm.expectRevert(stdError.arithmeticError);
        chainlinkOM.isActive(oracleId);
        vm.stopPrank();
    }

    function testFuzz_Success_isActive_RevertingOracle(address sender, uint32 cutOffTime) public {
        RevertingOracle revertingOracle = new RevertingOracle();

        vm.prank(users.owner);
        uint256 oracleId = chainlinkOM.addOracle(address(revertingOracle), "REVERT", "USD", cutOffTime);

        vm.prank(sender);
        assertFalse(chainlinkOM.isActive(oracleId));
    }

    function testFuzz_Success_isActive_ZeroRoundId(address sender, uint32 cutOffTime) public {
        vm.prank(users.owner);
        uint256 oracleId = chainlinkOM.addOracle(address(mockOracles.token3ToToken4), "TOKEN3", "TOKEN4", cutOffTime);

        mockOracles.token3ToToken4.setLatestRoundId(0);

        vm.prank(sender);
        assertFalse(chainlinkOM.isActive(oracleId));
    }

    function testFuzz_Success_isActive_ZeroRoundIdPositiveAnswer(
        address sender,
        uint256 rate,
        uint256 updatedAt,
        uint32 cutOffTime
    ) public {
        // Given: An oracle with a cut-off time at or before the block timestamp.
        cutOffTime = uint32(bound(cutOffTime, 1, block.timestamp));
        vm.prank(users.owner);
        uint256 oracleId = chainlinkOM.addOracle(address(mockOracles.token3ToToken4), "TOKEN3", "TOKEN4", cutOffTime);

        // And: The last round is not stale and has no negative answer, but has a zero roundId.
        rate = bound(rate, 0, uint256(type(int256).max));
        updatedAt = bound(updatedAt, block.timestamp - cutOffTime + 1, block.timestamp);
        vm.mockCall(
            address(mockOracles.token3ToToken4),
            abi.encodeWithSelector(ArcadiaOracle.latestRoundData.selector),
            abi.encode(uint80(0), int256(rate), updatedAt, updatedAt, uint80(0))
        );

        // When: sender checks if the oracle is active.
        vm.prank(sender);
        bool active = chainlinkOM.isActive(oracleId);

        // Then: The oracle is not active.
        assertFalse(active);
    }

    function testFuzz_Success_isActive_NegativeAnswer(address sender, int192 price, uint32 cutOffTime) public {
        price = int192(int256(bound(price, 1, type(int192).max)));
        price = -price;

        vm.prank(users.owner);
        uint256 oracleId = chainlinkOM.addOracle(address(mockOracles.token3ToToken4), "TOKEN3", "TOKEN4", cutOffTime);

        vm.prank(users.transmitter);
        mockOracles.token3ToToken4.transmit(price);

        vm.prank(sender);
        assertFalse(chainlinkOM.isActive(oracleId));
    }

    function testFuzz_Success_isActive_ZeroRoundIdNegativeAnswer(address sender, int256 rate, uint32 cutOffTime)
        public
    {
        // Given: An oracle that is not stale.
        cutOffTime = uint32(bound(cutOffTime, 1, type(uint32).max));
        vm.warp(cutOffTime);
        vm.prank(users.owner);
        uint256 oracleId = chainlinkOM.addOracle(address(mockOracles.token3ToToken4), "TOKEN3", "TOKEN4", cutOffTime);

        // And: The last round has a zero roundId and a negative answer.
        rate = bound(rate, type(int256).min, -1);
        vm.mockCall(
            address(mockOracles.token3ToToken4),
            abi.encodeWithSelector(ArcadiaOracle.latestRoundData.selector),
            abi.encode(0, rate, block.timestamp, block.timestamp, 0)
        );

        // When: sender checks if the oracle is active.
        vm.prank(sender);
        bool active = chainlinkOM.isActive(oracleId);

        // Then: The oracle is not active.
        assertFalse(active);
    }

    function testFuzz_Success_isActive_StaleOracle(address sender, int192 price, uint32 timePassed, uint32 cutOffTime)
        public
    {
        price = int192(int256(bound(price, 0, type(int192).max)));
        timePassed = uint32(bound(timePassed, cutOffTime, type(uint32).max));

        vm.prank(users.owner);
        uint256 oracleId = chainlinkOM.addOracle(address(mockOracles.token3ToToken4), "TOKEN3", "TOKEN4", cutOffTime);

        vm.prank(users.transmitter);
        mockOracles.token3ToToken4.transmit(price);

        vm.warp(block.timestamp + timePassed);

        vm.prank(sender);
        assertFalse(chainlinkOM.isActive(oracleId));
    }

    function testFuzz_Success_isActive_ExactlyCutOffTime(address sender, uint256 price, uint32 cutOffTime) public {
        price = bound(price, 0, uint256(type(int256).max));

        vm.prank(users.owner);
        uint256 oracleId = chainlinkOM.addOracle(address(mockOracles.token3ToToken4), "TOKEN3", "TOKEN4", cutOffTime);

        vm.prank(users.transmitter);
        mockOracles.token3ToToken4.transmit(int256(price));

        // Given: The last round is exactly "cutOffTime" old.
        vm.warp(block.timestamp + cutOffTime);

        vm.prank(sender);
        assertFalse(chainlinkOM.isActive(oracleId));
    }

    function testFuzz_Success_isActive_FuturePrice(address sender, int192 price, uint32 cutOffTime) public {
        price = int192(int256(bound(price, 0, type(int192).max)));
        cutOffTime = uint32(bound(cutOffTime, 1, type(uint32).max));

        vm.prank(users.owner);
        uint256 oracleId = chainlinkOM.addOracle(address(mockOracles.token3ToToken4), "TOKEN3", "TOKEN4", cutOffTime);

        //to not run into an underflow
        vm.warp(uint256(cutOffTime) + 1);

        vm.prank(users.transmitter);
        mockOracles.token3ToToken4.transmit(price);

        vm.warp(cutOffTime);

        vm.prank(sender);
        assertFalse(chainlinkOM.isActive(oracleId));
    }

    function testFuzz_Success_isActive_HealthyOracle(address sender, int192 price, uint32 timePassed, uint32 cutOffTime)
        public
    {
        price = int192(int256(bound(price, 0, type(int192).max)));
        cutOffTime = uint32(bound(cutOffTime, 1, type(uint32).max));
        timePassed = uint32(bound(timePassed, 0, cutOffTime - 1));

        vm.prank(users.owner);
        uint256 oracleId = chainlinkOM.addOracle(address(mockOracles.token3ToToken4), "TOKEN3", "TOKEN4", cutOffTime);

        //to not run into an underflow
        vm.warp(cutOffTime);

        vm.prank(users.transmitter);
        mockOracles.token3ToToken4.transmit(price);

        vm.warp(block.timestamp + timePassed);

        vm.prank(sender);
        assertTrue(chainlinkOM.isActive(oracleId));
    }

    function testFuzz_Success_isActive_ReactivateOracle(
        address sender,
        int192 price,
        uint32 timePassed,
        uint32 cutOffTime
    ) public {
        price = int192(int256(bound(price, 0, type(int192).max)));
        cutOffTime = uint32(bound(cutOffTime, 1, type(uint32).max));
        timePassed = uint32(bound(timePassed, cutOffTime, type(uint32).max));

        vm.prank(users.owner);
        uint256 oracleId = chainlinkOM.addOracle(address(mockOracles.token3ToToken4), "TOKEN3", "TOKEN4", cutOffTime);

        //to not run into an underflow
        vm.warp(cutOffTime);

        vm.prank(users.transmitter);
        mockOracles.token3ToToken4.transmit(price);

        vm.warp(block.timestamp + timePassed);

        vm.prank(sender);
        assertFalse(chainlinkOM.isActive(oracleId));

        // Given: Oracle is operating again.
        vm.prank(users.transmitter);
        mockOracles.token3ToToken4.transmit(price);

        vm.prank(sender);
        assertTrue(chainlinkOM.isActive(oracleId));
    }
}
