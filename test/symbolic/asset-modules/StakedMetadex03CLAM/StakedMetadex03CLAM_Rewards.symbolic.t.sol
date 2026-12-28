/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { ERC20Mock } from "../../../utils/mocks/tokens/ERC20Mock.sol";
import { GaugeMock } from "./GaugeMock.sol";
import { ILeafVoter } from "../../../../src/asset-modules/Metadex03/interfaces/ILeafVoter.sol";
import { StakedMetadex03CLAMExtension } from "../../../utils/extensions/StakedMetadex03CLAMExtension.sol";
import { StakedSlipstreamAM } from "../../../../src/asset-modules/Slipstream/StakedSlipstreamAM.sol";
import { StakingContracts_Symbolic_Test } from "./StakingContracts.symbolic.t.sol";

/**
 * @notice Symbolic tests for the rewards of the contract "StakedMetadex03CLAM", with the emissions handler of Metadex03.
 */
contract StakedMetadex03CLAM_Rewards_Symbolic_Test is StakingContracts_Symbolic_Test {
    /* //////////////////////////////////////////////////////////////
                                CONSTANTS
    ////////////////////////////////////////////////////////////// */

    address internal constant POSITION_OWNER = address(0x8001);
    address internal constant SURPLUS_RECIPIENT = address(0x8002);
    uint256 internal constant MIN_REDEEM_AMOUNT = 1e18;

    uint256 internal constant BALANCE_OF_SLOT = 3;
    uint256 internal constant OWNER_OF_SLOT = 7;
    uint256 internal constant PENDING_REDEEMS_SLOT = 0;

    /* //////////////////////////////////////////////////////////////
                                 STRUCTS
    ////////////////////////////////////////////////////////////// */

    struct Rewards {
        bool isRoot;
        uint128 emissions;
        uint128 deferredEmissions;
        uint256 pendingRedeems;
        uint256 pendingRedeemsRecipient;
        uint128 rewardBalance;
    }

    /* //////////////////////////////////////////////////////////////
                             TEST CONTRACTS
    ////////////////////////////////////////////////////////////// */

    GaugeMock internal gauge;
    ERC20Mock internal rewardToken;
    StakedMetadex03CLAMExtension internal stakedAM;
    StakedMetadex03CLAMExtension internal stakedAMOnLeaf;
    StakedMetadex03CLAMExtension internal stakedAMOnRoot;

    /* //////////////////////////////////////////////////////////////
                                  SETUP
    ////////////////////////////////////////////////////////////// */

    function setUp() public {
        rewardToken = new ERC20Mock("Reward", "RWD", 18);
        gauge = new GaugeMock(address(rewardToken));
        stakedAMOnLeaf = deployStakedAM(false);
        stakedAMOnRoot = deployStakedAM(true);
        vm.mockCall(getStakingContracts().positionManager, bytes(""), bytes(""));
    }

    /* //////////////////////////////////////////////////////////////
                              HELPER FUNCTIONS
    ////////////////////////////////////////////////////////////// */

    function deployStakedAM(bool isRoot) internal returns (StakedMetadex03CLAMExtension stakedAM_) {
        StakingContracts memory contracts = getStakingContracts();
        contracts.handler = address(gauge.HANDLER());
        contracts.leafVoter = address(gauge);
        contracts.rewardToken = address(rewardToken);
        setStakingContracts(contracts, isRoot, MIN_REDEEM_AMOUNT);
        stakedAM_ = new StakedMetadex03CLAMExtension(
            address(this), address(0), contracts.gaugeFactory, address(rewardToken), SURPLUS_RECIPIENT
        );
        vm.clearMockedCalls();
    }

    function setRewards(uint256 id, Rewards memory rewards, ILeafVoter.ChainStatus chainStatus) internal {
        // Stages a position with any emissions, held amounts below the minimum and any reward balance.
        stakedAM = rewards.isRoot ? stakedAMOnRoot : stakedAMOnLeaf;
        gauge.setChain(rewards.isRoot, MIN_REDEEM_AMOUNT, chainStatus);
        gauge.setEmissions(address(stakedAM), rewards.deferredEmissions, id, rewards.emissions);
        if (rewards.isRoot) {
            vm.assume(rewards.pendingRedeems < MIN_REDEEM_AMOUNT);
            vm.assume(rewards.pendingRedeemsRecipient < MIN_REDEEM_AMOUNT);
        } else {
            (rewards.pendingRedeems, rewards.pendingRedeemsRecipient) = (0, 0);
        }
        address handler = address(gauge.HANDLER());
        setMappingWord(handler, uint160(address(stakedAM)), PENDING_REDEEMS_SLOT, rewards.pendingRedeems);
        setMappingWord(handler, uint160(SURPLUS_RECIPIENT), PENDING_REDEEMS_SLOT, rewards.pendingRedeemsRecipient);
        setMappingWord(address(rewardToken), uint160(address(stakedAM)), BALANCE_OF_SLOT, rewards.rewardBalance);
        setMappingWord(address(stakedAM), id, OWNER_OF_SLOT, uint160(POSITION_OWNER));
        vm.store(address(stakedAM), addToSlot(toSlot(id, 16), 1), toWord(address(gauge)));
    }

    function setMappingWord(address target, uint256 key, uint256 slot, uint256 word) internal {
        // Stages the word of a key in a mapping.
        vm.store(target, toSlot(key, slot), bytes32(word));
    }

    function getPayment(uint256 pendingRedeems, uint256 amount) internal pure returns (uint256 paid, uint256 held) {
        if (amount == 0) return (0, pendingRedeems);
        unchecked {
            held = pendingRedeems + amount;
        }
        if (held >= MIN_REDEEM_AMOUNT) return (held, 0);
    }

    /* //////////////////////////////////////////////////////////////
                                  TESTS
    ////////////////////////////////////////////////////////////// */

    function prove_claimReward_PaysWhatRewardOfReturnsBeforeIt(uint96 id, Rewards memory rewards, bool isSunset)
        public
    {
        // Given: Any emissions, deferred emissions and held amount, on a chain that mints.
        setRewards(id, rewards, isSunset ? ILeafVoter.ChainStatus.Sunset : ILeafVoter.ChainStatus.Active);
        uint256 view_ = stakedAM.rewardOf(id);

        // When: The owner claims the rewards of the position.
        vm.prank(POSITION_OWNER);
        uint256 paid = stakedAM.claimReward(id);

        // Then: It is paid what the view returned: its emissions, or nothing below the minimum.
        (uint256 received, uint256 held) =
            rewards.isRoot ? getPayment(rewards.pendingRedeems, rewards.emissions) : (uint256(rewards.emissions), 0);
        assertEq(paid, view_);
        assertEq(paid, received > 0 ? rewards.emissions : 0);
        assertEq(rewardToken.balanceOf(POSITION_OWNER), paid);

        // And: The deferred go to the surplus recipient, and a released amount stays as surplus.
        (uint256 surplus, uint256 heldRecipient) = rewards.isRoot
            ? getPayment(rewards.pendingRedeemsRecipient, rewards.deferredEmissions)
            : (uint256(rewards.deferredEmissions), 0);
        assertEq(rewardToken.balanceOf(SURPLUS_RECIPIENT), surplus);
        assertEq(rewardToken.balanceOf(address(stakedAM)), rewards.rewardBalance + (received - paid));
        assertEq(gauge.HANDLER().pendingRedeems(address(stakedAM)), held);
        assertEq(gauge.HANDLER().pendingRedeems(SURPLUS_RECIPIENT), heldRecipient);
        assertEq(gauge.deferredEmissions(address(stakedAM)), 0);
    }

    function prove_burn_SucceedsInEveryStatusOfTheChainAndPaysOnlyTheEmissionsOfThePosition(
        uint96 id,
        Rewards memory rewards,
        uint8 status
    ) public {
        // Given: Any emissions, deferred emissions and held amount, on a chain of any status.
        vm.assume(status <= uint8(type(ILeafVoter.ChainStatus).max));
        ILeafVoter.ChainStatus chainStatus = ILeafVoter.ChainStatus(status);
        bool isMintable = chainStatus == ILeafVoter.ChainStatus.Active || chainStatus == ILeafVoter.ChainStatus.Sunset;
        setRewards(id, rewards, chainStatus);

        // When: The owner burns the position.
        vm.prank(POSITION_OWNER);
        (bool success, bytes memory result) = address(stakedAM).call(abi.encodeCall(StakedSlipstreamAM.burn, (id)));

        // Then: It succeeds, and pays the emissions, or nothing below the minimum.
        assertTrue(success);
        uint256 received;
        uint256 held = rewards.pendingRedeems;
        if (isMintable) {
            (received, held) = rewards.isRoot
                ? getPayment(rewards.pendingRedeems, rewards.emissions)
                : (uint256(rewards.emissions), 0);
        }
        uint256 paid = received > 0 ? rewards.emissions : 0;
        assertEq(abi.decode(result, (uint256)), paid);
        assertEq(rewardToken.balanceOf(POSITION_OWNER), paid);

        // And: A released amount stays as surplus, and a chain that does not mint defers.
        assertEq(rewardToken.balanceOf(address(stakedAM)), rewards.rewardBalance + (received - paid));
        assertEq(gauge.HANDLER().pendingRedeems(address(stakedAM)), held);
        uint256 deferred = uint256(rewards.deferredEmissions) + (isMintable ? 0 : rewards.emissions);
        assertEq(gauge.deferredEmissions(address(stakedAM)), deferred);
    }
}
