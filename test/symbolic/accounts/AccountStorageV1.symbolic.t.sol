/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { Account_Symbolic_Test } from "./Account.symbolic.t.sol";
import { AccountPlaceholder } from "../../../src/accounts/AccountPlaceholder.sol";
import { AccountStorageV1 } from "../../../src/accounts/AccountStorageV1.sol";
import { AccountV4 } from "../../../src/accounts/AccountV4.sol";
import { AccountV5 } from "../../../src/accounts/AccountV5.sol";

/**
 * @notice Common logic of the symbolic tests for the contract "AccountStorageV1".
 */
abstract contract AccountStorageV1_Symbolic_Test is Account_Symbolic_Test {
    /* //////////////////////////////////////////////////////////////
                                  TESTS
    ////////////////////////////////////////////////////////////// */

    function prove_getters_ReadTheirWords(
        State memory state,
        address[4] memory keys,
        uint256 id,
        uint256[2] memory balances,
        bool isAssetManager
    ) public {
        // Given: Any state.
        setState(state);
        vm.store(account, erc20BalanceSlot(keys[0]), bytes32(balances[0]));
        vm.store(account, erc1155BalanceSlot(keys[0], id), bytes32(balances[1]));
        vm.store(account, keccak256(abi.encode(keys[1], 12)), toWord(keys[2]));
        vm.store(account, isAssetManagerSlot(keys[1], keys[3]), toWord(isAssetManager));

        // When: Reading it.
        // Then: Every value is its own part of its own word.
        AccountStorageV1 account_ = AccountStorageV1(account);
        assertEq(account_.inAuction(), state.inAuction);
        assertEq(account_.lastActionTimestamp(), state.lastActionTimestamp);
        assertEq(account_.liquidator(), state.liquidator);
        assertEq(account_.minimumMargin(), state.minimumMargin);
        assertEq(account_.registry(), state.registry);
        assertEq(account_.owner(), state.owner);
        assertEq(account_.creditor(), state.creditor);
        assertEq(account_.numeraire(), state.numeraire);
        assertEq(account_.erc20Balances(keys[0]), balances[0]);
        assertEq(account_.erc1155Balances(keys[0], id), balances[1]);
        assertEq(account_.approvedCreditor(keys[1]), keys[2]);
        assertEq(account_.isAssetManager(keys[1], keys[3]), isAssetManager);
    }
}

/**
 * @notice Symbolic tests for the storage of the contract "AccountPlaceholder".
 */
contract AccountPlaceholder_AccountStorageV1_Symbolic_Test is AccountStorageV1_Symbolic_Test {
    /* //////////////////////////////////////////////////////////////
                                  SETUP
    ////////////////////////////////////////////////////////////// */

    function setUp() public override {
        super.setUp();
        account = address(new AccountPlaceholder(factory, accountsGuard, 4));
    }
}

/**
 * @notice Symbolic tests for the storage of the contract "AccountV4".
 */
contract AccountV4_AccountStorageV1_Symbolic_Test is AccountStorageV1_Symbolic_Test {
    /* //////////////////////////////////////////////////////////////
                                  SETUP
    ////////////////////////////////////////////////////////////// */

    function setUp() public override {
        super.setUp();
        account = address(new AccountV4(factory, accountsGuard, address(0)));
    }
}

/**
 * @notice Symbolic tests for the storage of the contract "AccountV5".
 */
contract AccountV5_AccountStorageV1_Symbolic_Test is AccountStorageV1_Symbolic_Test {
    /* //////////////////////////////////////////////////////////////
                                  SETUP
    ////////////////////////////////////////////////////////////// */

    function setUp() public override {
        super.setUp();
        account = address(new AccountV5(factory, accountsGuard, address(0)));
    }
}
