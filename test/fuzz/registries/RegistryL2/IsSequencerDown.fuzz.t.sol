/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { RegistryL2_Fuzz_Test } from "./_RegistryL2.fuzz.t.sol";
import { stdError } from "../../../../lib/forge-std/src/StdError.sol";

/**
 * @notice Fuzz tests for the function "_isSequencerDown" of contract "RegistryL2".
 */
// forge-lint: disable-next-item(unsafe-typecast)
contract IsSequencerDown_RegistryL2_Fuzz_Test is RegistryL2_Fuzz_Test {
    /* ///////////////////////////////////////////////////////////////
                              SETUP
    /////////////////////////////////////////////////////////////// */

    function setUp() public override {
        RegistryL2_Fuzz_Test.setUp();
    }

    /*//////////////////////////////////////////////////////////////
                              TESTS
    //////////////////////////////////////////////////////////////*/
    function testFuzz_Revert_isSequencerDown_StartedInFuture(
        int256 answer,
        uint256 startedAt,
        uint64 gracePeriod,
        uint32 currentTime
    ) public {
        // Given: A random time.
        vm.warp(currentTime);

        // And: Sequencer is online since a time in the future.
        vm.assume(answer != 1);
        startedAt = bound(startedAt, uint256(currentTime) + 1, type(uint256).max);
        sequencerUptimeOracle.setLatestRoundData(answer, startedAt);

        // And: A random gracePeriod.
        vm.prank(creditorUsd.riskManager());
        registry.setRiskParameters(address(creditorUsd), 0, gracePeriod, type(uint64).max);

        // When: "_isSequencerDown()" is called.
        // Then: It reverts.
        vm.expectRevert(stdError.arithmeticError);
        registry.isSequencerDown(address(creditorUsd));
    }

    function testFuzz_Success_isSequencerDown_SequencerDown(uint32 gracePeriod, uint32 startedAt, uint32 currentTime)
        public
    {
        // Given: A random time.
        vm.warp(currentTime);

        // And: Sequencer is down.
        sequencerUptimeOracle.setLatestRoundData(1, startedAt);

        // And: A random gracePeriod.
        vm.prank(creditorUsd.riskManager());
        registry.setRiskParameters(address(creditorUsd), 0, gracePeriod, type(uint64).max);

        // When: "_isSequencerDown()" is called.
        (bool success, bool sequencerDown) = registry.isSequencerDown(address(creditorUsd));

        // Then: Correct variables are returned.
        assertTrue(success);
        assertTrue(sequencerDown);
    }

    function testFuzz_Success_isSequencerDown_GracePeriodNotPassed(
        uint32 gracePeriod,
        uint32 startedAt,
        uint32 currentTime
    ) public {
        // Given: A random time.
        currentTime = uint32(bound(currentTime, 0, type(uint32).max - 1));
        vm.warp(currentTime);

        // And: Sequencer is online.
        startedAt = uint32(bound(startedAt, 0, currentTime));
        sequencerUptimeOracle.setLatestRoundData(0, startedAt);

        // And: Grace period did not pass.
        gracePeriod = uint32(bound(gracePeriod, currentTime - startedAt + 1, type(uint32).max));
        vm.prank(creditorUsd.riskManager());
        registry.setRiskParameters(address(creditorUsd), 0, gracePeriod, type(uint64).max);

        // When: "_isSequencerDown()" is called.
        (bool success, bool sequencerDown) = registry.isSequencerDown(address(creditorUsd));

        // Then: Correct variables are returned.
        assertTrue(success);
        assertTrue(sequencerDown);
    }

    function testFuzz_Success_isSequencerDown_SequencerUp(uint32 gracePeriod, uint32 startedAt, uint32 currentTime)
        public
    {
        // Given: A random time.
        currentTime = uint32(bound(currentTime, 0, type(uint32).max));
        vm.warp(currentTime);

        // Given: sequencer is back online.
        startedAt = uint32(bound(startedAt, 0, currentTime));
        sequencerUptimeOracle.setLatestRoundData(0, startedAt);

        // And: Grace period did pass.
        gracePeriod = uint32(bound(gracePeriod, 0, currentTime - startedAt));
        vm.prank(creditorUsd.riskManager());
        registry.setRiskParameters(address(creditorUsd), 0, gracePeriod, type(uint64).max);

        // When: "_isSequencerDown()" is called.
        (bool success, bool sequencerDown) = registry.isSequencerDown(address(creditorUsd));

        // Then: Correct variables are returned.
        assertTrue(success);
        assertFalse(sequencerDown);
    }

    function testFuzz_Success_isSequencerDown_RevertingOracle(uint32 gracePeriod, uint32 currentTime) public {
        // Given: A random time.
        vm.warp(currentTime);

        // And: sequencer oracle will revert.
        sequencerUptimeOracle.setRevertsFlag(true);

        // And: a random gracePeriod.
        vm.prank(creditorUsd.riskManager());
        registry.setRiskParameters(address(creditorUsd), 0, gracePeriod, type(uint64).max);

        // When: "_isSequencerDown()" is called.
        (bool success, bool sequencerDown) = registry.isSequencerDown(address(creditorUsd));

        // Then: Correct variables are returned.
        assertFalse(success);
        assertFalse(sequencerDown);
    }

    function testFuzz_Success_isSequencerDown_RandomAnswer(
        uint32 gracePeriod,
        uint32 startedAt,
        uint32 currentTime,
        int256 answer
    ) public {
        // Given: A random time.
        currentTime = uint32(bound(currentTime, 0, type(uint32).max));
        vm.warp(currentTime);

        // Given: Oracle outputs random answer, not 0.
        startedAt = uint32(bound(startedAt, 0, currentTime));
        vm.assume(answer != 1);
        sequencerUptimeOracle.setLatestRoundData(answer, startedAt);

        // And: Grace period did pass.
        gracePeriod = uint32(bound(gracePeriod, 0, currentTime - startedAt));
        vm.prank(creditorUsd.riskManager());
        registry.setRiskParameters(address(creditorUsd), 0, gracePeriod, type(uint64).max);

        // When: "_isSequencerDown()" is called.
        (bool success, bool sequencerDown) = registry.isSequencerDown(address(creditorUsd));

        // Then: Correct variables are returned.
        assertTrue(success);
        assertFalse(sequencerDown);
    }
}
