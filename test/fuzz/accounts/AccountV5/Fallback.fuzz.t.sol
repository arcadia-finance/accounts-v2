/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { AccountErrors } from "../../../../src/libraries/Errors.sol";
import { AccountV5_Fuzz_Test } from "./_AccountV5.fuzz.t.sol";

/**
 * @notice Fuzz tests for the function "fallback" of contract "AccountV5".
 */
// forge-lint: disable-next-item(unsafe-typecast)
contract Fallback_AccountV5_Fuzz_Test is AccountV5_Fuzz_Test {
    /* ///////////////////////////////////////////////////////////////
                              SETUP
    /////////////////////////////////////////////////////////////// */

    function setUp() public override {
        AccountV5_Fuzz_Test.setUp();
    }

    /*//////////////////////////////////////////////////////////////
                              TESTS
    //////////////////////////////////////////////////////////////*/
    function testFuzz_Revert_fallback_NoFallback(address sender, bytes32 signature, bytes calldata data) public {
        // Given: A selector that does not match a function of the Account.
        bytes4 selector = bytes4(keccak256(abi.encode(signature)));

        // When: sender calls the Account.
        vm.prank(sender);
        (bool success, bytes memory result) = address(account).call(abi.encodePacked(selector, data));

        // Then: It reverts.
        assertFalse(success);
        assertEq(result, abi.encodePacked(AccountErrors.NoFallback.selector));
    }

    function testFuzz_Revert_fallback_NativeToken(address sender, uint256 amount) public {
        // Given: sender has a balance of the native token.
        amount = bound(amount, 1, type(uint256).max);
        vm.deal(sender, amount);

        // When: sender transfers the native token to the Account.
        vm.prank(sender);
        // forge-lint: disable-next-item(arbitrary-send-eth)
        (bool success, bytes memory result) = address(account).call{ value: amount }("");

        // Then: It reverts.
        assertFalse(success);
        assertEq(result.length, 0);
    }
}
