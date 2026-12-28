/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { ChainlinkOMExtension } from "../../utils/extensions/ChainlinkOMExtension.sol";
import { ChainlinkOM_Symbolic_Test } from "./ChainlinkOM.symbolic.t.sol";
import { Owned } from "../../../lib/solmate/src/auth/Owned.sol";
import { RedStonePushOMHarness } from "./RedStonePushOMHarness.sol";
import { Vm } from "../../../lib/forge-std/src/Vm.sol";

/**
 * @notice Symbolic tests for the contract "RedStonePushOM".
 */
contract RedStonePushOM_Symbolic_Test is ChainlinkOM_Symbolic_Test {
    /* //////////////////////////////////////////////////////////////
                                  SETUP
    ////////////////////////////////////////////////////////////// */

    function setUp() public override {
        chainlinkOM = ChainlinkOMExtension(address(new RedStonePushOMHarness(address(this), REGISTRY)));
    }

    /* //////////////////////////////////////////////////////////////
                                  TESTS
    ////////////////////////////////////////////////////////////// */

    function prove_constructor_OfRedStonePushOM_SetsTheOwnerAndTheRegistry(address owner, address registry) public {
        // Given: Any owner and registry.
        // When: Deploying the oracle module.
        RedStonePushOMHarness deployed = new RedStonePushOMHarness(owner, registry);

        // Then: It has them.
        assertEq(deployed.owner(), owner);
        assertEq(deployed.REGISTRY(), registry);
    }

    function prove_transferOwnership_OnlyTheOwnerPassesTheOwnership(
        address caller,
        address owner,
        address newOwner,
        bytes32 otherSlot,
        bytes32 otherWord
    ) public {
        // Given: Any owner, and any word in any other slot.
        vm.assume(otherSlot != 0);
        vm.store(address(chainlinkOM), otherSlot, otherWord);
        vm.store(address(chainlinkOM), 0, toWord(owner));

        // When: The caller transfers the ownership.
        vm.recordLogs();
        vm.prank(caller);
        (bool success, bytes memory result) =
            address(chainlinkOM).call(abi.encodeCall(Owned.transferOwnership, (newOwner)));

        // Then: It reverts unless the owner calls.
        assertEq(success, caller == owner);
        if (!success) assertEq(result, toError("UNAUTHORIZED"));

        // And: Only the owner is replaced.
        assertEq(chainlinkOM.owner(), success ? newOwner : owner);
        assertEq(vm.load(address(chainlinkOM), otherSlot), otherWord);

        // And: The new owner is emitted.
        Vm.Log[] memory logs = vm.getRecordedLogs();
        assertEq(logs.length, success ? 1 : 0);
        if (!success) return;
        assertEq(logs[0].emitter, address(chainlinkOM));
        assertEq(logs[0].topics[0], Owned.OwnershipTransferred.selector);
        assertEq(logs[0].topics[1], toWord(caller));
        assertEq(logs[0].topics[2], toWord(newOwner));
    }
}
