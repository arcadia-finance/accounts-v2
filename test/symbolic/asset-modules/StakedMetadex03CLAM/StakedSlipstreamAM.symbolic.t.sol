/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { ERC721TokenReceiver } from "../../../../lib/solmate/src/tokens/ERC721.sol";
import { StakedPositions_Symbolic_Test } from "./StakedPositions.symbolic.t.sol";
import { StakedSlipstreamAM } from "../../../../src/asset-modules/Slipstream/StakedSlipstreamAM.sol";
import { Vm } from "../../../../lib/forge-std/src/Vm.sol";

/**
 * @notice Common logic and symbolic tests of the asset modules that inherit "StakedSlipstreamAM".
 */
abstract contract StakedSlipstreamAM_Symbolic_Test is StakedPositions_Symbolic_Test {
    /* //////////////////////////////////////////////////////////////
                              HELPER FUNCTIONS
    ////////////////////////////////////////////////////////////// */

    function assertWritesOnlyLock() internal view {
        bytes32[] memory slots = new bytes32[](1);
        slots[0] = lockedSlot;
        assertWritesOnly(address(stakedAM), slots);
        assertEq(uint256(vm.load(address(stakedAM), lockedSlot)), 1);
    }

    /* //////////////////////////////////////////////////////////////
                                  TESTS
    ////////////////////////////////////////////////////////////// */

    function prove_setSurplusRecipient_SetsAnyRecipientButZeroAndItselfForTheOwner(
        address caller,
        address owner,
        address surplusRecipient
    ) public {
        // Given: Any owner.
        stakedAM = stakedAMOnLeaf;
        vm.store(address(stakedAM), ownerSlot, toWord(owner));

        // When: Any caller sets the surplus recipient.
        vm.record();
        vm.recordLogs();
        vm.prank(caller);
        (bool success, bytes memory result) =
            address(stakedAM).call(abi.encodeCall(StakedSlipstreamAM.setSurplusRecipient, (surplusRecipient)));

        // Then: It reverts unless the owner calls, and for the zero address and the asset module.
        bool isValid = surplusRecipient != address(0) && surplusRecipient != address(stakedAM);
        assertEq(success, caller == owner && isValid);
        if (!success) {
            if (caller != owner) assertEq(result, toError("UNAUTHORIZED"));
            else assertEq(result, abi.encodeWithSelector(StakedSlipstreamAM.RecipientNotValid.selector));
            return;
        }

        // And: Else only the surplus recipient is written.
        assertEq(stakedAM.surplusRecipient(), surplusRecipient);
        bytes32[] memory slots = new bytes32[](1);
        slots[0] = surplusRecipientSlot;
        assertWritesOnly(address(stakedAM), slots);

        // And: The recipient is emitted.
        Vm.Log[] memory logs = vm.getRecordedLogs();
        assertEq(logs.length, 1);
        assertLog(logs[0], address(stakedAM), StakedSlipstreamAM.SurplusRecipientSet.selector, surplusRecipient, "");
    }

    function prove_claimSurplus_PaysTheRewardBalanceToTheSurplusRecipient(
        Position memory position,
        uint256 rewardBalance,
        Revert memory answer,
        TransferAnswer memory transfer
    ) public {
        // Given: Any surplus recipient and reward balance, and a caller without code.
        vm.assume(position.caller.code.length == 0);
        setPosition(position);
        Expected memory expected = newExpected();
        expectRevertWhen(
            expected,
            position.caller != position.surplusRecipient,
            abi.encodeWithSelector(StakedSlipstreamAM.NotRecipient.selector)
        );
        expectBalance(expected, contracts.rewardToken, answer, rewardBalance);
        expectTransfer(expected, contracts.rewardToken, position.caller, rewardBalance, transfer);

        // When: Any caller claims the surplus.
        vm.record();
        vm.recordLogs();
        vm.prank(position.caller);
        (bool success, bytes memory result) =
            address(stakedAM).call(abi.encodeCall(StakedSlipstreamAM.claimSurplus, ()));

        // Then: It reverts unless the recipient calls, and else pays the whole reward balance.
        assertExpected(expected, success, result);
        if (!success) return;

        // And: Only the lock is written, and a paid surplus is emitted.
        assertWritesOnlyLock();
        Vm.Log[] memory logs = vm.getRecordedLogs();
        assertEq(logs.length, rewardBalance > 0 ? 1 : 0);
        if (rewardBalance == 0) return;
        assertLog(
            logs[0],
            address(stakedAM),
            StakedSlipstreamAM.SurplusClaimed.selector,
            position.caller,
            abi.encode(rewardBalance)
        );
    }

    function prove_claimableSurplus_IsTheRewardBalance(uint256 rewardBalance, Revert memory answer) public {
        // Given: Any reward balance.
        stakedAM = stakedAMOnLeaf;
        Expected memory expected = newExpected();
        expectBalance(expected, contracts.rewardToken, answer, rewardBalance);

        // When: Getting the claimable surplus.
        (bool success, bytes memory result) =
            address(stakedAM).staticcall(abi.encodeCall(StakedSlipstreamAM.claimableSurplus, ()));

        // Then: It reverts only with the reward token, and else is the whole balance.
        assertExpected(expected, success, result);
        if (success) assertEq(abi.decode(result, (uint256)), rewardBalance);
    }

    function prove_onERC721Received_ReturnsItsSelector(address[2] memory accounts, uint256 id, bytes32 data)
        public
        view
    {
        // Given: Any operator, sender, id and data.
        // When: Calling the asset module as the recipient of an ERC721.
        bytes4 selector = stakedAMOnLeaf.onERC721Received(accounts[0], accounts[1], id, abi.encodePacked(data));

        // Then: It returns the selector of the function.
        assertEq(selector, ERC721TokenReceiver.onERC721Received.selector);
    }
}
