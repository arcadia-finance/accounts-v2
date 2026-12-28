/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { AccountErrors } from "../../../src/libraries/Errors.sol";
import { AccountPlaceholder } from "../../../src/accounts/AccountPlaceholder.sol";
import { AccountSpot_Symbolic_Test } from "./AccountSpot.symbolic.t.sol";
import { IAccount } from "../../../src/interfaces/IAccount.sol";
import { Proxy } from "../../../src/Proxy.sol";

/**
 * @notice Symbolic tests for the contract "AccountPlaceholder".
 */
contract AccountPlaceholder_Symbolic_Test is AccountSpot_Symbolic_Test {
    /* //////////////////////////////////////////////////////////////
                                  SETUP
    ////////////////////////////////////////////////////////////// */

    function setUp() public override {
        super.setUp();
        version = 4;
        implementation = address(new AccountPlaceholder(factory, accountsGuard, version));
        account = address(new Proxy(implementation));
    }

    /* //////////////////////////////////////////////////////////////
                                  TESTS
    ////////////////////////////////////////////////////////////// */

    function prove_constructor_SetsTheFactoryTheGuardAndTheVersion(address[2] memory addresses, uint256 version)
        public
    {
        // Given: Any factory, guard and version.
        // When: Deploying the account.
        AccountPlaceholder deployed;
        try new AccountPlaceholder(addresses[0], addresses[1], version) returns (AccountPlaceholder deployed_) {
            deployed = deployed_;
        } catch { }

        // Then: They are set, and the deployer owns the account.
        assertTrue(address(deployed) != address(0));
        assertEq(deployed.FACTORY(), addresses[0]);
        assertEq(address(deployed.ACCOUNTS_GUARD()), addresses[1]);
        assertEq(deployed.ACCOUNT_VERSION(), version);
        assertEq(deployed.owner(), address(this));
        assertEq(deployed.COOL_DOWN_PERIOD(), 300);
    }

    function prove_upgradeAccount_RevertsForANewPlaceholder(State memory state, address newRegistry, bytes32 data)
        public
    {
        // Given: Any state, and a guard that does not revert.
        setState(state);
        Revert memory answer;
        addAnswer(answer, "");

        // When: The factory upgrades the account to a placeholder.
        (bool success, bytes memory result) = callAccount(
            factory, abi.encodeCall(IAccount.upgradeAccount, (implementation, newRegistry, 4, abi.encodePacked(data)))
        );

        // Then: It reverts.
        assertFalse(success);
        assertEq(result, abi.encodeWithSelector(AccountErrors.InvalidUpgrade.selector));
    }

    function prove_upgradeHook_AlwaysReverts(
        State memory state,
        address[3] memory addresses,
        uint256 oldVersion,
        bytes32 data
    ) public {
        // Given: Any state.
        setState(state);

        // When: Any caller calls the hook.
        (bool success, bytes memory result) = callAccount(
            addresses[0],
            abi.encodeCall(IAccount.upgradeHook, (addresses[1], addresses[2], oldVersion, abi.encodePacked(data)))
        );

        // Then: It reverts.
        assertFalse(success);
        assertEq(result, abi.encodeWithSelector(AccountErrors.InvalidUpgrade.selector));
    }
}
