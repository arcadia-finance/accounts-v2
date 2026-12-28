/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { ERC20 } from "../../../../lib/solmate/src/tokens/ERC20.sol";
import { ERC721 } from "../../../../lib/solmate/src/tokens/ERC721.sol";
import { IEmissionsHandler } from "../../../../src/asset-modules/Metadex03/interfaces/IEmissionsHandler.sol";
import { IGaugeFactory } from "../../../../src/asset-modules/Metadex03/interfaces/IGaugeFactory.sol";
import {
    ILeafMessageOrchestrator
} from "../../../../src/asset-modules/Metadex03/interfaces/ILeafMessageOrchestrator.sol";
import { ILeafVoter } from "../../../../src/asset-modules/Metadex03/interfaces/ILeafVoter.sol";
import { IMetadex03Gauge } from "../../../../src/asset-modules/Metadex03/interfaces/IMetadex03Gauge.sol";
import { IMinter } from "../../../../src/asset-modules/Metadex03/interfaces/IMinter.sol";
import { IRootLocalAdapter } from "../../../../src/asset-modules/Metadex03/interfaces/IRootLocalAdapter.sol";
import {
    IRootMessageOrchestrator
} from "../../../../src/asset-modules/Metadex03/interfaces/IRootMessageOrchestrator.sol";
import { IVoter } from "../../../../src/asset-modules/Metadex03/interfaces/IVoter.sol";
import { StakedMetadex03AM } from "../../../../src/asset-modules/Metadex03/StakedMetadex03AM.sol";
import { StakingAM } from "../../../../src/asset-modules/abstracts/AbstractStakingAM.sol";
import { StepCalleeMock } from "../Metadex03Staker/StepCalleeMock.sol";
import { TokenCalls_Symbolic_Test } from "../Metadex03Staker/TokenCalls.symbolic.t.sol";
import { Vm } from "../../../../lib/forge-std/src/Vm.sol";

/**
 * @notice Common logic of the symbolic tests of the contract "StakedMetadex03AM".
 */
abstract contract StakedPosition_Symbolic_Test is TokenCalls_Symbolic_Test {
    /* //////////////////////////////////////////////////////////////
                                CONSTANTS
    ////////////////////////////////////////////////////////////// */

    uint256 internal constant IS_APPROVED_FOR_ALL_SLOT = 10;

    /* //////////////////////////////////////////////////////////////
                                 STRUCTS
    ////////////////////////////////////////////////////////////// */

    struct Position {
        uint256 id;
        address owner;
        uint256 balance;
        address approved;
        uint128 amountStaked;
        uint128 lastRewardPerTokenPosition;
        uint128 lastRewardPosition;
        uint128 lastRewardPerTokenGlobal;
        uint128 totalStaked;
        uint256 bookedSurplus;
        uint256 lastRewardBalance;
        uint256 locked;
    }

    struct Claim {
        bool isRoot;
        uint256 rewardBalance;
        uint256 newRewardBalance;
        uint256 deferredEmissions;
        uint256 newDeferredEmissions;
        uint256 pendingRedeems;
        uint256 newPendingRedeems;
        uint256 depositBlock;
        bool isPenaltyActive;
    }

    /* //////////////////////////////////////////////////////////////
                             TEST CONTRACTS
    ////////////////////////////////////////////////////////////// */

    address internal asset;
    address internal factoryRegistry;
    address internal gauge;
    address internal handler;
    address internal leafVoter;
    address internal registry;
    address internal rewardToken;
    address internal stableGaugeFactory;
    StakedMetadex03AM internal stakedAM;
    StakedMetadex03AM internal stakedAMOnLeaf;
    StakedMetadex03AM internal stakedAMOnRoot;
    address internal volatileGaugeFactory;

    /* //////////////////////////////////////////////////////////////
                                VARIABLES
    ////////////////////////////////////////////////////////////// */

    uint256 internal assetStateSlot = 17;
    uint256 internal assetToGaugeSlot = 19;
    uint256 internal balanceOfSlot = 8;
    bytes32 internal bookedSurplusSlot = bytes32(uint256(14));
    bytes4 internal gaugeNotValidSelector = StakedMetadex03AM.GaugeNotValid.selector;
    uint256 internal getApprovedSlot = 9;
    bytes32 internal lastPositionIdSlot = bytes32(uint256(12));
    bytes32 internal lastRewardBalanceSlot = bytes32(uint256(13));
    bytes32 internal lockedSlot = bytes32(uint256(11));
    uint256 internal ownerOfSlot = 7;
    bytes32 internal ownerSlot = 0;
    uint256 internal positionStateSlot = 18;
    bytes32 internal surplusRecipientSlot = bytes32(uint256(15));

    /* //////////////////////////////////////////////////////////////
                                  SETUP
    ////////////////////////////////////////////////////////////// */

    function setUp() public virtual override {
        super.setUp();
        asset = address(new StepCalleeMock(address(steps)));
        factoryRegistry = address(new StepCalleeMock(address(steps)));
        gauge = address(new StepCalleeMock(address(steps)));
        handler = address(new StepCalleeMock(address(steps)));
        leafVoter = address(new StepCalleeMock(address(steps)));
        registry = address(new StepCalleeMock(address(steps)));
        rewardToken = address(new StepCalleeMock(address(steps)));
        stableGaugeFactory = address(new StepCalleeMock(address(steps)));
        volatileGaugeFactory = address(new StepCalleeMock(address(steps)));
        stakedAMOnLeaf = deployStakedAM(false, 0);
        stakedAMOnRoot = deployStakedAM(true, 1e18);
    }

    /* //////////////////////////////////////////////////////////////
                              HELPER FUNCTIONS
    ////////////////////////////////////////////////////////////// */

    function deployStakedAM(bool isRoot, uint256 minRedeemAmount)
        internal
        virtual
        returns (StakedMetadex03AM stakedAM_)
    {
        vm.mockCall(stableGaugeFactory, abi.encodeCall(IGaugeFactory.IS_STABLE, ()), abi.encode(true));
        vm.mockCall(stableGaugeFactory, abi.encodeCall(IGaugeFactory.LEAF_VOTER, ()), abi.encode(leafVoter));
        vm.mockCall(volatileGaugeFactory, abi.encodeCall(IGaugeFactory.IS_STABLE, ()), abi.encode(false));
        vm.mockCall(volatileGaugeFactory, abi.encodeCall(IGaugeFactory.LEAF_VOTER, ()), abi.encode(leafVoter));
        vm.mockCall(leafVoter, abi.encodeCall(ILeafVoter.FACTORY_REGISTRY, ()), abi.encode(factoryRegistry));
        vm.mockCall(leafVoter, abi.encodeCall(ILeafVoter.EMISSIONS_HANDLER, ()), abi.encode(handler));
        if (isRoot) {
            setRootRewardToken(rewardToken);
            vm.mockCall(leafVoter, abi.encodeCall(ILeafVoter.MIN_REDEEM_AMOUNT, ()), abi.encode(minRedeemAmount));
        } else {
            vm.mockCall(handler, abi.encodeCall(IEmissionsHandler.RECEIPT_TOKEN, ()), abi.encode(rewardToken));
        }
        try new StakedMetadex03AM(
            address(this), registry, stableGaugeFactory, volatileGaugeFactory, address(this)
        ) returns (
            StakedMetadex03AM deployed
        ) {
            stakedAM_ = deployed;
        } catch { }
        vm.clearMockedCalls();
    }

    function setRootRewardToken(address token) internal {
        // Stages the calls that give the reward token on the root chain.
        vm.mockCallRevert(handler, abi.encodeCall(IEmissionsHandler.RECEIPT_TOKEN, ()), "");
        vm.mockCall(leafVoter, abi.encodeCall(ILeafVoter.ORCHESTRATOR, ()), abi.encode(leafVoter));
        vm.mockCall(leafVoter, abi.encodeCall(ILeafMessageOrchestrator.adapter, ()), abi.encode(leafVoter));
        vm.mockCall(leafVoter, abi.encodeCall(IRootLocalAdapter.ROOT_MESSAGE_ORCHESTRATOR, ()), abi.encode(leafVoter));
        vm.mockCall(leafVoter, abi.encodeCall(IRootMessageOrchestrator.VOTER, ()), abi.encode(leafVoter));
        vm.mockCall(leafVoter, abi.encodeCall(IVoter.MINTER, ()), abi.encode(leafVoter));
        vm.mockCall(leafVoter, abi.encodeCall(IMinter.TOKEN, ()), abi.encode(token));
    }

    function mappingSlot(uint256 key, uint256 slot_, uint256 field) internal pure returns (bytes32 slot) {
        slot = addToSlot(keccak256(abi.encode(key, slot_)), field);
    }

    function mappingSlot(address key, uint256 slot_, uint256 field) internal pure returns (bytes32 slot) {
        slot = addToSlot(keccak256(abi.encode(key, slot_)), field);
    }

    function getStaker(uint256 id) internal view returns (address staker) {
        bytes32 initCodeHash = keccak256(
            abi.encodePacked(
                hex"602c3d8160093d39f33d3d3d3d363d3d37363d73", stakedAM.STAKER(), hex"5af43d3d93803e602a57fd5bf3"
            )
        );
        staker =
            address(uint160(uint256(keccak256(abi.encodePacked(bytes1(0xff), address(stakedAM), id, initCodeHash)))));
    }

    function setPosition(Position memory position, bool isRoot) internal {
        // Stages any position in the module of a root or a leaf chain, and the number of positions of the caller.
        stakedAM = isRoot ? stakedAMOnRoot : stakedAMOnLeaf;
        address target = address(stakedAM);
        vm.store(target, mappingSlot(asset, assetToGaugeSlot, 0), toWord(gauge));
        vm.store(
            target,
            mappingSlot(asset, assetStateSlot, 0),
            bytes32(uint256(position.totalStaked) << 128 | position.lastRewardPerTokenGlobal)
        );
        vm.store(target, mappingSlot(asset, assetStateSlot, 1), bytes32(uint256(1)));
        vm.store(target, mappingSlot(position.id, positionStateSlot, 0), toWord(asset));
        vm.store(
            target,
            mappingSlot(position.id, positionStateSlot, 1),
            bytes32(uint256(position.lastRewardPerTokenPosition) << 128 | position.amountStaked)
        );
        vm.store(target, mappingSlot(position.id, positionStateSlot, 2), bytes32(uint256(position.lastRewardPosition)));
        vm.store(target, mappingSlot(position.id, ownerOfSlot, 0), toWord(position.owner));
        vm.store(target, mappingSlot(position.id, getApprovedSlot, 0), toWord(position.approved));
        vm.store(target, mappingSlot(CALLER, balanceOfSlot, 0), bytes32(position.balance));
        vm.store(target, bookedSurplusSlot, bytes32(position.bookedSurplus));
        vm.store(target, lastRewardBalanceSlot, bytes32(position.lastRewardBalance));
        vm.store(target, lockedSlot, bytes32(position.locked));
    }

    function setStaker(uint256 id) internal returns (address staker) {
        // Stages the staker of a position, the minimal proxy a mint creates.
        staker = getStaker(id);
        vm.etch(staker, getStakerCode());
    }

    function getStakerCode() internal view returns (bytes memory code) {
        code = abi.encodePacked(hex"3d3d3d3d363d3d37363d73", stakedAM.STAKER(), hex"5af43d3d93803e602a57fd5bf3");
    }

    function expectRewardBalance(Expected memory expected, uint256 rewardBalance) internal {
        // Stages the next read of the reward balance of the module.
        expectView(
            expected,
            rewardToken,
            abi.encodeCall(ERC20(rewardToken).balanceOf, (address(stakedAM))),
            bytes32(rewardBalance)
        );
    }

    function expectSurplus(
        Expected memory expected,
        uint256 bookedSurplus,
        uint256 lastRewardBalance,
        uint256 rewardBalance
    ) internal returns (uint256 surplus) {
        // Stages the reward balance, and what of it is not owed to a position.
        expectRewardBalance(expected, rewardBalance);
        surplus = expectAdd(expected, bookedSurplus, rewardBalance);
        surplus = expectSub(expected, surplus, lastRewardBalance);
    }

    function expectPenaltyWindow(Expected memory expected, Claim memory claim, address staker) internal {
        // Stages the penalty of the gauge, which a claim must not have.
        expectView(expected, gauge, abi.encodeCall(IMetadex03Gauge.depositBlock, (staker)), bytes32(claim.depositBlock));
        if (expected.reverts || claim.depositBlock == 0) return;
        expectView(
            expected, gauge, abi.encodeCall(IMetadex03Gauge.isPenaltyActive, (staker)), toWord(claim.isPenaltyActive)
        );
        expectError(expected, claim.isPenaltyActive, StakedMetadex03AM.PenaltyWindowOpen.selector);
    }

    function expectHeldEmissions(Expected memory expected, Claim memory claim, address staker) internal {
        // Stages the emissions the gauge and the emissions handler hold before the claim.
        expectView(
            expected,
            gauge,
            abi.encodeCall(IMetadex03Gauge.deferredEmissions, (staker)),
            bytes32(claim.deferredEmissions)
        );
        if (!claim.isRoot) return;
        expectView(
            expected,
            handler,
            abi.encodeCall(IEmissionsHandler.pendingRedeems, (address(stakedAM))),
            bytes32(claim.pendingRedeems)
        );
    }

    function expectClaim(Expected memory expected, Position memory position, Claim memory claim, bytes memory call_)
        internal
        returns (uint256 newBookedSurplus, uint256 newLastRewardPosition)
    {
        // Stages a claim, and splits the claimed amount over the surplus and the position.
        expectRewardBalance(expected, claim.rewardBalance);
        uint256 surplus = expectReleasedEmissions(expected, position, claim, call_);
        (newBookedSurplus, newLastRewardPosition) = expectClaimed(expected, position, claim, surplus);
    }

    function expectClaimed(Expected memory expected, Position memory position, Claim memory claim, uint256 surplus)
        internal
        returns (uint256 newBookedSurplus, uint256 newLastRewardPosition)
    {
        newBookedSurplus = expectSub(expected, claim.rewardBalance, position.lastRewardBalance);
        newBookedSurplus = expectAdd(expected, newBookedSurplus, surplus);
        newBookedSurplus = expectAdd(expected, position.bookedSurplus, newBookedSurplus);

        expectRewardBalance(expected, claim.newRewardBalance);
        uint256 reward = expectSub(expected, claim.newRewardBalance, claim.rewardBalance);
        reward = expectSub(expected, reward, surplus);
        newLastRewardPosition = expectAdd(expected, position.lastRewardPosition, reward);
        if (expected.reverts) return (0, 0);
        if (newLastRewardPosition > type(uint128).max) expectRevert(expected, "");
    }

    function expectRewards(Expected memory expected, uint256 rewards, uint256 rewardBalance, TokenAnswer memory answer)
        internal
        returns (uint256 newLastRewardBalance)
    {
        // Stages the payment of the rewards to the caller.
        if (expected.reverts) return 0;
        if (rewards > 0) {
            expectTransfer(
                expected, rewardToken, abi.encodeCall(ERC20.transfer, (CALLER, rewards)), answer, "TRANSFER_FAILED"
            );
        }
        newLastRewardBalance = expectSub(expected, rewardBalance, rewards);
    }

    function expectReleasedEmissions(
        Expected memory expected,
        Position memory position,
        Claim memory claim,
        bytes memory call_
    ) internal returns (uint256 surplus) {
        // Stages a claim, and what the gauge and the emissions handler release of the emissions they held.
        address staker = getStaker(position.id);
        if (bytes4(call_) == IMetadex03Gauge.claimEmissions.selector) expectPenaltyWindow(expected, claim, staker);
        expectHeldEmissions(expected, claim, staker);
        expectCall(expected, gauge, call_);
        if (claim.isRoot) {
            expectView(
                expected,
                handler,
                abi.encodeCall(IEmissionsHandler.pendingRedeems, (address(stakedAM))),
                bytes32(claim.newPendingRedeems)
            );
            if (expected.reverts || claim.newPendingRedeems > 0) return 0;
        }
        expectView(
            expected,
            gauge,
            abi.encodeCall(IMetadex03Gauge.deferredEmissions, (staker)),
            bytes32(claim.newDeferredEmissions)
        );
        if (expected.reverts) return 0;
        if (claim.newDeferredEmissions == 0) surplus = claim.deferredEmissions;
        if (claim.isRoot) surplus = expectAdd(expected, surplus, claim.pendingRedeems);
    }

    function assertLog(Vm.Log memory log, bytes32 selector, bytes32 topic1, bytes memory data) internal view {
        assertEq(log.emitter, address(stakedAM));
        assertEq(log.topics.length, 2);
        assertEq(log.topics[0], selector);
        assertEq(log.topics[1], topic1);
        assertEq(keccak256(log.data), keccak256(data));
    }

    function assertLog(Vm.Log memory log, bytes32 selector, bytes32 topic1, bytes32 topic2, bytes memory data)
        internal
        view
    {
        assertEq(log.emitter, address(stakedAM));
        assertEq(log.topics.length, 3);
        assertEq(log.topics[0], selector);
        assertEq(log.topics[1], topic1);
        assertEq(log.topics[2], topic2);
        assertEq(keccak256(log.data), keccak256(data));
    }

    function assertLog(Vm.Log memory log, bytes32 selector, bytes32 topic1, bytes32 topic2, bytes32 topic3)
        internal
        view
    {
        assertEq(log.emitter, address(stakedAM));
        assertEq(log.topics.length, 4);
        assertEq(log.topics[0], selector);
        assertEq(log.topics[1], topic1);
        assertEq(log.topics[2], topic2);
        assertEq(log.topics[3], topic3);
        assertEq(log.data.length, 0);
    }

    function assertWritesOnly(bytes32 slot) internal view {
        bytes32[] memory slots = new bytes32[](1);
        slots[0] = slot;
        assertWritesOnly(address(stakedAM), slots);
    }

    function assertPosition(Position memory position) internal view {
        address target = address(stakedAM);
        assertEq(
            vm.load(target, mappingSlot(asset, assetStateSlot, 0)),
            bytes32(uint256(position.totalStaked) << 128 | position.lastRewardPerTokenGlobal)
        );
        assertEq(vm.load(target, mappingSlot(asset, assetStateSlot, 1)), bytes32(uint256(1)));
        assertEq(
            vm.load(target, mappingSlot(position.id, positionStateSlot, 0)),
            position.owner == address(0) ? bytes32(0) : toWord(asset)
        );
        assertEq(
            vm.load(target, mappingSlot(position.id, positionStateSlot, 1)),
            bytes32(uint256(position.lastRewardPerTokenPosition) << 128 | position.amountStaked)
        );
        assertEq(
            vm.load(target, mappingSlot(position.id, positionStateSlot, 2)),
            bytes32(uint256(position.lastRewardPosition))
        );
        assertEq(vm.load(target, mappingSlot(position.id, ownerOfSlot, 0)), toWord(position.owner));
        assertEq(vm.load(target, mappingSlot(position.id, getApprovedSlot, 0)), toWord(position.approved));
        assertEq(vm.load(target, mappingSlot(CALLER, balanceOfSlot, 0)), bytes32(position.balance));
        assertEq(vm.load(target, bookedSurplusSlot), bytes32(position.bookedSurplus));
        assertEq(vm.load(target, lastRewardBalanceSlot), bytes32(position.lastRewardBalance));
        assertEq(vm.load(target, lockedSlot), bytes32(uint256(1)));
        assertWritesOnlyPosition(position.id);
    }

    function assertWritesOnlyPosition(uint256 id) internal view virtual {
        bytes32[] memory slots = new bytes32[](12);
        slots[0] = lockedSlot;
        slots[1] = bookedSurplusSlot;
        slots[2] = lastRewardBalanceSlot;
        slots[3] = mappingSlot(asset, assetStateSlot, 0);
        slots[4] = mappingSlot(asset, assetStateSlot, 1);
        slots[5] = mappingSlot(id, positionStateSlot, 0);
        slots[6] = mappingSlot(id, positionStateSlot, 1);
        slots[7] = mappingSlot(id, positionStateSlot, 2);
        slots[8] = mappingSlot(id, ownerOfSlot, 0);
        slots[9] = mappingSlot(id, getApprovedSlot, 0);
        slots[10] = mappingSlot(CALLER, balanceOfSlot, 0);
        slots[11] = lastPositionIdSlot;
        assertWritesOnly(address(stakedAM), slots);
    }

    function burnPosition(Position memory position) internal pure {
        position.owner = address(0);
        position.approved = address(0);
        position.amountStaked = 0;
        position.lastRewardPerTokenPosition = 0;
        position.lastRewardPosition = 0;
        unchecked {
            --position.balance;
        }
    }

    function assertPaymentLogs(uint256 id, uint256 amount, uint256 rewards, bool isBurned) internal view {
        Vm.Log[] memory logs = vm.getRecordedLogs();
        uint256 index;
        if (isBurned) assertLog(logs[index++], ERC721.Transfer.selector, toWord(CALLER), 0, bytes32(id));
        if (rewards > 0) {
            assertLog(
                logs[index++], StakingAM.RewardPaid.selector, bytes32(id), toWord(rewardToken), abi.encode(rewards)
            );
        }
        if (amount > 0) {
            assertLog(
                logs[index++], StakingAM.LiquidityDecreased.selector, bytes32(id), toWord(asset), abi.encode(amount)
            );
        }
        assertEq(logs.length, index);
    }

    function assertMintLogs(uint256 id, uint256 amount) internal view {
        Vm.Log[] memory logs = vm.getRecordedLogs();
        assertEq(logs.length, 2);
        assertLog(logs[0], ERC721.Transfer.selector, 0, toWord(CALLER), bytes32(id));
        assertLog(logs[1], StakingAM.LiquidityIncreased.selector, bytes32(id), toWord(asset), abi.encode(amount));
    }
}
