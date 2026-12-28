/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { AccountErrors } from "../../../../src/libraries/Errors.sol";
import { AccountV4_Fuzz_Test } from "./_AccountV4.fuzz.t.sol";

/**
 * @notice Fuzz tests for the function "fallback" of contract "AccountV4".
 */
contract Fallback_AccountV4_Fuzz_Test is AccountV4_Fuzz_Test {
    /* ///////////////////////////////////////////////////////////////
                              SETUP
    /////////////////////////////////////////////////////////////// */

    function setUp() public override {
        AccountV4_Fuzz_Test.setUp();
    }

    /*//////////////////////////////////////////////////////////////
                              TESTS
    //////////////////////////////////////////////////////////////*/
    function testFuzz_Revert_fallback_NoFallback(address sender, bytes32 signature, bytes calldata data) public {
        // Given: A selector that does not match a function of the Account.
        bytes4 selector = bytes4(keccak256(abi.encode(signature)));

        // When: sender calls the Account.
        vm.prank(sender);
        (bool success, bytes memory result) = address(accountSpot).call(abi.encodePacked(selector, data));

        // Then: It reverts.
        assertFalse(success);
        assertEq(result, abi.encodePacked(AccountErrors.NoFallback.selector));
    }
}
