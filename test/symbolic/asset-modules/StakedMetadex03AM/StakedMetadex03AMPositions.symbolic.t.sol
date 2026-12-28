/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { ERC20 } from "../../../../lib/solmate/src/tokens/ERC20.sol";
import { ERC721, ERC721TokenReceiver } from "../../../../lib/solmate/src/tokens/ERC721.sol";
import { IEmissionsHandler } from "../../../../src/asset-modules/Metadex03/interfaces/IEmissionsHandler.sol";
import { IFactoryRegistry } from "../../../../src/asset-modules/Metadex03/interfaces/IFactoryRegistry.sol";
import { ILeafVoter } from "../../../../src/asset-modules/Metadex03/interfaces/ILeafVoter.sol";
import { IMetadex03Gauge } from "../../../../src/asset-modules/Metadex03/interfaces/IMetadex03Gauge.sol";
import { StakedMetadex03AM } from "../../../../src/asset-modules/Metadex03/StakedMetadex03AM.sol";
import { StakingAM } from "../../../../src/asset-modules/abstracts/AbstractStakingAM.sol";
import { StakingAM_Symbolic_Test } from "./StakingAM.symbolic.t.sol";
import { Vm } from "../../../../lib/forge-std/src/Vm.sol";

/**
 * @notice Symbolic tests for the positions and the rewards of the contract "StakedMetadex03AM".
 */
contract StakedMetadex03AMPositions_Symbolic_Test is StakingAM_Symbolic_Test {
    /* //////////////////////////////////////////////////////////////
                              HELPER FUNCTIONS
    ////////////////////////////////////////////////////////////// */

    function assertDecreaseLiquidity(
        Position memory position,
        Claim memory claim,
        TokenAnswer[2] memory transferAnswers,
        uint128 amount,
        FailingCall memory failingCall,
        bytes memory call_
    ) internal returns (bool success, bytes memory result, uint256 rewards) {
        setPosition(position, claim.isRoot);
        Expected memory expected;
        expected.failingCall = failingCall;
        expectError(expected, position.locked != 1, "REENTRANCY");
        expectError(expected, amount == 0, StakingAM.ZeroAmount.selector);
        expectError(expected, position.owner != CALLER, StakingAM.NotOwner.selector);
        (position.bookedSurplus, rewards) = expectClaim(
            expected, position, claim, abi.encodeCall(IMetadex03Gauge.withdrawFrom, (amount, getStaker(position.id)))
        );
        expectSub(expected, position.totalStaked, amount);
        expectSub(expected, position.amountStaked, amount);
        position.lastRewardBalance = expectRewards(expected, rewards, claim.newRewardBalance, transferAnswers[0]);
        expectTransfer(
            expected, asset, abi.encodeCall(ERC20.transfer, (CALLER, amount)), transferAnswers[1], "TRANSFER_FAILED"
        );

        vm.record();
        vm.recordLogs();
        vm.prank(CALLER);
        (success, result) = address(stakedAM).call(call_);

        assertExpected(expected, success, result);
        if (!success) return (success, result, rewards);

        unchecked {
            position.totalStaked -= amount;
            position.amountStaked -= amount;
        }
        position.lastRewardPosition = 0;
        bool isBurned = position.amountStaked == 0;
        if (isBurned) burnPosition(position);
        assertPosition(position);
        assertPaymentLogs(position.id, amount, rewards, isBurned);
    }

    function assertMint(
        Position memory position,
        Claim memory claim,
        bool isAllowed,
        TokenAnswer[3] memory tokenAnswers,
        uint128 amount,
        FailingCall memory failingCall,
        bytes32 receiverAnswer
    ) internal virtual {
        position.id = 1;
        setPosition(position, false);
        vm.store(address(stakedAM), mappingSlot(position.id, positionStateSlot, 0), toWord(position.approved));
        vm.store(address(stakedAM), mappingSlot(asset, assetStateSlot, 1), toWord(isAllowed));
        address staker = getStaker(position.id);
        Expected memory expected;
        expected.failingCall = failingCall;
        expectError(expected, position.locked != 1, "REENTRANCY");
        expectError(expected, amount == 0, StakingAM.ZeroAmount.selector);
        expectTransfer(
            expected,
            asset,
            abi.encodeCall(ERC20.transferFrom, (CALLER, address(stakedAM), amount)),
            tokenAnswers[0],
            "TRANSFER_FROM_FAILED"
        );
        expectError(expected, !isAllowed, StakingAM.AssetNotAllowed.selector);
        expectRewardBalance(expected, claim.rewardBalance);
        expectCall(expected, gauge, abi.encodeCall(IMetadex03Gauge.setApprovalForAll, (address(stakedAM), true)));
        expectCall(expected, gauge, abi.encodeCall(IMetadex03Gauge.approveForClaim, (address(stakedAM), true)));
        expectApprove(expected, asset, abi.encodeCall(ERC20.approve, (gauge, type(uint256).max)), tokenAnswers[1]);
        expectTransfer(
            expected, asset, abi.encodeCall(ERC20.transfer, (staker, amount)), tokenAnswers[2], "TRANSFER_FAILED"
        );
        expectCall(expected, gauge, abi.encodeCall(IMetadex03Gauge.deposit, (amount)));
        position.lastRewardPosition = 0;
        uint256 newLastRewardPosition;
        (position.bookedSurplus, newLastRewardPosition) = expectClaimed(expected, position, claim, 0);
        position.totalStaked = expectAdd128(expected, position.totalStaked, amount);
        expectError(expected, position.owner != address(0), "ALREADY_MINTED");
        if (CALLER.code.length > 0) {
            expectView(
                expected,
                CALLER,
                abi.encodeCall(ERC721TokenReceiver.onERC721Received, (CALLER, address(0), position.id, "")),
                receiverAnswer
            );
            if (uint256(receiverAnswer) << 32 != 0) expectRevert(expected, "");
            expectError(
                expected, bytes4(receiverAnswer) != ERC721TokenReceiver.onERC721Received.selector, "UNSAFE_RECIPIENT"
            );
        }

        vm.record();
        vm.recordLogs();
        vm.prank(CALLER);
        (bool success, bytes memory result) = address(stakedAM).call(abi.encodeCall(StakingAM.mint, (asset, amount)));

        assertExpected(expected, success, result);
        if (!success) return;
        assertEq(abi.decode(result, (uint256)), position.id);
        assertEq(keccak256(staker.code), keccak256(getStakerCode()));
        assertEq(vm.load(address(stakedAM), lastPositionIdSlot), bytes32(position.id));

        position.owner = CALLER;
        unchecked {
            ++position.balance;
        }
        position.amountStaked = amount;
        position.lastRewardPerTokenPosition = 0;
        position.lastRewardPosition = uint128(newLastRewardPosition);
        position.lastRewardBalance = claim.newRewardBalance;
        assertPosition(position);
        assertMintLogs(position.id, amount);
    }

    /* //////////////////////////////////////////////////////////////
                                  TESTS
    ////////////////////////////////////////////////////////////// */

    /// forge-config: default.symbolic.max_depth = 100000
    function prove_decreaseLiquidity_RevertsAtItsFirstFailingCheckAndPaysTheOwner(
        Position memory position,
        Claim memory claim,
        TokenAnswer[2] memory transferAnswers,
        uint128 amount,
        FailingCall memory failingCall
    ) public {
        // Given: Any position, and any answers of the gauge, the handler and the tokens.
        // When: The caller decreases the liquidity.
        // Then: It reverts at its first failing check, else it withdraws and pays the caller.
        // And: The position and the module hold what is left, and nothing else is written.
        (bool success, bytes memory result, uint256 rewards) = assertDecreaseLiquidity(
            position,
            claim,
            transferAnswers,
            amount,
            failingCall,
            abi.encodeCall(StakingAM.decreaseLiquidity, (position.id, amount))
        );

        // And: It returns the rewards.
        if (success) assertEq(abi.decode(result, (uint256)), rewards);
    }

    /// forge-config: default.symbolic.max_depth = 100000
    function prove_burn_ActsAsADecreaseOfTheWholeLiquidity(
        Position memory position,
        Claim memory claim,
        TokenAnswer[2] memory transferAnswers,
        FailingCall memory failingCall
    ) public virtual {
        // Given: Any position, and any answers of the gauge, the handler and the tokens.
        // When: The caller burns the position.
        // Then: It acts as a decrease of the liquidity with the amount staked, without a result.
        (bool success, bytes memory result,) = assertDecreaseLiquidity(
            position,
            claim,
            transferAnswers,
            position.amountStaked,
            failingCall,
            abi.encodeCall(StakingAM.burn, (position.id))
        );
        if (success) assertEq(result.length, 0);
    }

    /// forge-config: default.symbolic.max_depth = 100000
    function prove_claimReward_RevertsAtItsFirstFailingCheckAndPaysTheOwner(
        Position memory position,
        Claim memory claim,
        TokenAnswer memory transferAnswer,
        FailingCall memory failingCall
    ) public {
        // Given: Any position, and any answers of the gauge, the handler and the reward token.
        setPosition(position, claim.isRoot);
        Expected memory expected;
        expected.failingCall = failingCall;
        expectError(expected, position.locked != 1, "REENTRANCY");
        expectError(expected, position.owner != CALLER, StakingAM.NotOwner.selector);
        uint256 rewards;
        (position.bookedSurplus, rewards) = expectClaim(
            expected,
            position,
            claim,
            abi.encodeCall(IMetadex03Gauge.claimEmissions, (getStaker(position.id), address(stakedAM)))
        );
        position.lastRewardBalance = expectRewards(expected, rewards, claim.newRewardBalance, transferAnswer);

        // When: The caller claims the rewards.
        vm.record();
        vm.recordLogs();
        vm.prank(CALLER);
        (bool success, bytes memory result) =
            address(stakedAM).call(abi.encodeCall(StakingAM.claimReward, (position.id)));

        // Then: It reverts at its first failing check, else it claims and pays the caller.
        assertExpected(expected, success, result);
        if (!success) return;
        assertEq(abi.decode(result, (uint256)), rewards);
        assertPaymentLogs(position.id, 0, rewards, false);

        // And: The position has no rewards, and only the module and its surplus are updated.
        position.lastRewardPosition = 0;
        assertPosition(position);
    }

    /// forge-config: default.symbolic.max_depth = 100000
    function prove_increaseLiquidity_RevertsAtItsFirstFailingCheckAndStakesTheAmount(
        Position memory position,
        Claim memory claim,
        TokenAnswer[2] memory transferAnswers,
        uint128 amount,
        FailingCall memory failingCall
    ) public {
        // Given: Any position with a staker, and any answers of the gauge and the tokens.
        position.id = 1;
        setPosition(position, claim.isRoot);
        address staker = setStaker(position.id);
        Expected memory expected;
        expected.failingCall = failingCall;
        expectError(expected, position.locked != 1, "REENTRANCY");
        expectError(expected, amount == 0, StakingAM.ZeroAmount.selector);
        expectError(expected, position.owner != CALLER, StakingAM.NotOwner.selector);
        expectTransfer(
            expected,
            asset,
            abi.encodeCall(ERC20.transferFrom, (CALLER, address(stakedAM), amount)),
            transferAnswers[0],
            "TRANSFER_FROM_FAILED"
        );
        expectRewardBalance(expected, claim.rewardBalance);
        uint256 surplus = expectReleasedEmissions(
            expected, position, claim, abi.encodeCall(IMetadex03Gauge.claimEmissions, (staker, address(stakedAM)))
        );
        expectTransfer(
            expected, asset, abi.encodeCall(ERC20.transfer, (staker, amount)), transferAnswers[1], "TRANSFER_FAILED"
        );
        expectCall(expected, gauge, abi.encodeCall(IMetadex03Gauge.deposit, (amount)));
        uint256 newLastRewardPosition;
        (position.bookedSurplus, newLastRewardPosition) = expectClaimed(expected, position, claim, surplus);
        position.totalStaked = expectAdd128(expected, position.totalStaked, amount);
        position.amountStaked = expectAdd128(expected, position.amountStaked, amount);

        // When: The caller increases the liquidity.
        vm.record();
        vm.recordLogs();
        vm.prank(CALLER);
        (bool success, bytes memory result) =
            address(stakedAM).call(abi.encodeCall(StakingAM.increaseLiquidity, (position.id, amount)));

        // Then: It reverts at its first failing check, else it claims before it stakes.
        assertExpected(expected, success, result);
        if (!success) return;
        Vm.Log[] memory logs = vm.getRecordedLogs();
        assertEq(logs.length, 1);
        assertLog(
            logs[0], StakingAM.LiquidityIncreased.selector, bytes32(position.id), toWord(asset), abi.encode(amount)
        );

        // And: The position has the amount and the claimed rewards, and nothing else is written.
        position.lastRewardBalance = claim.newRewardBalance;
        position.lastRewardPosition = uint128(newLastRewardPosition);
        assertPosition(position);
    }

    /// forge-config: default.symbolic.max_depth = 100000
    function prove_emergencyBurn_RevertsAtItsFirstFailingCheckAndPaysTheOwner(
        Position memory position,
        uint256 rewardBalance,
        TokenAnswer[3] memory transferAnswers,
        FailingCall memory failingCall
    ) public {
        // Given: Any position with a staker, and any answers of the gauge and the tokens.
        position.id = 1;
        setPosition(position, false);
        setStaker(position.id);
        uint256 amount = position.amountStaked;
        uint256 rewards = position.lastRewardPosition;
        Expected memory expected;
        expected.failingCall = failingCall;
        expectError(expected, position.locked != 1, "REENTRANCY");
        expectError(expected, position.owner != CALLER, StakingAM.NotOwner.selector);
        expectRewardBalance(expected, rewardBalance);
        uint256 surplus = expectSub(expected, rewardBalance, position.lastRewardBalance);
        position.bookedSurplus = expectAdd(expected, position.bookedSurplus, surplus);
        expectCall(expected, gauge, abi.encodeCall(IMetadex03Gauge.emergencyWithdraw, (amount)));
        expectTransfer(
            expected,
            asset,
            abi.encodeCall(ERC20.transfer, (address(stakedAM), amount)),
            transferAnswers[0],
            "TRANSFER_FAILED"
        );
        expectSub(expected, position.totalStaked, amount);
        position.lastRewardBalance = expectRewards(expected, rewards, rewardBalance, transferAnswers[1]);
        expectTransfer(
            expected, asset, abi.encodeCall(ERC20.transfer, (CALLER, amount)), transferAnswers[2], "TRANSFER_FAILED"
        );

        // When: The caller burns the position without a claim.
        vm.record();
        vm.recordLogs();
        vm.prank(CALLER);
        (bool success, bytes memory result) =
            address(stakedAM).call(abi.encodeCall(StakedMetadex03AM.emergencyBurn, (position.id)));

        // Then: It reverts at its first failing check, else it withdraws and pays the caller.
        assertExpected(expected, success, result);
        if (!success) return;
        assertEq(abi.decode(result, (uint256)), rewards);

        // And: The position is burned, and nothing else is written.
        unchecked {
            position.totalStaked -= uint128(amount);
        }
        burnPosition(position);
        assertPosition(position);
        Vm.Log[] memory logs = vm.getRecordedLogs();
        assertEq(logs.length, rewards > 0 ? 3 : 2);
        assertLog(logs[0], ERC721.Transfer.selector, toWord(CALLER), 0, bytes32(position.id));
        if (rewards > 0) {
            assertLog(
                logs[1], StakingAM.RewardPaid.selector, bytes32(position.id), toWord(rewardToken), abi.encode(rewards)
            );
        }
        assertLog(
            logs[logs.length - 1],
            StakingAM.LiquidityDecreased.selector,
            bytes32(position.id),
            toWord(asset),
            abi.encode(amount)
        );
    }

    /// forge-config: default.symbolic.max_depth = 100000
    function prove_mint_ToAnAddressWithoutCode_RevertsAtItsFirstFailingCheckAndStakesTheAmount(
        Position memory position,
        Claim memory claim,
        bool isAllowed,
        TokenAnswer[3] memory tokenAnswers,
        uint128 amount,
        FailingCall memory failingCall
    ) public {
        // Given: Any state of the new position, and any answers of the gauge and the tokens.
        // When: A caller without code mints a position.
        // Then: It reverts at its first failing check, else it stakes through a new staker.
        // And: The position has the amount and the claimed rewards, and nothing else is written.
        assertMint(position, claim, isAllowed, tokenAnswers, amount, failingCall, 0);
    }

    /// forge-config: default.symbolic.max_depth = 100000
    function prove_mint_ToAContract_RevertsAtItsFirstFailingCheckAndStakesTheAmount(
        Position memory position,
        Claim memory claim,
        bool isAllowed,
        TokenAnswer[3] memory tokenAnswers,
        uint128 amount,
        FailingCall memory failingCall,
        bytes32 receiverAnswer
    ) public {
        // Given: Any state of the position, and any answers of the caller, gauge and tokens.
        // When: A contract mints a position.
        // Then: It reverts at its first failing check, else it stakes through a new staker.
        // And: The position has the amount and the claimed rewards, and nothing else is written.
        vm.etch(CALLER, asset.code);
        assertMint(position, claim, isAllowed, tokenAnswers, amount, failingCall, receiverAnswer);
    }

    function prove_getStaker_IsTheCreate2AddressOfTheStakerOfThePosition(uint256 positionId) public {
        // Given: Any position.
        stakedAM = stakedAMOnLeaf;

        // When: Getting its staker.
        // Then: It is the CREATE2 address of a minimal proxy of the staker, with the id as salt.
        assertEq(stakedAM.getStaker(positionId), getStaker(positionId));
    }

    function prove_claimDeferredRewards_ClaimsForABurnedPositionToTheSurplusRecipient(
        uint256 positionId,
        address owner,
        address surplusRecipient,
        uint256 locked,
        address pool,
        address poolGauge,
        uint256 deferredEmissions,
        FailingCall memory failingCall
    ) public {
        // Given: Any position, recipient and gauge, and any answers of the registry and gauge.
        stakedAM = stakedAMOnLeaf;
        address target = address(stakedAM);
        vm.store(target, lockedSlot, bytes32(locked));
        vm.store(target, surplusRecipientSlot, toWord(surplusRecipient));
        vm.store(target, mappingSlot(positionId, ownerOfSlot, 0), toWord(owner));
        vm.store(target, mappingSlot(pool, assetToGaugeSlot, 0), toWord(poolGauge));
        Expected memory expected;
        expected.failingCall = failingCall;
        expectError(expected, locked != 1, "REENTRANCY");
        expectView(expected, factoryRegistry, abi.encodeCall(IFactoryRegistry.gaugeToTarget, (gauge)), toWord(pool));
        expectError(expected, poolGauge != gauge, gaugeNotValidSelector);
        expectError(expected, owner != address(0), StakedMetadex03AM.PositionNotBurned.selector);
        address staker = getStaker(positionId);
        expectView(
            expected, gauge, abi.encodeCall(IMetadex03Gauge.deferredEmissions, (staker)), bytes32(deferredEmissions)
        );
        if (deferredEmissions > 0) {
            expectCall(expected, gauge, abi.encodeCall(IMetadex03Gauge.claimEmissions, (staker, surplusRecipient)));
        }

        // When: Any caller claims the deferred emissions of the position.
        vm.record();
        vm.recordLogs();
        vm.prank(CALLER);
        (bool success, bytes memory result) =
            target.call(abi.encodeCall(StakedMetadex03AM.claimDeferredRewards, (gauge, positionId)));

        // Then: It reverts at its first failing check, else it claims to the recipient.
        assertExpected(expected, success, result);
        if (!success) return;

        // And: Nothing is written or emitted.
        assertEq(uint256(vm.load(target, lockedSlot)), 1);
        assertWritesOnly(lockedSlot);
        assertEq(vm.getRecordedLogs().length, 0);
    }

    /// forge-config: default.symbolic.max_depth = 100000
    function prove_rewardOf_IsTheLastRewardAndWhatAClaimReleasesOfTheEarnedEmissions(
        Position memory position,
        bool isRoot,
        uint256 minRedeemAmount,
        uint256 chainStatus,
        uint256 deferredEmissions,
        uint256 pendingRedeems,
        uint256 earned,
        FailingCall memory failingCall
    ) public virtual {
        // Given: Any position, minimum amount, and answers of the voter, gauge and handler.
        if (isRoot) stakedAMOnRoot = deployStakedAM(true, minRedeemAmount);
        else minRedeemAmount = 0;
        setPosition(position, isRoot);
        address staker = getStaker(position.id);
        Expected memory expected;
        expected.failingCall = failingCall;
        expectView(expected, leafVoter, abi.encodeCall(ILeafVoter.chainStatus, ()), bytes32(chainStatus));
        if (chainStatus > uint256(type(ILeafVoter.ChainStatus).max)) expectRevert(expected, "");
        uint256 reward;
        if (
            chainStatus == uint256(ILeafVoter.ChainStatus.Active)
                || chainStatus == uint256(ILeafVoter.ChainStatus.Sunset)
        ) {
            expectView(
                expected, gauge, abi.encodeCall(IMetadex03Gauge.deferredEmissions, (staker)), bytes32(deferredEmissions)
            );
            if (isRoot) {
                expectView(
                    expected,
                    handler,
                    abi.encodeCall(IEmissionsHandler.pendingRedeems, (address(stakedAM))),
                    bytes32(pendingRedeems)
                );
            } else {
                pendingRedeems = 0;
            }
            expectView(expected, gauge, abi.encodeCall(IMetadex03Gauge.earned, (staker)), bytes32(earned));
            uint256 total = expectAdd(expected, earned, pendingRedeems);
            if (total >= minRedeemAmount) reward = expectSub(expected, earned, deferredEmissions);
        }
        reward = expectAdd(expected, position.lastRewardPosition, reward);
        if (reward > type(uint128).max) expectRevert(expected, "");

        // When: Getting the reward of the position.
        (bool success, bytes memory result) =
            address(stakedAM).staticcall(abi.encodeCall(StakingAM.rewardOf, (position.id)));

        // Then: It adds the earned less the deferred emissions, once they reach the minimum.
        assertExpected(expected, success, result);
        if (success) assertEq(abi.decode(result, (uint256)), reward);
    }
}
