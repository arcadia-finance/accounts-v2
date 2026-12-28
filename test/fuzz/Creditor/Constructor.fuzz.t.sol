/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { Creditor } from "../../../src/abstracts/Creditor.sol";
import { Creditor_Fuzz_Test } from "./_Creditor.fuzz.t.sol";
import { CreditorExtension } from "../../utils/extensions/CreditorExtension.sol";

/**
 * @notice Fuzz tests for the constructor of contract "Creditor".
 */
contract Constructor_Creditor_Fuzz_Test is Creditor_Fuzz_Test {
    /* ///////////////////////////////////////////////////////////////
                              SETUP
    /////////////////////////////////////////////////////////////// */

    function setUp() public override {
        Creditor_Fuzz_Test.setUp();
    }

    /*//////////////////////////////////////////////////////////////
                              TESTS
    //////////////////////////////////////////////////////////////*/
    function testFuzz_Success_deployment(address riskManager) public {
        // When: A Creditor is deployed.
        // Then: The correct event is emitted.
        vm.expectEmit();
        emit Creditor.RiskManagerUpdated(riskManager);
        CreditorExtension creditorExtension = new CreditorExtension(riskManager);

        // And: The Risk Manager is set.
        assertEq(creditorExtension.riskManager(), riskManager);
    }
}
