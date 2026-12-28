/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { Creditor } from "../../../src/abstracts/Creditor.sol";
import { Creditor_Fuzz_Test } from "./_Creditor.fuzz.t.sol";
import { CreditorExtension } from "../../utils/extensions/CreditorExtension.sol";

/**
 * @notice Fuzz tests for the function "_setAccountVersion" of contract "Creditor".
 */
contract SetAccountVersion_Creditor_Fuzz_Test is Creditor_Fuzz_Test {
    /* ///////////////////////////////////////////////////////////////
                            TEST CONTRACTS
    /////////////////////////////////////////////////////////////// */

    CreditorExtension internal creditorExtension;

    /* ///////////////////////////////////////////////////////////////
                              SETUP
    /////////////////////////////////////////////////////////////// */

    function setUp() public override {
        Creditor_Fuzz_Test.setUp();

        creditorExtension = new CreditorExtension(address(0));
    }

    /*//////////////////////////////////////////////////////////////
                              TESTS
    //////////////////////////////////////////////////////////////*/
    function testFuzz_Success_setAccountVersion(uint256 accountVersion, bool initialFlag, bool isValid) public {
        // Given: The Account version has an initial flag.
        creditorExtension.setAccountVersion(accountVersion, initialFlag);

        // When: The flag of the Account version is set.
        // Then: The correct event is emitted.
        vm.expectEmit(address(creditorExtension));
        emit Creditor.ValidAccountVersionsUpdated(accountVersion, isValid);
        creditorExtension.setAccountVersion(accountVersion, isValid);

        // And: The flag is stored.
        assertEq(creditorExtension.isValidVersion(accountVersion), isValid);
    }
}
