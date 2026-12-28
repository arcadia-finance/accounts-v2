/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { CalleeMock } from "./CalleeMock.sol";
import { CreateProxyLib } from "../../../src/libraries/CreateProxyLib.sol";
import { ExternalCalls_Symbolic_Test } from "./ExternalCalls.symbolic.t.sol";
import { Proxy } from "../../../src/Proxy.sol";
import { Vm } from "../../../lib/forge-std/src/Vm.sol";

/**
 * @notice Symbolic tests for the contract "Proxy" and the library "CreateProxyLib".
 */
contract Proxy_Symbolic_Test is ExternalCalls_Symbolic_Test {
    /* //////////////////////////////////////////////////////////////
                                CONSTANTS
    ////////////////////////////////////////////////////////////// */

    bytes32 internal constant IMPLEMENTATION_SLOT = bytes32(uint256(keccak256("eip1967.proxy.implementation")) - 1);

    /* //////////////////////////////////////////////////////////////
                             TEST CONTRACTS
    ////////////////////////////////////////////////////////////// */

    address internal implementation;
    Proxy internal proxy;

    /* //////////////////////////////////////////////////////////////
                                  SETUP
    ////////////////////////////////////////////////////////////// */

    function setUp() public override {
        super.setUp();
        implementation = address(new CalleeMock(address(calls)));
        proxy = new Proxy(implementation);
    }

    /* //////////////////////////////////////////////////////////////
                              HELPER FUNCTIONS
    ////////////////////////////////////////////////////////////// */

    function assertForwards(
        address proxy_,
        uint256 value,
        bytes32[4] memory words,
        Revert memory answer,
        bytes32 result
    ) internal {
        uint8[4] memory lengths = [0, 4, 36, 100];
        for (uint256 i; i < 4; ++i) {
            uint256 length = lengths[i];
            bytes memory data = abi.encodePacked(words);
            assembly ("memory-safe") {
                mstore(data, length)
            }
            addAnswer(answer, abi.encode(result, value));

            vm.deal(address(this), value);
            (bool success, bytes memory returned) = proxy_.call{ value: value }(data);

            assertEq(success, !answer.reverts);
            if (success) {
                assertEq(keccak256(returned), keccak256(abi.encode(result, value)));
                assertEq(calls.callsLength(), i + 1);
                assertCall(i, proxy_, value, data);
            } else {
                assertEq(keccak256(returned), keccak256(abi.encode(answer.reason)));
                return;
            }
        }
    }

    function assertUpgraded(address implementation_) internal view returns (address emitter) {
        Vm.Log[] memory logs = vm.getRecordedLogs();
        assertEq(logs.length, 1);
        assertEq(logs[0].topics.length, 2);
        assertEq(logs[0].topics[0], Proxy.Upgraded.selector);
        assertEq(logs[0].topics[1], toWord(implementation_));
        emitter = logs[0].emitter;
    }

    /* //////////////////////////////////////////////////////////////
                                  TESTS
    ////////////////////////////////////////////////////////////// */

    function prove_constructor_StoresTheImplementation(address implementation_) public {
        // Given: Any implementation.
        // When: Deploying a proxy.
        vm.recordLogs();
        address deployed;
        try new Proxy(implementation_) returns (Proxy proxy_) {
            deployed = address(proxy_);
        } catch { }

        // Then: It is stored in the ERC-1967 slot.
        assertTrue(deployed != address(0));
        assertEq(vm.load(deployed, IMPLEMENTATION_SLOT), toWord(implementation_));
        assertEq(assertUpgraded(implementation_), deployed);
    }

    function prove_receive_fallback_ForwardTheCallAndItsAnswer(
        uint128 value,
        bytes32[4] memory words,
        Revert memory answer,
        bytes32 result
    ) public {
        // Given: A proxy of an implementation that gives any answer.
        // When: Calling it with any value and calldata.
        // Then: The implementation runs in its context, and the answer is returned.
        assertForwards(address(proxy), value, words, answer, result);
    }

    function prove_createProxy_DeploysAProxyThatStoresTheImplementationAtTheComputedAddress(
        uint256 salt,
        address implementation_
    ) public {
        // Given: Any salt and implementation.
        address expected = CreateProxyLib.getProxyAddress(salt, implementation_);

        // When: Creating the proxy.
        vm.recordLogs();
        address created = CreateProxyLib.createProxy(salt, implementation_);

        // Then: It has the computed address, and the implementation is in the ERC-1967 slot.
        assertEq(created, expected);
        assertEq(created.balance, 0);
        assertEq(vm.load(created, IMPLEMENTATION_SLOT), toWord(implementation_));
        assertUpgraded(implementation_);
    }

    function prove_createProxy_DeploysAProxyThatForwardsTheCallAndItsAnswer(
        uint128 value,
        bytes32[4] memory words,
        Revert memory answer,
        bytes32 result
    ) public {
        // Given: A created proxy of an implementation that gives any answer.
        vm.recordLogs();
        address created = CreateProxyLib.createProxy(0, implementation);
        assertEq(assertUpgraded(implementation), created);

        // When: Calling it with any value and calldata.
        // Then: The implementation runs in its context, and the answer is returned.
        assertForwards(created, value, words, answer, result);
    }
}
