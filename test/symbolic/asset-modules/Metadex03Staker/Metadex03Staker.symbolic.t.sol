/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { ERC20 } from "../../../../lib/solmate/src/tokens/ERC20.sol";
import { IMetadex03Gauge } from "../../../../src/asset-modules/Metadex03/interfaces/IMetadex03Gauge.sol";
import { LibClone } from "../../../../lib/solady/src/utils/LibClone.sol";
import { Metadex03Staker } from "../../../../src/asset-modules/Metadex03/Metadex03Staker.sol";
import { StepCalleeMock } from "./StepCalleeMock.sol";
import { TokenCalls_Symbolic_Test } from "./TokenCalls.symbolic.t.sol";

/**
 * @notice Symbolic tests for the contract "Metadex03Staker".
 */
contract Metadex03Staker_Symbolic_Test is TokenCalls_Symbolic_Test {
    /* //////////////////////////////////////////////////////////////
                             TEST CONTRACTS
    ////////////////////////////////////////////////////////////// */

    address internal asset;
    address internal gauge;
    address internal staker;

    /* //////////////////////////////////////////////////////////////
                                  SETUP
    ////////////////////////////////////////////////////////////// */

    function setUp() public override {
        super.setUp();
        asset = address(new StepCalleeMock(address(steps)));
        gauge = address(new StepCalleeMock(address(steps)));
        staker = LibClone.cloneDeterministic(address(new Metadex03Staker()), bytes32(uint256(1)));
    }

    /* //////////////////////////////////////////////////////////////
                                  TESTS
    ////////////////////////////////////////////////////////////// */

    function prove_initialize_ApprovesTheAssetModuleAndTheGaugeForTheAssetModule(
        address caller,
        TokenAnswer memory approveAnswer,
        FailingCall memory failingCall
    ) public {
        // Given: Any caller, and any answers of the gauge and the asset.
        Expected memory expected;
        expected.failingCall = failingCall;
        expectError(expected, caller != address(this), Metadex03Staker.OnlyAssetModule.selector);
        expectCall(expected, gauge, abi.encodeCall(IMetadex03Gauge.setApprovalForAll, (address(this), true)));
        expectCall(expected, gauge, abi.encodeCall(IMetadex03Gauge.approveForClaim, (address(this), true)));
        expectApprove(expected, asset, abi.encodeCall(ERC20.approve, (gauge, type(uint256).max)), approveAnswer);

        // When: The caller initializes the staker.
        vm.prank(caller);
        (bool success, bytes memory result) = staker.call(abi.encodeCall(Metadex03Staker.initialize, (gauge, asset)));

        // Then: It reverts unless its deployer calls, else it makes the three calls in order.
        assertExpected(expected, success, result);
    }

    function prove_deposit_DepositsTheAmountInTheGaugeForTheAssetModule(
        address caller,
        uint256 amount,
        FailingCall memory failingCall
    ) public {
        // Given: Any caller, and any answer of the gauge.
        Expected memory expected;
        expected.failingCall = failingCall;
        expectError(expected, caller != address(this), Metadex03Staker.OnlyAssetModule.selector);
        expectCall(expected, gauge, abi.encodeCall(IMetadex03Gauge.deposit, (amount)));

        // When: The caller deposits an amount.
        vm.prank(caller);
        (bool success, bytes memory result) = staker.call(abi.encodeCall(Metadex03Staker.deposit, (gauge, amount)));

        // Then: It reverts unless its deployer calls, else it deposits the amount.
        assertExpected(expected, success, result);
    }

    function prove_emergencyWithdraw_SendsTheAmountOfTheGaugeToTheAssetModule(
        address caller,
        uint256 amount,
        TokenAnswer memory transferAnswer,
        FailingCall memory failingCall
    ) public {
        // Given: Any caller, and any answers of the gauge and the asset.
        Expected memory expected;
        expected.failingCall = failingCall;
        expectError(expected, caller != address(this), Metadex03Staker.OnlyAssetModule.selector);
        expectCall(expected, gauge, abi.encodeCall(IMetadex03Gauge.emergencyWithdraw, (amount)));
        expectTransfer(
            expected, asset, abi.encodeCall(ERC20.transfer, (address(this), amount)), transferAnswer, "TRANSFER_FAILED"
        );

        // When: The caller withdraws an amount.
        vm.prank(caller);
        (bool success, bytes memory result) =
            staker.call(abi.encodeCall(Metadex03Staker.emergencyWithdraw, (gauge, asset, amount)));

        // Then: It reverts unless its deployer calls, with the gauge and for a failed transfer.
        // And: Else it withdraws the amount and transfers it to its deployer.
        assertExpected(expected, success, result);
    }
}
