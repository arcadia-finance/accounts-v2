/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { CalleeMock } from "../../accounts/CalleeMock.sol";
import { ExternalCalls_Symbolic_Test } from "../../accounts/ExternalCalls.symbolic.t.sol";
import { IMetadex03Gauge } from "../../../../src/asset-modules/Metadex03/interfaces/IMetadex03Gauge.sol";
import { PenaltyWindowsExtension } from "../../../utils/extensions/PenaltyWindowsExtension.sol";

/**
 * @notice Symbolic tests for the library "PenaltyWindows".
 */
contract PenaltyWindows_Symbolic_Test is ExternalCalls_Symbolic_Test {
    /* //////////////////////////////////////////////////////////////
                             TEST CONTRACTS
    ////////////////////////////////////////////////////////////// */

    address internal gauge;
    PenaltyWindowsExtension internal penaltyWindows;

    /* //////////////////////////////////////////////////////////////
                                  SETUP
    ////////////////////////////////////////////////////////////// */

    function setUp() public override {
        super.setUp();
        gauge = address(new CalleeMock(address(calls)));
        penaltyWindows = new PenaltyWindowsExtension();
    }

    /* //////////////////////////////////////////////////////////////
                                  TESTS
    ////////////////////////////////////////////////////////////// */

    function prove_isOpen_IsTheActivePenaltyOfAnAccountWithADepositBlock(
        address account,
        uint256 depositBlock,
        bool isPenaltyActive,
        Revert[2] memory answers
    ) public {
        // Given: Any answers of the gauge, asked for the penalty only with a deposit block.
        Expected memory expected = newExpected();
        expectView(
            expected,
            gauge,
            abi.encodeCall(IMetadex03Gauge.depositBlock, (account)),
            answers[0],
            abi.encode(depositBlock)
        );
        if (depositBlock != 0) {
            expectView(
                expected,
                gauge,
                abi.encodeCall(IMetadex03Gauge.isPenaltyActive, (account)),
                answers[1],
                abi.encode(isPenaltyActive)
            );
        }

        // When: Asking if the penalty window is open.
        (bool success, bytes memory result) =
            address(penaltyWindows).staticcall(abi.encodeCall(PenaltyWindowsExtension.isOpen, (gauge, account)));

        // Then: It reverts only with the gauge.
        assertExpected(expected, success, result);
        if (!success) return;

        // And: Else it is open for an account with a deposit block and an active penalty.
        assertEq(abi.decode(result, (bool)), depositBlock != 0 && isPenaltyActive);
    }
}
