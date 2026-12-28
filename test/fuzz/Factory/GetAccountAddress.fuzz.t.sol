/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { Factory_Fuzz_Test } from "./_Factory.fuzz.t.sol";

/**
 * @notice Fuzz tests for the function "getAccountAddress" of contract "Factory".
 */
contract GetAccountAddress_Factory_Fuzz_Test is Factory_Fuzz_Test {
    /* ///////////////////////////////////////////////////////////////
                              SETUP
    /////////////////////////////////////////////////////////////// */

    function setUp() public override {
        Factory_Fuzz_Test.setUp();
    }

    /*//////////////////////////////////////////////////////////////
                              TESTS
    //////////////////////////////////////////////////////////////*/
    function testFuzz_Success_getAccountAddress_LatestVersion(address sender, uint32 salt) public {
        // Given: No Account is deployed with the same salt.
        salt = uint32(bound(salt, 1, type(uint32).max));
        vm.assume(sender != address(0));

        // When: The address of an Account with version zero is queried.
        address expectedAccount = factory.getAccountAddress(sender, salt, 0);

        // Then: It is the address of the created Account with the latest version.
        assertEq(factory.getAccountAddress(sender, salt, factory.latestAccountVersion()), expectedAccount);
        vm.broadcast(sender);
        assertEq(factory.createAccount(salt, 0, address(0)), expectedAccount);
    }
}
