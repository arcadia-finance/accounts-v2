/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { ERC20 } from "../../../../lib/solmate/src/tokens/ERC20.sol";
import { StakedPosition_Symbolic_Test } from "./StakedPosition.symbolic.t.sol";
import { StakingAM } from "../../../../src/asset-modules/abstracts/AbstractStakingAM.sol";
import { Vm } from "../../../../lib/forge-std/src/Vm.sol";

/**
 * @notice Common logic and symbolic tests of the asset modules that inherit "StakingAM".
 */
abstract contract StakingAM_Symbolic_Test is StakedPosition_Symbolic_Test {
    /* //////////////////////////////////////////////////////////////
                                 STRUCTS
    ////////////////////////////////////////////////////////////// */

    struct Balances {
        address surplusRecipient;
        uint256 locked;
        uint256 bookedSurplus;
        uint256 lastRewardBalance;
        uint256 rewardBalance;
    }

    /* //////////////////////////////////////////////////////////////
                                  TESTS
    ////////////////////////////////////////////////////////////// */

    function prove_setSurplusRecipient_WritesTheRecipientForTheOwner(
        address owner,
        address caller,
        address surplusRecipient,
        address newSurplusRecipient
    ) public {
        // Given: Any owner and recipient.
        setCaller(caller);
        stakedAM = stakedAMOnLeaf;
        address target = address(stakedAM);
        vm.store(target, ownerSlot, toWord(owner));
        vm.store(target, surplusRecipientSlot, toWord(surplusRecipient));
        Expected memory expected;
        expectError(expected, caller != owner, "UNAUTHORIZED");
        expectError(
            expected,
            newSurplusRecipient == address(0) || newSurplusRecipient == target,
            StakingAM.RecipientNotValid.selector
        );

        // When: The caller sets the recipient.
        vm.record();
        vm.recordLogs();
        vm.prank(caller);
        (bool success, bytes memory result) =
            target.call(abi.encodeCall(StakingAM.setSurplusRecipient, (newSurplusRecipient)));

        // Then: It reverts unless the owner calls, for the zero address and for the module.
        assertExpected(expected, success, result);
        assertEq(stakedAM.surplusRecipient(), success ? newSurplusRecipient : surplusRecipient);
        if (!success) return;

        // And: Else only the recipient is written, and emitted.
        assertWritesOnly(surplusRecipientSlot);
        Vm.Log[] memory logs = vm.getRecordedLogs();
        assertEq(logs.length, 1);
        assertLog(logs[0], StakingAM.SurplusRecipientSet.selector, toWord(newSurplusRecipient), "");
    }

    function prove_claimableSurplus_IsTheRewardBalanceAboveTheRewardsOfThePositions(
        uint256 bookedSurplus,
        uint256 lastRewardBalance,
        uint256 rewardBalance,
        FailingCall memory failingCall
    ) public {
        // Given: Any surplus, last reward balance and answer of the reward token.
        stakedAM = stakedAMOnLeaf;
        vm.store(address(stakedAM), bookedSurplusSlot, bytes32(bookedSurplus));
        vm.store(address(stakedAM), lastRewardBalanceSlot, bytes32(lastRewardBalance));
        Expected memory expected;
        expected.failingCall = failingCall;
        uint256 surplus = expectSurplus(expected, bookedSurplus, lastRewardBalance, rewardBalance);

        // When: Getting the claimable surplus.
        (bool success, bytes memory result) =
            address(stakedAM).staticcall(abi.encodeCall(StakingAM.claimableSurplus, ()));

        // Then: It is the surplus and the balance less the last balance, or a panic.
        assertExpected(expected, success, result);
        if (success) assertEq(abi.decode(result, (uint256)), surplus);
    }

    function prove_claimSurplus_PaysTheClaimableSurplusToTheRecipient(
        address caller,
        Balances memory balances,
        TokenAnswer memory transferAnswer,
        FailingCall memory failingCall
    ) public {
        // Given: Any recipient, surplus and last balance, and any answers of the reward token.
        setCaller(caller);
        stakedAM = stakedAMOnLeaf;
        address target = address(stakedAM);
        vm.store(target, lockedSlot, bytes32(balances.locked));
        vm.store(target, surplusRecipientSlot, toWord(balances.surplusRecipient));
        vm.store(target, bookedSurplusSlot, bytes32(balances.bookedSurplus));
        vm.store(target, lastRewardBalanceSlot, bytes32(balances.lastRewardBalance));
        Expected memory expected;
        expected.failingCall = failingCall;
        expectError(expected, balances.locked != 1, "REENTRANCY");
        expectError(expected, caller != balances.surplusRecipient, StakingAM.NotRecipient.selector);
        uint256 surplus =
            expectSurplus(expected, balances.bookedSurplus, balances.lastRewardBalance, balances.rewardBalance);
        if (surplus > 0) {
            expectSub(expected, balances.lastRewardBalance, balances.bookedSurplus);
            expectTransfer(
                expected,
                rewardToken,
                abi.encodeCall(ERC20.transfer, (caller, surplus)),
                transferAnswer,
                "TRANSFER_FAILED"
            );
        }

        // When: The caller claims the surplus.
        vm.record();
        vm.recordLogs();
        vm.prank(caller);
        (bool success, bytes memory result) = target.call(abi.encodeCall(StakingAM.claimSurplus, ()));

        // Then: It reverts at its first failing check, else it transfers the claimable surplus.
        assertExpected(expected, success, result);
        if (!success) return;

        // And: The surplus is zero, and leaves the last reward balance.
        assertEq(uint256(vm.load(target, bookedSurplusSlot)), surplus > 0 ? 0 : balances.bookedSurplus);
        unchecked {
            assertEq(
                uint256(vm.load(target, lastRewardBalanceSlot)),
                surplus > 0 ? balances.lastRewardBalance - balances.bookedSurplus : balances.lastRewardBalance
            );
        }
        assertEq(uint256(vm.load(target, lockedSlot)), 1);
        bytes32[] memory slots = new bytes32[](3);
        slots[0] = bookedSurplusSlot;
        slots[1] = lastRewardBalanceSlot;
        slots[2] = lockedSlot;
        assertWritesOnly(target, slots);

        // And: The claim of a surplus is emitted.
        Vm.Log[] memory logs = vm.getRecordedLogs();
        assertEq(logs.length, surplus > 0 ? 1 : 0);
        if (surplus > 0) {
            assertLog(logs[0], StakingAM.SurplusClaimed.selector, toWord(caller), abi.encode(surplus));
        }
    }
}
