/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { ReentrancyGuardHarness } from "./ReentrancyGuardHarness.sol";
import { Symbolic_Test } from "../Symbolic.t.sol";

/**
 * @notice Symbolic tests for the modifier "nonReentrant" of the contract "ReentrancyGuard".
 */
contract ReentrancyGuard_Symbolic_Test is Symbolic_Test {
    /* //////////////////////////////////////////////////////////////
                                CONSTANTS
    ////////////////////////////////////////////////////////////// */

    bytes32 internal constant LOCKED_SLOT = 0;

    /* //////////////////////////////////////////////////////////////
                             TEST CONTRACTS
    ////////////////////////////////////////////////////////////// */

    ReentrancyGuardHarness internal guard;

    /* //////////////////////////////////////////////////////////////
                                  SETUP
    ////////////////////////////////////////////////////////////// */

    function setUp() public {
        guard = new ReentrancyGuardHarness();
    }

    /* //////////////////////////////////////////////////////////////
                              HELPER FUNCTIONS
    ////////////////////////////////////////////////////////////// */

    function enterAgain(bool reverts, bytes32 word) external returns (bytes memory seen) {
        // Stages a body that enters again, and returns or reverts with the lock, the answer and any word.
        (bool success, bytes memory result) =
            address(guard).call(abi.encodeCall(ReentrancyGuardHarness.callTarget, (address(0), "")));
        seen = abi.encode(vm.load(address(guard), LOCKED_SLOT), success, result, word);
        if (!reverts) return seen;
        assembly ("memory-safe") {
            revert(add(seen, 32), mload(seen))
        }
    }

    /* //////////////////////////////////////////////////////////////
                                  TESTS
    ////////////////////////////////////////////////////////////// */

    function prove_nonReentrant_RevertsUnlessTheLockIsOneAndLocksTheBody(bytes32 locked, bool reverts, bytes32 word)
        public
    {
        // Given: Any lock, and a body that enters again and returns or reverts with any word.
        vm.store(address(guard), LOCKED_SLOT, locked);
        bytes memory data = abi.encodeCall(this.enterAgain, (reverts, word));

        // When: A function with the modifier is called.
        (bool success, bytes memory result) =
            address(guard).call(abi.encodeCall(ReentrancyGuardHarness.callTarget, (address(this), data)));

        // Then: It reverts unless the lock is one, and else returns or reverts as its body.
        bool isOpen = locked == bytes32(uint256(1));
        assertEq(success, isOpen && !reverts);

        // And: The lock is two during the body, where a second entry reverts.
        bytes memory seen = abi.encode(uint256(2), false, toError("REENTRANCY"), word);
        if (!isOpen) assertEq(result, toError("REENTRANCY"));
        else assertEq(result, reverts ? seen : abi.encode(abi.encode(seen)));

        // And: The lock is the one from before.
        assertEq(vm.load(address(guard), LOCKED_SLOT), locked);
    }
}
