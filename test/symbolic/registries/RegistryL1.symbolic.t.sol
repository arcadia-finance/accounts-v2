/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { ICreditor } from "../../../src/interfaces/ICreditor.sol";
import { Registry_Symbolic_Test } from "./Registry.symbolic.t.sol";
import { RegistryErrors } from "../../../src/libraries/Errors.sol";
import { RegistryL1 } from "../../../src/registries/RegistryL1.sol";
import { RegistryL1Extension } from "../../utils/extensions/RegistryL1Extension.sol";

/**
 * @notice Symbolic tests for the contract "RegistryL1".
 */
contract RegistryL1_Symbolic_Test is Registry_Symbolic_Test {
    /* //////////////////////////////////////////////////////////////
                                  SETUP
    ////////////////////////////////////////////////////////////// */

    function setUp() public override {
        Registry_Symbolic_Test.setUp();
        registry = address(new RegistryL1Extension(address(this), FACTORY));
    }

    /* //////////////////////////////////////////////////////////////
                              HELPER FUNCTIONS
    ////////////////////////////////////////////////////////////// */

    function mappingsSlot() internal pure override returns (uint256) {
        return 3;
    }

    function maxRecursiveCallsOffset() internal pure override returns (uint256) {
        return 128;
    }

    // forge-lint: disable-next-item(empty-block)
    function setSequencerUp(SequencerAnswer memory answer, address creditor) internal override { }

    /* //////////////////////////////////////////////////////////////
                                  TESTS
    ////////////////////////////////////////////////////////////// */

    function prove_constructor_SetsTheOwnerAndTheFactory(address owner, address factory) public {
        // Given: Any owner and factory.
        // When: Deploying the registry.
        RegistryL1Extension deployed = new RegistryL1Extension(owner, factory);

        // Then: It has them.
        assertEq(deployed.owner(), owner);
        assertEq(deployed.FACTORY(), factory);
    }

    function prove_riskParams_setRiskParameters_StoreAndReadTheParametersOfTheRiskManager(
        address caller,
        address riskManager,
        uint128 minUsdValue,
        uint64 maxRecursiveCalls,
        uint192 oldWord,
        bytes32 otherSlot,
        bytes32 otherWord
    ) public {
        // Given: Any risk manager and any risk parameters of the creditor.
        bytes32 slot = riskParamsSlot(CREDITOR);
        vm.assume(otherSlot != slot);
        vm.store(registry, otherSlot, otherWord);
        vm.store(registry, slot, bytes32(uint256(oldWord)));
        vm.mockCall(CREDITOR, abi.encodeCall(ICreditor.riskManager, ()), abi.encode(riskManager));

        // When: The caller sets the risk parameters.
        vm.prank(caller);
        (bool success, bytes memory result) =
            registry.call(abi.encodeCall(RegistryL1.setRiskParameters, (CREDITOR, minUsdValue, maxRecursiveCalls)));

        // Then: Only the risk manager can.
        assertEq(success, caller == riskManager);
        if (!success) assertEq(result, abi.encodeWithSelector(RegistryErrors.Unauthorized.selector));

        // And: Each parameter is read back, and no other slot changes.
        (uint256 storedMinUsdValue, uint256 storedMaxRecursiveCalls) = RegistryL1(registry).riskParams(CREDITOR);
        assertEq(storedMinUsdValue, success ? minUsdValue : oldWord % 2 ** 128);
        assertEq(storedMaxRecursiveCalls, success ? maxRecursiveCalls : oldWord >> 128);
        assertEq(vm.load(registry, otherSlot), otherWord);
    }
}
