/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { IMetadex03Gauge } from "../../../../src/asset-modules/Metadex03/interfaces/IMetadex03Gauge.sol";
import { PenaltyWindows_Fuzz_Test } from "./_PenaltyWindows.fuzz.t.sol";

/**
 * @notice Fuzz tests for the function "isOpen" of library "PenaltyWindows".
 */
contract IsOpen_PenaltyWindows_Fuzz_Test is PenaltyWindows_Fuzz_Test {
    /* ///////////////////////////////////////////////////////////////
                              SETUP
    /////////////////////////////////////////////////////////////// */

    function setUp() public override {
        PenaltyWindows_Fuzz_Test.setUp();
    }

    /*//////////////////////////////////////////////////////////////
                              TESTS
    //////////////////////////////////////////////////////////////*/
    function testFuzz_Success_isOpen_NoStake(
        address account,
        uint256 minStakeBlocks,
        uint256 penaltyRate,
        uint256 blockNumber
    ) public {
        // Given: A gauge with a penalty for an early unstake.
        minStakeBlocks = bound(minStakeBlocks, 1, MAX_MIN_STAKE_BLOCKS);
        penaltyRate = bound(penaltyRate, 1, MAX_PIPS);
        setPenaltyConfig(address(metadex03Gauge), minStakeBlocks, penaltyRate);

        // And: A block for which the gauge sees a penalty for an account without a stake.
        vm.roll(bound(blockNumber, 0, minStakeBlocks - 1));
        assertTrue(IMetadex03Gauge(address(metadex03Gauge)).isPenaltyActive(account));

        // When: Calling isOpen.
        // Then: The penalty window is not open.
        assertFalse(penaltyWindows.isOpen(address(metadex03Gauge), account));
    }

    function testFuzz_Success_isOpen_Stake(
        uint256 amount,
        uint256 minStakeBlocks,
        uint256 penaltyRate,
        uint256 blocksPassed
    ) public {
        // Given: A gauge with a penalty for an early unstake.
        minStakeBlocks = bound(minStakeBlocks, 1, MAX_MIN_STAKE_BLOCKS);
        penaltyRate = bound(penaltyRate, 1, MAX_PIPS);
        setPenaltyConfig(address(metadex03Gauge), minStakeBlocks, penaltyRate);

        // And: An account with a stake.
        amount = bound(amount, 1, type(uint256).max);
        deal(address(metadex03Pool), users.liquidityProvider, amount);
        vm.startPrank(users.liquidityProvider);
        metadex03Pool.approve(address(metadex03Gauge), amount);
        metadex03Gauge.deposit(amount);
        vm.stopPrank();

        // And: Any number of blocks after the deposit.
        blocksPassed = bound(blocksPassed, 0, 2 * minStakeBlocks);
        vm.roll(vm.getBlockNumber() + blocksPassed);

        // When: Calling isOpen.
        // Then: The penalty window is open until the minimum number of blocks has passed.
        assertEq(penaltyWindows.isOpen(address(metadex03Gauge), users.liquidityProvider), blocksPassed < minStakeBlocks);
    }
}
