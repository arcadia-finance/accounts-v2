/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { Proxy_Fuzz_Test } from "./_Proxy.fuzz.t.sol";
import { stdError } from "../../../lib/forge-std/src/StdError.sol";

/**
 * @notice Fuzz tests for the functions "receive" and "fallback" of contract "Proxy".
 */
contract Fallback_Proxy_Fuzz_Test is Proxy_Fuzz_Test {
    /* ///////////////////////////////////////////////////////////////
                              SETUP
    /////////////////////////////////////////////////////////////// */

    function setUp() public override {
        Proxy_Fuzz_Test.setUp();
    }

    /*//////////////////////////////////////////////////////////////
                              TESTS
    //////////////////////////////////////////////////////////////*/
    function testFuzz_Revert_fallback(address sender, address to, uint256 amount) public {
        // Given: The implementation reverts.
        amount = bound(amount, 1, type(uint256).max);

        // When: sender calls the Proxy.
        // Then: It reverts with the reason of the implementation.
        vm.prank(sender);
        vm.expectRevert(stdError.arithmeticError);
        proxy.transfer(to, amount);
    }

    function testFuzz_Success_fallback(address sender, address spender, uint256 amount) public {
        // When: sender calls the Proxy.
        vm.prank(sender);
        bool success = proxy.approve(spender, amount);

        // Then: The answer of the implementation is returned.
        assertTrue(success);

        // And: Only the state of the Proxy changes, with sender as caller.
        assertEq(proxy.allowance(sender, spender), amount);
        assertEq(implementation.allowance(sender, spender), 0);
    }

    function testFuzz_Success_receive(address sender, uint256 value) public {
        // Given: sender has a balance of the native token.
        vm.deal(sender, value);

        // When: sender transfers the native token to the Proxy.
        vm.prank(sender);
        (bool success,) = address(proxy).call{ value: value }("");

        // Then: The implementation runs with the value, in the context of the Proxy.
        assertTrue(success);
        assertEq(proxy.balanceOf(sender), value);
        assertEq(address(proxy).balance, value);
        assertEq(address(implementation).balance, 0);
    }
}
