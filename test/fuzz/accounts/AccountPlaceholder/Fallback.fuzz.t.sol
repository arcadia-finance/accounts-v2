/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { AccountPlaceholder_Fuzz_Test } from "./_AccountPlaceholder.fuzz.t.sol";

/**
 * @notice Fuzz tests for calls to contract "AccountPlaceholder" that match no function.
 */
contract Fallback_AccountPlaceholder_Fuzz_Test is AccountPlaceholder_Fuzz_Test {
    /* ///////////////////////////////////////////////////////////////
                              SETUP
    /////////////////////////////////////////////////////////////// */

    function setUp() public override {
        AccountPlaceholder_Fuzz_Test.setUp();
    }

    /*//////////////////////////////////////////////////////////////
                              TESTS
    //////////////////////////////////////////////////////////////*/
    function testFuzz_Revert_fallback_UnknownSelector(address sender, bytes32 signature, bytes calldata data) public {
        // Given: A selector that does not match a function of the Account.
        bytes4 selector = bytes4(keccak256(abi.encode(signature)));

        // When: sender calls the Account.
        vm.prank(sender);
        (bool success, bytes memory result) = address(account_).call(abi.encodePacked(selector, data));

        // Then: It reverts.
        assertFalse(success);
        assertEq(result, "");
    }

    function testFuzz_Revert_fallback_NativeToken(address sender, uint256 amount) public {
        // Given: sender has a balance of the native token.
        vm.deal(sender, amount);

        // When: sender transfers the native token to the Account.
        vm.prank(sender);
        (bool success, bytes memory result) = address(account_).call{ value: amount }("");

        // Then: It reverts.
        assertFalse(success);
        assertEq(result, "");
    }
}
