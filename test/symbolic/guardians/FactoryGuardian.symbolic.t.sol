/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { BaseGuardian } from "../../../src/guardians/BaseGuardian.sol";
import { FactoryGuardian } from "../../../src/guardians/FactoryGuardian.sol";
import { FactoryGuardianExtension } from "../../utils/extensions/FactoryGuardianExtension.sol";
import { GuardianErrors } from "../../../src/libraries/Errors.sol";
import { Symbolic_Test } from "../Symbolic.t.sol";

/**
 * @notice Symbolic tests for the abstract contract "FactoryGuardian".
 */
contract FactoryGuardian_Symbolic_Test is Symbolic_Test {
    /* //////////////////////////////////////////////////////////////
                             TEST CONTRACTS
    ////////////////////////////////////////////////////////////// */

    FactoryGuardianExtension internal factoryGuardian;

    /* //////////////////////////////////////////////////////////////
                                  SETUP
    ////////////////////////////////////////////////////////////// */

    function setUp() public {
        factoryGuardian = new FactoryGuardianExtension(address(this));
    }

    /* //////////////////////////////////////////////////////////////
                              HELPER FUNCTIONS
    ////////////////////////////////////////////////////////////// */

    function setFactoryGuardian(address owner, address guardian, bool createPaused, uint96 pauseTimestamp) internal {
        // Stages any owner, guardian and flag.
        factoryGuardian.changeGuardian(guardian);
        factoryGuardian.setFlags(createPaused);
        vm.store(address(factoryGuardian), 0, bytes32(uint256(pauseTimestamp) << 160 | uint160(owner)));
    }

    /* //////////////////////////////////////////////////////////////
                                  TESTS
    ////////////////////////////////////////////////////////////// */

    function prove_constructor_SetsTheOwnerWithoutAGuardianOrAPause(address owner) public {
        // Given: Any owner.
        // When: Deploying the contract.
        FactoryGuardianExtension deployed = new FactoryGuardianExtension(owner);

        // Then: It has the owner, no guardian and no pause.
        assertEq(deployed.owner(), owner);
        assertEq(deployed.guardian(), address(0));
        assertFalse(deployed.createPaused());
    }

    function prove_pause_PausesForTheGuardianAtAnyTime(
        address caller,
        address owner,
        address guardian,
        bool createPaused,
        uint96 pauseTimestamp,
        uint256 timestamp
    ) public {
        // Given: Any state and time.
        setFactoryGuardian(owner, guardian, createPaused, pauseTimestamp);
        vm.warp(timestamp);

        // When: The caller pauses.
        vm.prank(caller);
        (bool success, bytes memory result) = address(factoryGuardian).call(abi.encodeCall(BaseGuardian.pause, ()));

        // Then: Only the guardian can.
        assertEq(success, caller == guardian);
        if (!success) assertEq(result, abi.encodeWithSelector(GuardianErrors.OnlyGuardian.selector));

        // And: Only the flag is set.
        assertEq(factoryGuardian.createPaused(), success || createPaused);
        assertEq(factoryGuardian.owner(), owner);
        assertEq(factoryGuardian.guardian(), guardian);
        assertEq(factoryGuardian.pauseTimestamp(), pauseTimestamp);
    }

    function prove_unpause_WithFlag_ClearsButNeverSetsTheFlagForTheOwner(
        address caller,
        address owner,
        address guardian,
        bool createPaused,
        uint96 pauseTimestamp,
        bool newCreatePaused
    ) public {
        // Given: Any state.
        setFactoryGuardian(owner, guardian, createPaused, pauseTimestamp);

        // When: The caller unpauses.
        vm.prank(caller);
        (bool success, bytes memory result) =
            address(factoryGuardian).call(abi.encodeWithSignature("unpause(bool)", newCreatePaused));

        // Then: Only the owner can.
        assertEq(success, caller == owner);
        if (!success) assertEq(result, toError("UNAUTHORIZED"));

        // And: The flag stays set only when it was set and the owner asks it to stay.
        assertEq(factoryGuardian.createPaused(), createPaused && (!success || newCreatePaused));
        assertEq(factoryGuardian.owner(), owner);
        assertEq(factoryGuardian.guardian(), guardian);
        assertEq(factoryGuardian.pauseTimestamp(), pauseTimestamp);
    }

    function prove_unpause_AlwaysReverts(
        address caller,
        address owner,
        address guardian,
        bool createPaused,
        uint96 pauseTimestamp
    ) public {
        // Given: Any state.
        setFactoryGuardian(owner, guardian, createPaused, pauseTimestamp);

        // When: Any caller unpauses without a flag.
        vm.prank(caller);
        (bool success, bytes memory result) = address(factoryGuardian).call(abi.encodeWithSignature("unpause()"));

        // Then: It reverts.
        assertFalse(success);
        assertEq(result, abi.encodeWithSelector(FactoryGuardian.FunctionNotImplemented.selector));
    }
}
