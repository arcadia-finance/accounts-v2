/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { ERC20 } from "../../../../lib/solmate/src/tokens/ERC20.sol";
import { ILeafVoter } from "../../../utils/fixtures/metadex03/interfaces/ILeafVoter.sol";
import { StakedMetadex03AM_Fuzz_Test } from "./_StakedMetadex03AM.fuzz.t.sol";

/**
 * @notice Fuzz tests for the function "burn" of contract "StakedMetadex03AM".
 */
// forge-lint: disable-next-item(unsafe-typecast)
contract Burn_StakedMetadex03AM_Fuzz_Test is StakedMetadex03AM_Fuzz_Test {
    /* ///////////////////////////////////////////////////////////////
                              SETUP
    /////////////////////////////////////////////////////////////// */

    function setUp() public virtual override {
        StakedMetadex03AM_Fuzz_Test.setUp();
    }

    /* ///////////////////////////////////////////////////////////////
                              TESTS
    /////////////////////////////////////////////////////////////// */

    function testFuzz_Success_burn_PenaltyWindowOpen(
        uint128 amount,
        uint256 emissions,
        uint256 minStakeBlocks,
        uint256 penaltyRate,
        uint256 blocksPassed
    ) public {
        // Given: A position minted in a gauge whose GaugeFactory penalises an early unstake.
        minStakeBlocks = bound(minStakeBlocks, 1, MAX_MIN_STAKE_BLOCKS);
        penaltyRate = bound(penaltyRate, 1, MAX_PIPS);
        _addGaugeWithPenalty(minStakeBlocks, penaltyRate);
        amount = uint128(bound(amount, 1, type(uint128).max));
        uint256 positionId = _mintPosition(users.accountOwner, amount);
        address staker = stakedMetadex03AM.getStaker(positionId);

        // And: Emissions accrue, above what a penalty of a single pip rounds away.
        emissions = bound(emissions, MAX_PIPS + uint256(amount) / PRECISION + GAUGE_ROUNDING_WEI, type(uint128).max);
        addEmissionsToGauge(address(metadex03Gauge), emissions);

        // And: The penalty window of its own deposit is still open.
        uint256 depositBlock = metadex03Gauge.depositBlock(staker);
        vm.roll(depositBlock + minStakeBlocks);
        uint256 gross = metadex03Gauge.earned(staker);
        blocksPassed = bound(blocksPassed, 0, minStakeBlocks - 1);
        vm.roll(depositBlock + blocksPassed);
        uint256 net = metadex03Gauge.earned(staker);
        assertLt(net, gross);

        // When: The owner burns the position.
        vm.prank(users.accountOwner);
        stakedMetadex03AM.burn(positionId);

        // Then: The owner received its stake and the reward after the penalty.
        assertEq(metadex03Pool.balanceOf(users.accountOwner), amount);
        assertEq(ERC20(receiptToken).balanceOf(users.accountOwner), net);

        // And: The position is burned.
        assertEq(stakedMetadex03AM.balanceOf(users.accountOwner), 0);
        assertEq(metadex03Gauge.balanceOf(staker), 0);
    }

    function testFuzz_Success_burn_DonatedStake(uint128 amount, uint128 donation, uint256 emissions) public {
        // Given: A position in the gauge.
        amount = uint128(bound(amount, 1, type(uint128).max));
        _addGauge();
        uint256 positionId = _mintPosition(users.accountOwner, amount);
        address staker = stakedMetadex03AM.getStaker(positionId);

        // And: A third party deposits a stake on behalf of the staker of the position.
        donation = uint128(bound(donation, 1, type(uint128).max));
        deal(address(metadex03Pool), users.liquidityProvider, donation);
        vm.startPrank(users.liquidityProvider);
        metadex03Pool.approve(address(metadex03Gauge), donation);
        metadex03Gauge.depositFor(donation, staker);
        vm.stopPrank();

        // And: Emissions accrue to the gauge, within its uint128 reward share.
        emissions = bound(emissions, 0, type(uint128).max);
        addEmissionsToGauge(address(metadex03Gauge), emissions);
        uint256 earned = metadex03Gauge.earned(staker);

        // When: The owner burns the position.
        vm.prank(users.accountOwner);
        stakedMetadex03AM.burn(positionId);

        // Then: The owner received its own stake and all its staker earned.
        assertEq(metadex03Pool.balanceOf(users.accountOwner), amount);
        assertEq(ERC20(receiptToken).balanceOf(users.accountOwner), earned);

        // And: The position is burned, the stake of the third party stays in the gauge.
        assertEq(stakedMetadex03AM.balanceOf(users.accountOwner), 0);
        assertEq(metadex03Gauge.balanceOf(staker), donation);
    }

    function testFuzz_Success_burn_ChainPaused_NonZeroEarned(uint128 amount, uint256 emissions) public {
        // Given: A position with earned emissions, above what the gauge floors away.
        amount = uint128(bound(amount, 1, type(uint128).max));
        emissions = bound(emissions, uint256(amount) / PRECISION + GAUGE_ROUNDING_WEI, type(uint128).max);
        uint256 positionId = _initPositionWithEarned(amount, emissions);
        address staker = stakedMetadex03AM.getStaker(positionId);
        uint256 earned = metadex03Gauge.earned(staker);
        assertGt(earned, 0);

        // And: The chain is paused.
        setChainStatus(ILeafVoter.ChainStatus.Paused);

        // When: The owner burns the position.
        vm.prank(users.accountOwner);
        stakedMetadex03AM.burn(positionId);

        // Then: The owner received its stake and the gauge defers the emissions of the staker.
        assertEq(metadex03Pool.balanceOf(users.accountOwner), amount);
        assertEq(ERC20(receiptToken).balanceOf(users.accountOwner), 0);
        assertEq(metadex03Gauge.deferredEmissions(staker), earned);

        // And: The position is burned.
        assertEq(stakedMetadex03AM.balanceOf(users.accountOwner), 0);
        assertEq(metadex03Gauge.balanceOf(staker), 0);
    }

    function testFuzz_Success_burn_ChainSunset_NonZeroEarned(uint128 amount, uint256 emissions) public {
        // Given: A position with earned emissions, above what the gauge floors away.
        amount = uint128(bound(amount, 1, type(uint128).max));
        emissions = bound(emissions, uint256(amount) / PRECISION + GAUGE_ROUNDING_WEI, type(uint128).max);
        uint256 positionId = _initPositionWithEarned(amount, emissions);
        address staker = stakedMetadex03AM.getStaker(positionId);
        uint256 earned = metadex03Gauge.earned(staker);
        assertGt(earned, 0);

        // And: The chain is sunset.
        setChainStatus(ILeafVoter.ChainStatus.Sunset);

        // When: The owner burns the position.
        vm.prank(users.accountOwner);
        stakedMetadex03AM.burn(positionId);

        // Then: The owner received its stake and the earned emissions of the staker.
        assertEq(metadex03Pool.balanceOf(users.accountOwner), amount);
        assertEq(ERC20(receiptToken).balanceOf(users.accountOwner), earned);
        assertEq(metadex03Gauge.deferredEmissions(staker), 0);

        // And: The position is burned.
        assertEq(stakedMetadex03AM.balanceOf(users.accountOwner), 0);
        assertEq(metadex03Gauge.balanceOf(staker), 0);
    }
}
