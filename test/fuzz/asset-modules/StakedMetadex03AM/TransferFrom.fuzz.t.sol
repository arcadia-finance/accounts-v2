/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { StakedMetadex03AM_Fuzz_Test, StakingAM } from "./_StakedMetadex03AM.fuzz.t.sol";

/**
 * @notice Fuzz tests for the function "transferFrom" of contract "StakedMetadex03AM".
 */
contract TransferFrom_StakedMetadex03AM_Fuzz_Test is StakedMetadex03AM_Fuzz_Test {
    /*//////////////////////////////////////////////////////////////
                              SETUP
    //////////////////////////////////////////////////////////////*/

    function setUp() public override {
        StakedMetadex03AM_Fuzz_Test.setUp();
    }

    /*//////////////////////////////////////////////////////////////
                              TESTS
    //////////////////////////////////////////////////////////////*/

    function testFuzz_Success_transferFrom(uint128 amount, uint256 emissions, address recipient) public {
        // Given: A position with earned emissions, above what the gauge floors away.
        amount = uint128(bound(amount, 1, type(uint128).max));
        emissions = bound(emissions, uint256(amount) / PRECISION + GAUGE_ROUNDING_WEI, type(uint128).max);
        uint256 positionId = _initPositionWithEarned(amount, emissions);
        uint256 rewards = stakedMetadex03AM.rewardOf(positionId);
        assertGt(rewards, 0);

        // And: The recipient is not the owner and has no code.
        vm.assume(recipient != address(0));
        vm.assume(recipient != users.accountOwner);
        vm.assume(recipient.code.length == 0);

        // When: The owner transfers the position.
        vm.prank(users.accountOwner);
        stakedMetadex03AM.transferFrom(users.accountOwner, recipient, positionId);

        // Then: The recipient owns the position.
        assertEq(stakedMetadex03AM.ownerOf(positionId), recipient);

        // And: The earlier owner can not claim its reward.
        vm.prank(users.accountOwner);
        vm.expectRevert(StakingAM.NotOwner.selector);
        stakedMetadex03AM.claimReward(positionId);

        // And: The recipient claims all of it.
        vm.prank(recipient);
        stakedMetadex03AM.claimReward(positionId);
        assertEq(stakedMetadex03AM.REWARD_TOKEN().balanceOf(recipient), rewards);
    }
}
