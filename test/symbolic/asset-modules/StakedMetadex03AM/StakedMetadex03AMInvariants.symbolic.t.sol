/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { ERC20Mock } from "../../../utils/mocks/tokens/ERC20Mock.sol";
import { GaugeFactoryMock } from "./GaugeFactoryMock.sol";
import { ILeafVoter } from "../../../../src/asset-modules/Metadex03/interfaces/ILeafVoter.sol";
import { LeafVoterMock } from "./LeafVoterMock.sol";
import { StakedMetadex03AM } from "../../../../src/asset-modules/Metadex03/StakedMetadex03AM.sol";
import { StakedPosition_Symbolic_Test } from "./StakedPosition.symbolic.t.sol";
import { StakingAM } from "../../../../src/asset-modules/abstracts/AbstractStakingAM.sol";
import { V2Gauge } from "../../../../lib/metadex/V3/src/gauges/V2Gauge.sol";

/**
 * @notice Symbolic tests for the invariants of the contract "StakedMetadex03AM" with the gauge of Metadex03.
 */
contract StakedMetadex03AMInvariants_Symbolic_Test is StakedPosition_Symbolic_Test {
    /* //////////////////////////////////////////////////////////////
                                CONSTANTS
    ////////////////////////////////////////////////////////////// */

    uint256 internal constant GAUGE_BALANCE_OF_SLOT = 7;
    uint256 internal constant GAUGE_DEFERRED_EMISSIONS_SLOT = 11;
    uint256 internal constant GAUGE_DEPOSIT_BLOCK_SLOT = 8;
    uint256 internal constant GAUGE_REWARDS_SLOT = 10;
    bytes32 internal constant GAUGE_STAKING_TOKEN_SLOT = bytes32(uint256(4));
    bytes32 internal constant GAUGE_TOTAL_SUPPLY_SLOT = bytes32(uint256(6));
    uint256 internal constant PENDING_REDEEMS_SLOT = 0;

    /* //////////////////////////////////////////////////////////////
                                 STRUCTS
    ////////////////////////////////////////////////////////////// */

    struct ChainState {
        bool isRoot;
        uint256 minRedeemAmount;
        uint256 status;
        bool mintReverts;
        uint256 pendingRedeems;
        uint256 rewardBalance;
        uint256 stake;
        uint256 deferredEmissions;
        uint256 depositBlock;
        uint256 blockNumber;
        uint256 rewards;
        bool takesShares;
        uint256 minStakeBlocks;
    }

    /* //////////////////////////////////////////////////////////////
                             TEST CONTRACTS
    ////////////////////////////////////////////////////////////// */

    GaugeFactoryMock internal gaugeFactory;
    address internal staker;

    /* //////////////////////////////////////////////////////////////
                                  SETUP
    ////////////////////////////////////////////////////////////// */

    function setUp() public virtual override {
        super.setUp();
        asset = address(new ERC20Mock("", "", 18));
        rewardToken = address(new ERC20Mock("", "", 18));
        LeafVoterMock voter = new LeafVoterMock(rewardToken);
        leafVoter = address(voter);
        handler = address(voter.HANDLER());
        gaugeFactory = new GaugeFactoryMock();
        gauge = address(new V2Gauge(leafVoter, address(gaugeFactory)));
        vm.store(gauge, GAUGE_STAKING_TOKEN_SLOT, toWord(asset));
        stakedAMOnLeaf = deployStakedAM(false, 0);
    }

    /* //////////////////////////////////////////////////////////////
                              HELPER FUNCTIONS
    ////////////////////////////////////////////////////////////// */

    function setState(Position memory position, ChainState memory chain) internal {
        // Stages any live position and chain for which the invariants hold.
        vm.assume(chain.status <= uint256(type(ILeafVoter.ChainStatus).max));
        if (chain.isRoot) {
            stakedAMOnRoot = deployStakedAM(true, chain.minRedeemAmount);
            vm.assume(chain.pendingRedeems == 0 || chain.pendingRedeems < chain.minRedeemAmount);
        } else {
            chain.minRedeemAmount = 0;
            chain.pendingRedeems = 0;
        }
        vm.assume(chain.rewardBalance <= type(uint120).max && chain.pendingRedeems <= type(uint120).max);
        vm.assume(chain.rewards <= type(uint120).max && chain.deferredEmissions <= type(uint120).max);
        vm.assume(position.lastRewardBalance <= chain.rewardBalance);
        vm.assume(position.bookedSurplus <= position.lastRewardBalance);
        vm.assume(position.lastRewardPosition <= position.lastRewardBalance - position.bookedSurplus);
        vm.assume(position.amountStaked > 0 && position.amountStaked <= position.totalStaked);
        vm.assume(chain.stake >= position.amountStaked && chain.stake <= type(uint128).max);
        vm.assume(chain.depositBlock > 0 && chain.depositBlock <= chain.blockNumber);
        vm.assume(chain.blockNumber <= type(uint64).max && chain.minStakeBlocks <= type(uint64).max);
        vm.assume(position.balance > 0);
        vm.roll(chain.blockNumber);
        position.id = 1;
        position.locked = 1;
        setPosition(position, chain.isRoot);
        staker = setStaker(position.id);
        LeafVoterMock(leafVoter)
            .setChain(chain.isRoot, chain.minRedeemAmount, ILeafVoter.ChainStatus(chain.status), chain.mintReverts);
        if (chain.takesShares) {
            chain.rewards = 1e18;
            gaugeFactory.setConfig(chain.minStakeBlocks, 250_000, 100_000);
        }
        vm.store(handler, mappingSlot(address(stakedAM), PENDING_REDEEMS_SLOT, 0), bytes32(chain.pendingRedeems));
        vm.store(gauge, mappingSlot(staker, GAUGE_BALANCE_OF_SLOT, 0), bytes32(chain.stake));
        vm.store(gauge, mappingSlot(staker, GAUGE_DEFERRED_EMISSIONS_SLOT, 0), bytes32(chain.deferredEmissions));
        vm.store(gauge, mappingSlot(staker, GAUGE_DEPOSIT_BLOCK_SLOT, 0), bytes32(chain.depositBlock));
        vm.store(gauge, mappingSlot(staker, GAUGE_REWARDS_SLOT, 0), bytes32(chain.rewards));
        vm.store(gauge, GAUGE_TOTAL_SUPPLY_SLOT, bytes32(chain.stake));
        vm.startPrank(staker);
        V2Gauge(gauge).setApprovalForAll(address(stakedAM), true);
        V2Gauge(gauge).approveForClaim(address(stakedAM), true);
        ERC20Mock(asset).approve(gauge, type(uint256).max);
        vm.stopPrank();
        ERC20Mock(asset).mint(gauge, chain.stake);
        ERC20Mock(rewardToken).mint(address(stakedAM), chain.rewardBalance);
    }

    function getReward(uint256 id) internal view returns (uint256 reward) {
        (bool success, bytes memory result) = address(stakedAM).staticcall(abi.encodeCall(StakingAM.rewardOf, (id)));
        assertTrue(success);
        reward = abi.decode(result, (uint256));
    }

    function mints(ChainState memory chain) internal pure returns (bool) {
        return !chain.mintReverts
            && (chain.status == uint256(ILeafVoter.ChainStatus.Active)
                || chain.status == uint256(ILeafVoter.ChainStatus.Sunset));
    }

    function claims(Position memory position, ChainState memory chain, uint256 earned) internal pure returns (bool) {
        if (position.owner != CALLER) return false;
        if (chain.takesShares && chain.minStakeBlocks > 0) {
            if (chain.blockNumber < chain.depositBlock + chain.minStakeBlocks) return false;
        }
        return earned == 0 || mints(chain);
    }

    function assertRewards(Position memory position, ChainState memory chain, uint256 reward, uint256 rewards)
        internal
        view
    {
        address target = address(stakedAM);
        uint256 received = ERC20Mock(rewardToken).totalSupply() - chain.rewardBalance;
        uint256 rewardBalance = ERC20Mock(rewardToken).balanceOf(target);
        assertEq(ERC20Mock(rewardToken).balanceOf(CALLER), rewards);
        assertEq(rewardBalance + rewards, chain.rewardBalance + received);
        assertEq(uint256(vm.load(target, lastRewardBalanceSlot)), rewardBalance);
        assertEq(uint256(vm.load(target, mappingSlot(position.id, positionStateSlot, 2))), reward);
        uint256 rewardsOfOthers = position.lastRewardBalance - position.bookedSurplus - position.lastRewardPosition;
        assertEq(uint256(vm.load(target, bookedSurplusSlot)) + rewardsOfOthers + reward, rewardBalance);
        assertEq(stakedAM.claimableSurplus() + rewardsOfOthers + reward, rewardBalance);
    }

    function assertStake(Position memory position, ChainState memory chain, uint256 amountStaked) internal view {
        address target = address(stakedAM);
        assertEq(uint128(uint256(vm.load(target, mappingSlot(position.id, positionStateSlot, 1)))), amountStaked);
        assertEq(V2Gauge(gauge).balanceOf(staker) + position.amountStaked, chain.stake + amountStaked);
        assertEq(stakedAM.totalStaked(asset) + position.amountStaked, position.totalStaked + amountStaked);
    }

    function assertDecreaseLiquidity(Position memory position, ChainState memory chain, uint128 amount) internal {
        position.owner = CALLER;
        setState(position, chain);
        vm.assume(amount > 0 && amount <= position.amountStaked);
        uint256 earned = V2Gauge(gauge).earned(staker);
        uint256 reward = mints(chain) ? getReward(position.id) : position.lastRewardPosition;

        vm.prank(CALLER);
        (bool success, bytes memory result) =
            address(stakedAM).call(abi.encodeCall(StakingAM.decreaseLiquidity, (position.id, amount)));

        assertTrue(success);
        assertEq(abi.decode(result, (uint256)), reward);
        assertLe(reward, position.lastRewardPosition + chain.rewards);
        assertRewards(position, chain, 0, reward);
        assertStake(position, chain, position.amountStaked - amount);
        assertEq(ERC20Mock(asset).balanceOf(CALLER), amount);
        assertEq(V2Gauge(gauge).deferredEmissions(staker), mints(chain) ? 0 : earned);
    }

    /* //////////////////////////////////////////////////////////////
                                  TESTS
    ////////////////////////////////////////////////////////////// */

    /// forge-config: default.symbolic.max_depth = 100000
    function prove_claimReward_PaysWhatRewardOfReturnsAndAtMostTheEmissionsOfThePosition(
        Position memory position,
        ChainState memory chain
    ) public {
        // Given: Any position and chain with the invariants.
        setState(position, chain);
        uint256 earned = V2Gauge(gauge).earned(staker);
        uint256 reward = getReward(position.id);

        // When: The caller claims the rewards.
        vm.prank(CALLER);
        (bool success, bytes memory result) =
            address(stakedAM).call(abi.encodeCall(StakingAM.claimReward, (position.id)));

        // Then: It reverts for a stranger, an open penalty window and a mint that reverts.
        assertEq(success, claims(position, chain, earned));
        if (!success) return;

        // And: It pays what rewardOf returned, at most the stored rewards and own emissions.
        assertEq(abi.decode(result, (uint256)), reward);
        assertLe(reward, position.lastRewardPosition + chain.rewards);
        assertRewards(position, chain, 0, reward);
        assertStake(position, chain, position.amountStaked);
    }

    /// forge-config: default.symbolic.max_depth = 100000
    function prove_increaseLiquidity_StoresWhatRewardOfReturnsAndAtMostTheEmissionsOfThePosition(
        Position memory position,
        ChainState memory chain,
        uint128 amount
    ) public {
        // Given: Any position and chain with the invariants, and an amount that fits.
        setState(position, chain);
        vm.assume(amount > 0 && amount <= type(uint128).max - position.totalStaked);
        ERC20Mock(asset).mint(CALLER, amount);
        vm.prank(CALLER);
        ERC20Mock(asset).approve(address(stakedAM), amount);
        uint256 earned = V2Gauge(gauge).earned(staker);
        uint256 reward = getReward(position.id);

        // When: The caller increases the liquidity.
        vm.prank(CALLER);
        (bool success,) = address(stakedAM).call(abi.encodeCall(StakingAM.increaseLiquidity, (position.id, amount)));

        // Then: It reverts for a stranger, an open penalty window and a mint that reverts.
        assertEq(success, claims(position, chain, earned));
        if (!success) return;

        // And: It stores what rewardOf returned, at most the stored rewards and own emissions.
        assertLe(reward, position.lastRewardPosition + chain.rewards);
        assertRewards(position, chain, reward, 0);
        assertStake(position, chain, uint256(position.amountStaked) + amount);
    }

    /// forge-config: default.symbolic.max_depth = 100000
    function prove_decreaseLiquidity_OnTheRootChain_PassesAndPaysWhatRewardOfReturns(
        Position memory position,
        ChainState memory chain,
        uint128 amount
    ) public {
        // Given: Any position and chain with the invariants, and emissions that mint.
        chain.isRoot = true;
        chain.takesShares = false;
        vm.assume(mints(chain));

        // When: The owner decreases the liquidity.
        // Then: It passes, and pays the amount and what rewardOf returned.
        assertDecreaseLiquidity(position, chain, amount);
    }

    /// forge-config: default.symbolic.max_depth = 100000
    function prove_decreaseLiquidity_OnTheRootChainWithAPenalty_PassesAndPaysWhatRewardOfReturns(
        Position memory position,
        ChainState memory chain,
        uint128 amount
    ) public {
        // Given: Any position and chain with the invariants, and a gauge with a penalty.
        chain.isRoot = true;
        chain.takesShares = true;
        vm.assume(mints(chain));

        // When: The owner decreases the liquidity.
        // Then: It passes in a penalty window too, and pays what rewardOf returned.
        assertDecreaseLiquidity(position, chain, amount);
    }

    /// forge-config: default.symbolic.max_depth = 100000
    function prove_decreaseLiquidity_OnTheRootChainWithAMintThatReverts_PassesAndPaysTheStoredRewards(
        Position memory position,
        ChainState memory chain,
        uint128 amount
    ) public {
        // Given: Any position and chain with the invariants, and a mint that reverts.
        chain.isRoot = true;
        chain.takesShares = false;
        chain.mintReverts = true;

        // When: The owner decreases the liquidity.
        // Then: It passes, and pays the amount and the stored rewards.
        assertDecreaseLiquidity(position, chain, amount);
    }

    /// forge-config: default.symbolic.max_depth = 100000
    function prove_decreaseLiquidity_OnTheRootChainThatIsNotActiveOrSunset_PassesAndPaysTheStoredRewards(
        Position memory position,
        ChainState memory chain,
        uint128 amount
    ) public {
        // Given: Any position and chain with the invariants, and a status without mints.
        chain.isRoot = true;
        chain.takesShares = false;
        chain.mintReverts = false;
        vm.assume(!mints(chain));

        // When: The owner decreases the liquidity.
        // Then: It passes, and pays the amount and the stored rewards.
        assertDecreaseLiquidity(position, chain, amount);
    }

    /// forge-config: default.symbolic.max_depth = 100000
    function prove_decreaseLiquidity_OnALeafChain_PassesAndPaysWhatRewardOfReturns(
        Position memory position,
        ChainState memory chain,
        uint128 amount
    ) public {
        // Given: Any position and chain with the invariants, and emissions that mint.
        chain.isRoot = false;
        vm.assume(mints(chain));

        // When: The owner decreases the liquidity.
        // Then: It passes in a penalty window too, and pays what rewardOf returned.
        assertDecreaseLiquidity(position, chain, amount);
    }

    /// forge-config: default.symbolic.max_depth = 100000
    function prove_decreaseLiquidity_OnALeafChainThatDoesNotMint_PassesAndPaysTheStoredRewards(
        Position memory position,
        ChainState memory chain,
        uint128 amount
    ) public {
        // Given: Any position and chain with the invariants, and emissions that do not mint.
        chain.isRoot = false;
        vm.assume(!mints(chain));

        // When: The owner decreases the liquidity.
        // Then: It passes in a penalty window too, and pays the stored rewards.
        assertDecreaseLiquidity(position, chain, amount);
    }

    /// forge-config: default.symbolic.max_depth = 100000
    function prove_emergencyBurn_PassesForTheOwnerWhenEveryCallToTheVoterReverts(
        Position memory position,
        ChainState memory chain
    ) public {
        // Given: Any position of the caller, and a voter that only reverts.
        position.owner = CALLER;
        setState(position, chain);
        vm.etch(leafVoter, hex"5f5ffd");

        // When: The caller burns the position without a claim.
        vm.prank(CALLER);
        (bool success, bytes memory result) =
            address(stakedAM).call(abi.encodeCall(StakedMetadex03AM.emergencyBurn, (position.id)));

        // Then: It passes, and pays the amount staked and the stored rewards.
        assertTrue(success);
        assertEq(abi.decode(result, (uint256)), position.lastRewardPosition);
        assertRewards(position, chain, 0, position.lastRewardPosition);
        assertStake(position, chain, 0);
        assertEq(ERC20Mock(asset).balanceOf(CALLER), position.amountStaked);
    }
}
