/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { IEmissionsHandler } from "../../../../src/asset-modules/Metadex03/interfaces/IEmissionsHandler.sol";
import { IFactoryRegistry } from "../../../../src/asset-modules/Metadex03/interfaces/IFactoryRegistry.sol";
import { ILeafVoter } from "../../../../src/asset-modules/Metadex03/interfaces/ILeafVoter.sol";
import { IMetadex03CLGauge } from "../../../../src/asset-modules/Metadex03/interfaces/IMetadex03CLGauge.sol";
import { StakedMetadex03CLAM } from "../../../../src/asset-modules/Metadex03/StakedMetadex03CLAM.sol";
import { StakedSlipstreamAM } from "../../../../src/asset-modules/Slipstream/StakedSlipstreamAM.sol";
import { StakedSlipstreamAM_Symbolic_Test } from "./StakedSlipstreamAM.symbolic.t.sol";
import { stdError } from "../../../../lib/forge-std/src/StdError.sol";
import { Vm } from "../../../../lib/forge-std/src/Vm.sol";

/**
 * @notice Symbolic tests for the positions and the rewards of the contract "StakedMetadex03CLAM".
 */
// forge-lint: disable-next-item(unsafe-typecast)
contract StakedMetadex03CLAM_Positions_Symbolic_Test is StakedSlipstreamAM_Symbolic_Test {
    /* //////////////////////////////////////////////////////////////
                                 STRUCTS
    ////////////////////////////////////////////////////////////// */

    struct Claim {
        uint256 rewardBalance;
        uint256 newRewardBalance;
        uint256 pendingRedeems;
        uint256 newPendingRedeems;
        uint256 deferredEmissions;
        Revert[7] answers;
        TransferAnswer transfer;
    }

    /* //////////////////////////////////////////////////////////////
                              HELPER FUNCTIONS
    ////////////////////////////////////////////////////////////// */

    function toArray(uint256 value) internal pure returns (uint256[] memory values) {
        values = new uint256[](1);
        values[0] = value;
    }

    function expectPendingRedeems(Expected memory expected, Revert memory answer, uint256 pendingRedeems) internal {
        // Stages the next read of the amount the emissions handler holds for the asset module.
        expectView(
            expected,
            contracts.handler,
            abi.encodeCall(IEmissionsHandler.pendingRedeems, (address(stakedAM))),
            answer,
            abi.encode(pendingRedeems)
        );
    }

    function expectEmissionsClaim(
        Expected memory expected,
        address recipient,
        uint256[] memory ids,
        Revert memory answer
    ) internal {
        // Stages a claim at the gauge for the asset module.
        expectCall(
            expected,
            gauge,
            abi.encodeCall(IMetadex03CLGauge.claimEmissions, (address(stakedAM), recipient, ids)),
            answer,
            ""
        );
    }

    function expectRewards(Expected memory expected, Position memory position, Claim memory claim)
        internal
        returns (uint256 rewards)
    {
        // Stages the reads after a claim, and returns the received amount without the released hold.
        if (expected.reverts) return 0;
        uint256 surplus;
        if (position.isRoot && claim.pendingRedeems > 0) {
            expectPendingRedeems(expected, claim.answers[2], claim.newPendingRedeems);
            if (claim.newPendingRedeems == 0) surplus = claim.pendingRedeems;
        }
        expectBalance(expected, contracts.rewardToken, claim.answers[3], claim.newRewardBalance);
        if (expected.reverts) return 0;
        if (claim.newRewardBalance < claim.rewardBalance) {
            expectRevert(expected, stdError.arithmeticError);
            return 0;
        }
        unchecked {
            rewards = claim.newRewardBalance - claim.rewardBalance;
            if (rewards < surplus) {
                expectRevert(expected, stdError.arithmeticError);
                return 0;
            }
            rewards -= surplus;
        }
    }

    function assertWritesOnlyPosition(Position memory position) internal view {
        bytes32[] memory slots = new bytes32[](6);
        slots[0] = lockedSlot;
        slots[1] = toSlot(position.id, positionStateSlot);
        slots[2] = addToSlot(slots[1], 1);
        slots[3] = toSlot(position.id, ownerOfSlot);
        slots[4] = toSlot(position.id, getApprovedSlot);
        slots[5] = toSlot(uint160(position.caller), balanceOfSlot);
        assertWritesOnly(address(stakedAM), slots);
        assertEq(uint256(vm.load(address(stakedAM), lockedSlot)), 1);
    }

    function assertBurned(Position memory position) internal view {
        address target = address(stakedAM);
        assertWritesOnlyPosition(position);
        {
            (int24 tickLower, int24 tickUpper, uint128 liquidity, address gauge_) = stakedAM.positionState(position.id);
            assertEq(tickLower, 0);
            assertEq(tickUpper, 0);
            assertEq(liquidity, 0);
            assertEq(gauge_, address(0));
        }
        assertEq(vm.load(target, toSlot(position.id, ownerOfSlot)), 0);
        assertEq(vm.load(target, toSlot(position.id, getApprovedSlot)), 0);
        unchecked {
            assertEq(uint256(vm.load(target, toSlot(uint160(position.caller), balanceOfSlot))), position.balance - 1);
        }
    }

    function assertClaimReward(Position memory position, Claim memory claim) internal {
        vm.assume(position.caller.code.length == 0);
        setPosition(position);
        Expected memory expected = newExpected();
        expectRevertWhen(
            expected, position.owner != position.caller, abi.encodeWithSelector(StakedSlipstreamAM.NotOwner.selector)
        );
        expectBalance(expected, contracts.rewardToken, claim.answers[0], claim.rewardBalance);
        if (position.isRoot) expectPendingRedeems(expected, claim.answers[1], claim.pendingRedeems);
        bytes memory call_ = abi.encodeCall(IMetadex03CLGauge.deferredEmissions, (address(stakedAM)));
        expectView(expected, gauge, call_, claim.answers[4], abi.encode(claim.deferredEmissions));
        if (!expected.reverts && claim.deferredEmissions > 0) {
            expectEmissionsClaim(expected, position.surplusRecipient, new uint256[](0), claim.answers[5]);
        }
        expectEmissionsClaim(expected, address(stakedAM), toArray(position.id), claim.answers[6]);
        uint256 rewards = expectRewards(expected, position, claim);
        expectTransfer(expected, contracts.rewardToken, position.caller, rewards, claim.transfer);

        vm.record();
        vm.recordLogs();
        vm.prank(position.caller);
        (bool success, bytes memory result) =
            address(stakedAM).call(abi.encodeCall(StakedSlipstreamAM.claimReward, (position.id)));

        assertExpected(expected, success, result);
        if (!success) return;
        assertEq(abi.decode(result, (uint256)), rewards);

        assertWritesOnlyLock();
        Vm.Log[] memory logs = vm.getRecordedLogs();
        assertEq(logs.length, rewards > 0 ? 1 : 0);
        if (rewards > 0) assertRewardLog(logs[0], position.id, rewards);
    }

    function assertBurn(Position memory position, Claim memory claim) internal virtual {
        vm.assume(position.caller.code.length == 0);
        setPosition(position);
        Expected memory expected = newExpected();
        expectRevertWhen(
            expected, position.owner != position.caller, abi.encodeWithSelector(StakedSlipstreamAM.NotOwner.selector)
        );
        expectBalance(expected, contracts.rewardToken, claim.answers[0], claim.rewardBalance);
        if (position.isRoot) expectPendingRedeems(expected, claim.answers[1], claim.pendingRedeems);
        bytes memory call_ = abi.encodeCall(IMetadex03CLGauge.withdraw, (position.id));
        expectCall(expected, gauge, call_, claim.answers[4], "");
        uint256 rewards = expectRewards(expected, position, claim);
        expectRevertWhen(expected, position.owner == address(0), toError("NOT_MINTED"));
        expectTransfer(expected, contracts.rewardToken, position.caller, rewards, claim.transfer);
        call_ = abi.encodeWithSignature(
            "safeTransferFrom(address,address,uint256)", address(stakedAM), position.caller, position.id
        );
        expectCall(expected, contracts.positionManager, call_, claim.answers[5], "");

        vm.record();
        vm.recordLogs();
        vm.prank(position.caller);
        (bool success, bytes memory result) =
            address(stakedAM).call(abi.encodeCall(StakedSlipstreamAM.burn, (position.id)));

        assertExpected(expected, success, result);
        if (!success) return;
        assertEq(abi.decode(result, (uint256)), rewards);

        assertBurned(position);

        Vm.Log[] memory logs = vm.getRecordedLogs();
        assertEq(logs.length, rewards > 0 ? 2 : 1);
        assertTransferLog(logs[0], position.caller, address(0), position.id);
        if (rewards > 0) assertRewardLog(logs[1], position.id, rewards);
    }

    /* //////////////////////////////////////////////////////////////
                                  TESTS
    ////////////////////////////////////////////////////////////// */

    /// forge-config: default.symbolic.max_depth = 100000
    function prove_rewardOf_IsWhatAClaimPaysOnAChainThatMints(
        Position memory position,
        uint256 status,
        uint256[3] memory amounts,
        uint256 minRedeemAmount,
        Revert[4] memory answers
    ) public {
        // Given: Any position on a chain of any status, and any minimum amount to redeem.
        if (position.isRoot) stakedAMOnRoot = deployStakedAM(true, minRedeemAmount);
        else minRedeemAmount = 0;
        setPosition(position);
        Expected memory expected = newExpected();
        expectView(
            expected, contracts.leafVoter, abi.encodeCall(ILeafVoter.chainStatus, ()), answers[0], abi.encode(status)
        );
        expectRevertWhen(expected, status > uint256(type(ILeafVoter.ChainStatus).max), "");
        uint256 rewards;
        bool isRevertOfEither;
        if (status == uint256(ILeafVoter.ChainStatus.Active) || status == uint256(ILeafVoter.ChainStatus.Sunset)) {
            isRevertOfEither = !expected.reverts && answers[1].reverts && answers[2].reverts;
            bytes memory call_ = abi.encodeCall(IMetadex03CLGauge.deferredEmissions, (address(stakedAM)));
            addViewAnswer(gauge, call_, 0, answers[2], abi.encode(amounts[1]));
            call_ = abi.encodeCall(IMetadex03CLGauge.earned, (address(stakedAM), toArray(position.id)));
            expectView(expected, gauge, call_, answers[1], abi.encode(amounts[0]));
            expectRevertWhen(expected, answers[2].reverts, abi.encode(answers[2].reason));
            expectRevertWhen(expected, amounts[0] < amounts[1], stdError.arithmeticError);
            uint256 total;
            unchecked {
                rewards = amounts[0] - amounts[1];
                total = rewards;
            }
            if (position.isRoot) {
                expectPendingRedeems(expected, answers[3], amounts[2]);
                unchecked {
                    total += amounts[2];
                }
                expectRevertWhen(expected, total < rewards, stdError.arithmeticError);
            }
            if (total < minRedeemAmount) rewards = 0;
        }

        // When: Getting the rewards of the position.
        (bool success, bytes memory result) =
            address(stakedAM).staticcall(abi.encodeCall(StakedSlipstreamAM.rewardOf, (position.id)));

        // Then: It reverts with either answer of the gauge when both revert.
        if (isRevertOfEither) {
            assertFalse(success);
            bytes32 resultHash = keccak256(result);
            assertTrue(
                resultHash == keccak256(abi.encode(answers[1].reason))
                    || resultHash == keccak256(abi.encode(answers[2].reason))
            );
            return;
        }

        // And: Else it reverts only with the contracts it asks and for amounts that do not fit.
        assertExpected(expected, success, result);
        if (!success) return;

        // And: Else it is what the gauge owes without the deferred, or zero below the minimum.
        assertEq(abi.decode(result, (uint256)), rewards);
    }

    /// forge-config: default.symbolic.max_depth = 100000
    function prove_claimReward_OnARootChain_WithoutHeldEmissions_RevertsAtItsFirstFailingCheckAndPaysTheRewardsWithoutTheSurplus(
        Position memory position,
        Claim memory claim
    ) public {
        // Given: Any position, answers of the gauge and the handler, and a caller without code.
        position.isRoot = true;

        // And: No emissions held for the asset module before the claim.
        claim.pendingRedeems = 0;

        // When: The caller claims the rewards of the position.
        // Then: It reverts at its first failing check, and else pays without the surplus.
        assertClaimReward(position, claim);
    }

    /// forge-config: default.symbolic.max_depth = 100000
    function prove_claimReward_OnARootChain_WithHeldEmissions_RevertsAtItsFirstFailingCheckAndPaysTheRewardsWithoutTheSurplus(
        Position memory position,
        Claim memory claim
    ) public {
        // Given: Any position, answers of the gauge and the handler, and a caller without code.
        position.isRoot = true;

        // And: Held emissions, and none the gauge deferred.
        vm.assume(claim.pendingRedeems > 0);
        claim.deferredEmissions = 0;

        // When: The caller claims the rewards of the position.
        // Then: It reverts at its first failing check, and else pays without the surplus.
        assertClaimReward(position, claim);
    }

    /// forge-config: default.symbolic.max_depth = 100000
    function prove_claimReward_OnARootChain_WithHeldAndDeferredEmissions_RevertsAtItsFirstFailingCheckAndPaysTheRewardsWithoutTheSurplus(
        Position memory position,
        Claim memory claim
    ) public {
        // Given: Any position, answers of the gauge and the handler, and a caller without code.
        position.isRoot = true;

        // And: Held emissions, and emissions the gauge deferred.
        vm.assume(claim.pendingRedeems > 0 && claim.deferredEmissions > 0);

        // When: The caller claims the rewards of the position.
        // Then: It reverts at its first failing check, and else pays without the surplus.
        assertClaimReward(position, claim);
    }

    /// forge-config: default.symbolic.max_depth = 100000
    function prove_claimReward_OnALeafChain_RevertsAtItsFirstFailingCheckAndPaysTheRewardsWithoutTheSurplus(
        Position memory position,
        Claim memory claim
    ) public {
        // Given: Any position, answers of the gauge and the handler, and a caller without code.
        position.isRoot = false;

        // When: The caller claims the rewards of the position.
        // Then: It reverts at its first failing check, and else pays without the surplus.
        assertClaimReward(position, claim);
    }

    /// forge-config: default.symbolic.max_depth = 100000
    function prove_burn_OnARootChain_RevertsAtItsFirstFailingCheckAndPaysTheRewardsAndTheLiquidityPosition(
        Position memory position,
        Claim memory claim
    ) public {
        // Given: Any position, answers of the gauge and the handler, and a caller without code.
        position.isRoot = true;

        // When: The caller burns the position.
        // Then: It reverts at its first failing check, and else pays the rewards and the NFT.
        assertBurn(position, claim);
    }

    /// forge-config: default.symbolic.max_depth = 100000
    function prove_burn_OnALeafChain_RevertsAtItsFirstFailingCheckAndPaysTheRewardsAndTheLiquidityPosition(
        Position memory position,
        Claim memory claim
    ) public {
        // Given: Any position, answers of the gauge and the handler, and a caller without code.
        position.isRoot = false;

        // When: The caller burns the position.
        // Then: It reverts at its first failing check, and else pays the rewards and the NFT.
        assertBurn(position, claim);
    }

    /// forge-config: default.symbolic.max_depth = 100000
    function prove_emergencyBurn_RevertsAtItsFirstFailingCheckAndPaysOnlyTheLiquidityPosition(
        Position memory position,
        Revert[2] memory answers
    ) public virtual {
        // Given: Any position, and any caller without code.
        vm.assume(position.caller.code.length == 0);
        setPosition(position);
        Expected memory expected = newExpected();
        expectRevertWhen(
            expected, position.owner != position.caller, abi.encodeWithSelector(StakedSlipstreamAM.NotOwner.selector)
        );
        bytes memory call_ = abi.encodeCall(IMetadex03CLGauge.emergencyWithdraw, (position.id));
        expectCall(expected, gauge, call_, answers[0], "");
        expectRevertWhen(expected, position.owner == address(0), toError("NOT_MINTED"));
        call_ = abi.encodeWithSignature(
            "safeTransferFrom(address,address,uint256)", address(stakedAM), position.caller, position.id
        );
        expectCall(expected, contracts.positionManager, call_, answers[1], "");

        // When: The caller burns the position without its emissions.
        vm.record();
        vm.recordLogs();
        vm.prank(position.caller);
        (bool success, bytes memory result) =
            address(stakedAM).call(abi.encodeCall(StakedMetadex03CLAM.emergencyBurn, (position.id)));

        // Then: It calls only the gauge and the position manager, and reverts only with them.
        assertExpected(expected, success, result);
        if (!success) return;

        // And: Nothing of the position is left, and the burn is emitted.
        assertBurned(position);
        Vm.Log[] memory logs = vm.getRecordedLogs();
        assertEq(logs.length, 1);
        assertTransferLog(logs[0], position.caller, address(0), position.id);
    }

    function prove_claimDeferredRewards_ClaimsTheDeferredEmissionsToTheSurplusRecipientForAnyCaller(
        Position memory position,
        address factory,
        uint256 deferredEmissions,
        Revert[3] memory answers
    ) public virtual {
        // Given: Any factory of the gauge and deferred emissions, and a caller without code.
        vm.assume(position.caller.code.length == 0);
        setPosition(position);
        Expected memory expected = newExpected();
        bytes memory call_ = abi.encodeCall(IFactoryRegistry.gaugeToFactory, (gauge));
        expectView(expected, contracts.factoryRegistry, call_, answers[0], abi.encode(factory));
        expectRevertWhen(
            expected,
            factory != contracts.gaugeFactory,
            abi.encodeWithSelector(StakedSlipstreamAM.GaugeNotValid.selector)
        );
        call_ = abi.encodeCall(IMetadex03CLGauge.deferredEmissions, (address(stakedAM)));
        expectView(expected, gauge, call_, answers[1], abi.encode(deferredEmissions));
        if (!expected.reverts && deferredEmissions > 0) {
            expectEmissionsClaim(expected, position.surplusRecipient, new uint256[](0), answers[2]);
        }

        // When: Any caller claims the deferred emissions of the gauge.
        vm.record();
        vm.recordLogs();
        vm.prank(position.caller);
        (bool success, bytes memory result) =
            address(stakedAM).call(abi.encodeCall(StakedMetadex03CLAM.claimDeferredRewards, (gauge)));

        // Then: It reverts for a gauge of another factory, else pays only the surplus recipient.
        assertExpected(expected, success, result);
        if (!success) return;

        // And: Only the lock is written.
        assertWritesOnlyLock();
        assertEq(vm.getRecordedLogs().length, 0);
    }

    function prove_mint_burn_claimReward_emergencyBurn_claimDeferredRewards_claimSurplus_RevertWhileLocked(
        address caller,
        uint256 locked,
        uint256 id
    ) public {
        // Given: Any lock but the open one.
        stakedAM = stakedAMOnLeaf;
        vm.assume(locked != 1);
        vm.store(address(stakedAM), lockedSlot, bytes32(locked));
        bytes[] memory calls_ = new bytes[](6);
        calls_[0] = abi.encodeCall(StakedSlipstreamAM.mint, (id));
        calls_[1] = abi.encodeCall(StakedSlipstreamAM.burn, (id));
        calls_[2] = abi.encodeCall(StakedSlipstreamAM.claimReward, (id));
        calls_[3] = abi.encodeCall(StakedMetadex03CLAM.emergencyBurn, (id));
        calls_[4] = abi.encodeCall(StakedMetadex03CLAM.claimDeferredRewards, (gauge));
        calls_[5] = abi.encodeCall(StakedSlipstreamAM.claimSurplus, ());

        for (uint256 i; i < calls_.length; ++i) {
            // When: Any caller calls the asset module.
            vm.prank(caller);
            (bool success, bytes memory result) = address(stakedAM).call(calls_[i]);

            // Then: It reverts.
            assertFalse(success);
            assertEq(result, toError("REENTRANCY"));
        }
    }
}
