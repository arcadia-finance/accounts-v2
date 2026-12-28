/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { Proxy } from "../../../src/Proxy.sol";
import { Proxy_Fuzz_Test } from "./_Proxy.fuzz.t.sol";

/**
 * @notice Fuzz tests for the constructor of contract "Proxy".
 */
contract Constructor_Proxy_Fuzz_Test is Proxy_Fuzz_Test {
    /* ///////////////////////////////////////////////////////////////
                              SETUP
    /////////////////////////////////////////////////////////////// */

    function setUp() public override {
        Proxy_Fuzz_Test.setUp();
    }

    /*//////////////////////////////////////////////////////////////
                              TESTS
    //////////////////////////////////////////////////////////////*/
    function testFuzz_Success_deployment(address implementation_, uint128 value) public {
        // Given: The deployer has a balance of the native token.
        vm.deal(address(this), value);

        // When: A Proxy is deployed.
        // Then: The correct event is emitted.
        vm.expectEmit();
        emit Proxy.Upgraded(implementation_);
        Proxy proxy_ = new Proxy{ value: value }(implementation_);

        // And: The implementation is stored in the slot of ERC-1967.
        bytes32 slot = bytes32(uint256(keccak256("eip1967.proxy.implementation")) - 1);
        assertEq(vm.load(address(proxy_), slot), bytes32(uint256(uint160(implementation_))));

        // And: The Proxy holds the native tokens.
        assertEq(address(proxy_).balance, value);
    }
}
