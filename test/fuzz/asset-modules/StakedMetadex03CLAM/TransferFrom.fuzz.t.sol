/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { StakedMetadex03CLAM_Fuzz_Test } from "./_StakedMetadex03CLAM.fuzz.t.sol";
import { StakedSlipstreamAM } from "../../../../src/asset-modules/Slipstream/StakedSlipstreamAM.sol";

/**
 * @notice Fuzz tests for the function "transferFrom" of contract "StakedMetadex03CLAM".
 */
contract TransferFrom_StakedMetadex03CLAM_Fuzz_Test is StakedMetadex03CLAM_Fuzz_Test {
    /*//////////////////////////////////////////////////////////////
                              SETUP
    //////////////////////////////////////////////////////////////*/

    function setUp() public override {
        StakedMetadex03CLAM_Fuzz_Test.setUp();

        deployStakedMetadex03CLAM();
    }

    /*//////////////////////////////////////////////////////////////
                              TESTS
    //////////////////////////////////////////////////////////////*/

    function testFuzz_Success_transferFrom(
        StakedSlipstreamAM.PositionState memory position,
        uint256 emissions,
        int24 tick,
        address recipient
    ) public {
        // Given: A staked position whose emissions exceed the wei its share can round away.
        emissions = bound(emissions, 2, MAX_BASE_RATE);
        uint256 assetId = _initStakedPositionWithEarned(position, emissions, tick);
        uint256 rewards = stakedMetadex03CLAM.rewardOf(assetId);
        assertGt(rewards, 0);

        // And: The recipient is not the owner and has no code.
        vm.assume(recipient != address(0));
        vm.assume(recipient != users.liquidityProvider);
        vm.assume(recipient.code.length == 0);

        // When: The owner transfers the position.
        vm.prank(users.liquidityProvider);
        stakedMetadex03CLAM.transferFrom(users.liquidityProvider, recipient, assetId);

        // Then: The recipient owns the position.
        assertEq(stakedMetadex03CLAM.ownerOf(assetId), recipient);

        // And: The earlier owner can not claim its reward.
        vm.prank(users.liquidityProvider);
        vm.expectRevert(StakedSlipstreamAM.NotOwner.selector);
        stakedMetadex03CLAM.claimReward(assetId);

        // And: The recipient claims all of it.
        vm.prank(recipient);
        stakedMetadex03CLAM.claimReward(assetId);
        assertEq(stakedMetadex03CLAM.REWARD_TOKEN().balanceOf(recipient), rewards);
    }
}
