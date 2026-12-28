/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { Account_Symbolic_Test } from "./Account.symbolic.t.sol";
import { AccountErrors } from "../../../src/libraries/Errors.sol";
import { AccountV5 } from "../../../src/accounts/AccountV5.sol";
import { ActionData } from "../../../src/interfaces/IActionBase.sol";
import { AssetValueAndRiskFactors } from "../../../src/libraries/AssetValuationLib.sol";
import { CalleeMock } from "./CalleeMock.sol";
import { IAccount } from "../../../src/interfaces/IAccount.sol";
import { ICreditor } from "../../../src/interfaces/ICreditor.sol";
import { IFactory } from "../../../src/interfaces/IFactory.sol";
import { IRegistry } from "../../../src/interfaces/IRegistry.sol";
import { Proxy } from "../../../src/Proxy.sol";
import { stdError } from "../../../lib/forge-std/src/StdError.sol";
import { Vm } from "../../../lib/forge-std/src/Vm.sol";

/**
 * @notice Symbolic tests for the ownership, the margin and the liquidation of the contract "AccountV5".
 */
/// forge-config: default.symbolic.max_depth = 100000
contract AccountV5_Symbolic_Test is Account_Symbolic_Test {
    /* //////////////////////////////////////////////////////////////
                                 STRUCTS
    ////////////////////////////////////////////////////////////// */

    struct MarginAccount {
        bool success;
        address numeraire;
        address liquidator;
        uint256 minimumMargin;
        bool inRegistry;
    }

    struct Opening {
        address caller;
        bool isOwner;
        bool withCreditor;
        uint256 index;
    }

    struct Liquidation {
        address caller;
        address initiator;
        bool isLiquidator;
        bool withCreditor;
        uint128[2] assetValues;
        uint16[2] liquidationFactors;
        uint256 openPosition;
        Revert[4] answers;
    }

    struct MarginRevert {
        Revert lock;
        Revert unLock;
        Revert processWithdrawal;
        Revert processDeposit;
        Revert inRegistry;
        Revert openMarginAccount;
        Revert closeMarginAccount;
    }

    /* //////////////////////////////////////////////////////////////
                             TEST CONTRACTS
    ////////////////////////////////////////////////////////////// */

    address internal implementation;
    address internal newCreditor;
    address internal newImplementation;
    address internal newRegistry;

    /* //////////////////////////////////////////////////////////////
                                  SETUP
    ////////////////////////////////////////////////////////////// */

    function setUp() public override {
        super.setUp();
        newCreditor = address(new CalleeMock(address(calls)));
        newImplementation = address(new CalleeMock(address(calls)));
        newRegistry = address(new CalleeMock(address(calls)));
        implementation = address(new AccountV5(factory, accountsGuard, address(0)));
        account = address(new Proxy(implementation));
    }

    /* //////////////////////////////////////////////////////////////
                              HELPER FUNCTIONS
    ////////////////////////////////////////////////////////////// */

    function setCreditor(State memory state, bool withCreditor) internal view {
        // Stages the registry, and the creditor or none.
        state.registry = registry;
        if (withCreditor) state.creditor = creditor;
        else state.creditor = address(0);
    }

    function addMarginAccount(MarginAccount memory opened, MarginRevert memory reverts, uint256 callsLength) internal {
        // Stages the answers of a creditor that opens a margin account, and of the registry.
        addAnswer(
            reverts.openMarginAccount,
            abi.encode(opened.success, opened.numeraire, opened.liquidator, opened.minimumMargin)
        );
        addViewAnswer(
            registry,
            abi.encodeCall(IRegistry.inRegistry, (opened.numeraire)),
            callsLength,
            reverts.inRegistry,
            abi.encode(opened.inRegistry)
        );
    }

    function setMargin(
        State memory state,
        Assets memory assets,
        uint256 openPosition,
        uint256 collateralValue,
        uint256 liquidationValue
    ) internal {
        // Stages the open position at the creditor, and the values at the registry.
        (address[] memory addresses, uint256[] memory ids, uint256[] memory amounts) = toArrays(assets);
        Revert memory answer;
        addViewAnswer(
            creditor, abi.encodeCall(ICreditor.getOpenPosition, (account)), 0, answer, abi.encode(openPosition)
        );
        addViewAnswer(
            registry,
            abi.encodeCall(IRegistry.getCollateralValue, (state.numeraire, state.creditor, addresses, ids, amounts)),
            0,
            answer,
            abi.encode(collateralValue)
        );
        addViewAnswer(
            registry,
            abi.encodeCall(IRegistry.getLiquidationValue, (state.numeraire, state.creditor, addresses, ids, amounts)),
            0,
            answer,
            abi.encode(liquidationValue)
        );
    }

    function toRevert(State memory state, MarginAccount memory opened, MarginRevert memory reverts)
        internal
        pure
        returns (bytes memory)
    {
        if (reverts.openMarginAccount.reverts) return abi.encode(reverts.openMarginAccount.reason);
        if (!opened.success) return abi.encodeWithSelector(AccountErrors.InvalidAccountVersion.selector);
        if (opened.numeraire == state.numeraire) return "";
        if (reverts.inRegistry.reverts) return abi.encode(reverts.inRegistry.reason);
        if (!opened.inRegistry) return abi.encodeWithSelector(AccountErrors.NumeraireNotFound.selector);
        return "";
    }

    function assertMarginAccount(State memory state, MarginAccount memory opened, address creditor_) internal view {
        Vm.Log[] memory logs = vm.getRecordedLogs();
        uint256 length = 1;
        if (opened.numeraire != state.numeraire) {
            assertLog(logs[0], account, AccountV5.NumeraireSet.selector, opened.numeraire, "");
            length = 2;
        }
        assertEq(logs.length, length);
        assertLog(logs[length - 1], account, AccountV5.MarginAccountChanged.selector, creditor_, opened.liquidator, "");
        state.creditor = creditor_;
        state.numeraire = opened.numeraire;
        state.liquidator = opened.liquidator;
        state.minimumMargin = uint96(opened.minimumMargin);
    }

    /* //////////////////////////////////////////////////////////////
                                  TESTS
    ////////////////////////////////////////////////////////////// */

    function prove_constructor_SetsTheFactoryTheGuardAndTheDistributor(address[3] memory addresses) public {
        // Given: Any factory, guard and distributor.
        // When: Deploying the account.
        AccountV5 deployed;
        try new AccountV5(addresses[0], addresses[1], addresses[2]) returns (AccountV5 deployed_) {
            deployed = deployed_;
        } catch { }

        // Then: They are set, and the deployer owns the account.
        assertTrue(address(deployed) != address(0));
        assertEq(deployed.FACTORY(), addresses[0]);
        assertEq(address(deployed.ACCOUNTS_GUARD()), addresses[1]);
        assertEq(address(deployed.MERKL_DISTRIBUTOR()), addresses[2]);
        assertEq(deployed.owner(), address(this));
        assertEq(deployed.ACCOUNT_VERSION(), 5);
        assertEq(deployed.ASSET_LIMIT(), 15);
    }

    function prove_initialize_RevertsAtItsFirstFailingCheckAndOpensAMarginAccount(
        State memory state,
        address[2] memory addresses,
        bool[2] memory with,
        MarginAccount memory opened,
        MarginRevert memory reverts
    ) public {
        // Given: Any state, and any answers of the guard, the creditor and the registry.
        setState(state);
        addAnswer(reverts.lock, "");
        if (with[1]) addMarginAccount(opened, reverts, 2);
        addAnswer(reverts.unLock, "");
        address registry_;
        if (with[0]) registry_ = registry;
        address creditor_;
        if (with[1]) creditor_ = creditor;

        // When: Any caller initialises the account, with or without a creditor.
        (bool success, bytes memory result) =
            callAccount(addresses[0], abi.encodeCall(IAccount.initialize, (addresses[1], registry_, creditor_)));

        // Then: It reverts at its first failing check.
        bytes memory expected;
        if (addresses[0] != factory) expected = abi.encodeWithSelector(AccountErrors.OnlyFactory.selector);
        else if (reverts.lock.reverts) expected = abi.encode(reverts.lock.reason);
        else if (!with[0]) expected = abi.encodeWithSelector(AccountErrors.InvalidRegistry.selector);
        else if (with[1]) expected = toRevert(state, opened, reverts);
        if (expected.length == 0 && reverts.unLock.reverts) expected = abi.encode(reverts.unLock.reason);
        assertRevert(success, result, expected);
        if (!success) return;

        // And: Else the owner, the registry and the terms of the creditor are written.
        state.owner = addresses[1];
        state.registry = registry_;
        if (with[1]) {
            assertLocked(true, 3);
            assertCall(1, creditor, 0, abi.encodeCall(ICreditor.openMarginAccount, (5)));
            assertMarginAccount(state, opened, creditor);
        } else {
            assertLocked(true, 2);
            assertEq(vm.getRecordedLogs().length, 0);
        }
        assertState(state);
    }

    function prove_upgradeAccount_RevertsAtItsFirstFailingCheckAndRunsTheNewHook(
        State memory state,
        address caller,
        bool[2] memory with,
        uint256 newVersion,
        bytes32 data,
        MarginAccount memory opened,
        MarginRevert memory reverts,
        Revert memory upgradeHook
    ) public {
        // Given: Any state, the same or another registry, a creditor or none, and any answers.
        setCreditor(state, with[0]);
        setState(state);
        address registry_ = registry;
        if (with[1]) registry_ = newRegistry;
        addAnswer(reverts.lock, "");
        bytes memory call_ = abi.encodeCall(IRegistry.inRegistry, (state.numeraire));
        addViewAnswer(newRegistry, call_, 1, reverts.inRegistry, abi.encode(opened.inRegistry));
        bytes memory result = abi.encode(opened.success, opened.numeraire, opened.liquidator, opened.minimumMargin);
        if (with[0]) addAnswer(reverts.openMarginAccount, result);
        addAnswer(upgradeHook, "");
        addAnswer(reverts.unLock, "");

        // When: Any caller upgrades the account.
        call_ = abi.encodeCall(
            IAccount.upgradeAccount, (newImplementation, registry_, newVersion, abi.encodePacked(data))
        );
        bool success;
        (success, result) = callAccount(caller, call_);

        // Then: It reverts at its first failing check.
        bytes memory expected;
        if (caller != factory) {
            expected = abi.encodeWithSelector(AccountErrors.OnlyFactory.selector);
        } else if (reverts.lock.reverts) {
            expected = abi.encode(reverts.lock.reason);
        } else if (state.inAuction) {
            expected = abi.encodeWithSelector(AccountErrors.AccountInAuction.selector);
        } else if (with[1] && reverts.inRegistry.reverts) {
            expected = abi.encode(reverts.inRegistry.reason);
        } else if (with[1] && !opened.inRegistry) {
            expected = abi.encodeWithSelector(AccountErrors.InvalidRegistry.selector);
        } else if (with[0] && reverts.openMarginAccount.reverts) {
            expected = abi.encode(reverts.openMarginAccount.reason);
        } else if (with[0] && !opened.success) {
            expected = abi.encodeWithSelector(AccountErrors.InvalidAccountVersion.selector);
        } else if (upgradeHook.reverts) {
            expected = abi.encode(upgradeHook.reason);
        } else if (reverts.unLock.reverts) {
            expected = abi.encode(reverts.unLock.reason);
        }
        assertRevert(success, result, expected);
        if (!success) return;

        // And: Else the creditor accepts the new version, and the hook of the new version runs.
        uint256 length = 3;
        if (with[0]) {
            length = 4;
            assertCall(1, creditor, 0, abi.encodeCall(ICreditor.openMarginAccount, (newVersion)));
        }
        assertLocked(false, length);
        call_ = abi.encodeCall(IAccount.upgradeHook, (implementation, registry, 5, abi.encodePacked(data)));
        assertCall(length - 2, account, 0, call_);

        // And: Only the implementation, the registry and the last action are written.
        state.registry = registry_;
        state.lastActionTimestamp = uint32(state.timestamp);
        bytes32[] memory others = new bytes32[](1);
        others[0] = IMPLEMENTATION_SLOT;
        assertState(state, others);
        assertEq(vm.load(account, IMPLEMENTATION_SLOT), toWord(newImplementation));
    }

    function prove_upgradeHook_DoesNothing(
        State memory state,
        address[3] memory addresses,
        uint256 oldVersion,
        bytes32 data
    ) public {
        // Given: Any state.
        setState(state);

        // When: Any caller calls the hook.
        (bool success,) = callAccount(
            addresses[0],
            abi.encodeCall(IAccount.upgradeHook, (addresses[1], addresses[2], oldVersion, abi.encodePacked(data)))
        );

        // Then: Nothing is called or written.
        assertTrue(success);
        assertEq(calls.callsLength(), 0);
        (, bytes32[] memory writes) = vm.accesses(account);
        assertEq(writes.length, 0);
    }

    function prove_transferOwnership_WritesOnlyTheOwnerForTheFactoryAfterTheCoolDown(
        State memory state,
        address caller,
        address newOwner,
        Revert[2] memory answers
    ) public {
        // Given: Any state, and a guard that gives any answer.
        setState(state);
        addAnswer(answers[0], "");
        addAnswer(answers[1], "");

        // When: Any caller transfers the ownership.
        (bool success, bytes memory result) =
            callAccount(caller, abi.encodeCall(IAccount.transferOwnership, (newOwner)));

        // Then: It reverts at its first failing check.
        bytes memory expected;
        if (caller != factory) {
            expected = abi.encodeWithSelector(AccountErrors.OnlyFactory.selector);
        } else if (answers[0].reverts) {
            expected = abi.encode(answers[0].reason);
        } else if (state.inAuction) {
            expected = abi.encodeWithSelector(AccountErrors.AccountInAuction.selector);
        } else if (state.timestamp <= uint256(state.lastActionTimestamp) + 300) {
            expected = abi.encodeWithSelector(AccountErrors.CoolDownPeriodNotPassed.selector);
        } else if (answers[1].reverts) {
            expected = abi.encode(answers[1].reason);
        }
        assertRevert(success, result, expected);
        if (!success) return;

        // And: Else only the owner is written, without a check of the pause.
        assertLocked(false, 2);
        state.owner = newOwner;
        assertState(state);
    }

    function prove_setNumeraire_WritesOnlyTheNumeraireForTheOwnerWithoutACreditor(
        State memory state,
        address caller,
        bool isOwner,
        address numeraire,
        bool inRegistry,
        MarginRevert memory reverts
    ) public {
        // Given: Any state, and any answers of the guard and the registry.
        state.registry = registry;
        caller = setOwner(state, caller, isOwner);
        setState(state);
        addAnswer(reverts.lock, "");
        bytes memory call_ = abi.encodeCall(IRegistry.inRegistry, (numeraire));
        addViewAnswer(registry, call_, 1, reverts.inRegistry, abi.encode(inRegistry));
        addAnswer(reverts.unLock, "");

        // When: Any caller sets the numeraire.
        (bool success, bytes memory result) = callAccount(caller, abi.encodeCall(AccountV5.setNumeraire, (numeraire)));

        // Then: It reverts at its first failing check.
        bytes memory expected;
        if (!isOwner) {
            expected = abi.encodeWithSelector(AccountErrors.OnlyOwner.selector);
        } else if (reverts.lock.reverts) {
            expected = abi.encode(reverts.lock.reason);
        } else if (state.creditor != address(0)) {
            expected = abi.encodeWithSelector(AccountErrors.CreditorAlreadySet.selector);
        } else if (reverts.inRegistry.reverts) {
            expected = abi.encode(reverts.inRegistry.reason);
        } else if (!inRegistry) {
            expected = abi.encodeWithSelector(AccountErrors.NumeraireNotFound.selector);
        } else if (reverts.unLock.reverts) {
            expected = abi.encode(reverts.unLock.reason);
        }
        assertRevert(success, result, expected);
        if (!success) return;

        // And: Else only the numeraire is written and emitted.
        assertLocked(true, 2);
        state.numeraire = numeraire;
        assertState(state);
        Vm.Log[] memory logs = vm.getRecordedLogs();
        assertEq(logs.length, 1);
        assertLog(logs[0], account, AccountV5.NumeraireSet.selector, numeraire, "");
    }

    function prove_openMarginAccount_RevertsAtItsFirstFailingCheckAndMovesTheExposureToTheNewCreditor(
        State memory state,
        Opening memory opening,
        Assets memory assets,
        MarginAccount memory opened,
        MarginRevert memory reverts
    ) public {
        // Given: Any state, one asset of every type, a creditor or none, and any answers.
        vm.assume(opening.index < 3);
        setCreditor(state, opening.withCreditor);
        opening.caller = setOwner(state, opening.caller, opening.isOwner);
        setState(state);
        setAssets(assets);
        uint256 length = 2;
        addAnswer(reverts.lock, "");
        if (opening.withCreditor) addAnswer(reverts.processWithdrawal, abi.encode(new uint256[](3)));
        if (opening.withCreditor) length = 3;
        addAnswer(reverts.processDeposit, "");
        addMarginAccount(opened, reverts, length + 1);
        if (opening.withCreditor) addAnswer(reverts.closeMarginAccount, "");
        addAnswer(reverts.unLock, "");
        address creditor_;
        if (opening.index == 0) creditor_ = newCreditor;
        else if (opening.index == 1) creditor_ = creditor;

        // When: Any caller opens a margin account with a new creditor, the same or none.
        (bool success, bytes memory result) =
            callAccount(opening.caller, abi.encodeCall(AccountV5.openMarginAccount, (creditor_)));

        // Then: It reverts at its first failing check.
        bytes memory expected;
        bool isRevert = true;
        if (!opening.isOwner) {
            expected = abi.encodeWithSelector(AccountErrors.OnlyOwner.selector);
        } else if (reverts.lock.reverts) {
            expected = abi.encode(reverts.lock.reason);
        } else if (state.inAuction) {
            expected = abi.encodeWithSelector(AccountErrors.AccountInAuction.selector);
        } else if (creditor_ == state.creditor) {
            expected = abi.encodeWithSelector(AccountErrors.CreditorAlreadySet.selector);
        } else if (opening.withCreditor && reverts.processWithdrawal.reverts) {
            expected = abi.encode(reverts.processWithdrawal.reason);
        } else if (reverts.processDeposit.reverts) {
            expected = abi.encode(reverts.processDeposit.reason);
        } else if (creditor_ == address(0)) {
            expected = "";
        } else {
            expected = toRevert(state, opened, reverts);
            isRevert = expected.length > 0;
        }
        if (!isRevert && opening.withCreditor && reverts.closeMarginAccount.reverts) {
            expected = abi.encode(reverts.closeMarginAccount.reason);
        } else if (!isRevert && reverts.unLock.reverts) {
            expected = abi.encode(reverts.unLock.reason);
        }
        assertEq(success, !isRevert && expected.length == 0);
        if (!success) {
            assertEq(keccak256(result), keccak256(expected));
            return;
        }

        // And: Else the exposure moves first, and the old margin account is closed last.
        ActionData memory data;
        (data.assets, data.assetIds, data.assetAmounts) = toArrays(assets);
        assertLocked(true, opening.withCreditor ? 6 : 4);
        if (opening.withCreditor) {
            assertCall(
                1,
                registry,
                0,
                abi.encodeCall(
                    IRegistry.batchProcessWithdrawal, (creditor, data.assets, data.assetIds, data.assetAmounts)
                )
            );
            assertCall(4, creditor, 0, abi.encodeCall(ICreditor.closeMarginAccount, (account)));
        }
        assertCall(
            length - 1,
            registry,
            0,
            abi.encodeCall(IRegistry.batchProcessDeposit, (creditor_, data.assets, data.assetIds, data.assetAmounts))
        );
        assertCall(length, creditor_, 0, abi.encodeCall(ICreditor.openMarginAccount, (5)));

        // And: Only the terms of the new creditor and the last action are written.
        assertMarginAccount(state, opened, creditor_);
        state.lastActionTimestamp = uint32(state.timestamp);
        assertState(state);
    }

    function prove_closeMarginAccount_RevertsAtItsFirstFailingCheckAndClearsTheTermsOfTheCreditor(
        State memory state,
        address caller,
        bool isOwner,
        bool withCreditor,
        Assets memory assets,
        MarginRevert memory reverts
    ) public {
        // Given: Any state, one asset of every type, a creditor or none, and any answers.
        setCreditor(state, withCreditor);
        caller = setOwner(state, caller, isOwner);
        setState(state);
        setAssets(assets);
        addAnswer(reverts.lock, "");
        addAnswer(reverts.processWithdrawal, abi.encode(new uint256[](3)));
        addAnswer(reverts.closeMarginAccount, "");
        addAnswer(reverts.unLock, "");

        // When: Any caller closes the margin account.
        (bool success, bytes memory result) = callAccount(caller, abi.encodeCall(AccountV5.closeMarginAccount, ()));

        // Then: It reverts at its first failing check.
        bytes memory expected;
        if (!isOwner) expected = abi.encodeWithSelector(AccountErrors.OnlyOwner.selector);
        else if (reverts.lock.reverts) expected = abi.encode(reverts.lock.reason);
        else if (state.inAuction) expected = abi.encodeWithSelector(AccountErrors.AccountInAuction.selector);
        else if (!withCreditor) expected = abi.encodeWithSelector(AccountErrors.CreditorNotSet.selector);
        else if (reverts.processWithdrawal.reverts) expected = abi.encode(reverts.processWithdrawal.reason);
        else if (reverts.closeMarginAccount.reverts) expected = abi.encode(reverts.closeMarginAccount.reason);
        else if (reverts.unLock.reverts) expected = abi.encode(reverts.unLock.reason);
        assertRevert(success, result, expected);
        if (!success) return;

        // And: Else the exposure is withdrawn, and the creditor closes the margin account.
        assertLocked(false, 4);
        (address[] memory addresses, uint256[] memory ids, uint256[] memory amounts) = toArrays(assets);
        assertCall(
            1, registry, 0, abi.encodeCall(IRegistry.batchProcessWithdrawal, (creditor, addresses, ids, amounts))
        );
        assertCall(2, creditor, 0, abi.encodeCall(ICreditor.closeMarginAccount, (account)));

        // And: Only the creditor, the liquidator and the minimum margin are cleared.
        state.creditor = address(0);
        state.liquidator = address(0);
        state.minimumMargin = 0;
        assertState(state);
        Vm.Log[] memory logs = vm.getRecordedLogs();
        assertEq(logs.length, 1);
        assertLog(logs[0], account, AccountV5.MarginAccountChanged.selector, address(0), address(0), "");
    }

    function prove_setApprovedCreditor_WritesOnlyTheApprovedCreditorOfTheCaller(
        State memory state,
        address[2] memory addresses,
        address oldApproved,
        Revert[2] memory answers
    ) public {
        // Given: Any state and approved creditor, and a guard that gives any answer.
        setState(state);
        bytes32[] memory others = new bytes32[](1);
        others[0] = keccak256(abi.encode(addresses[0], 12));
        vm.store(account, others[0], toWord(oldApproved));
        addAnswer(answers[0], "");
        addAnswer(answers[1], "");

        // When: Any caller approves a creditor.
        (bool success, bytes memory result) =
            callAccount(addresses[0], abi.encodeCall(AccountV5.setApprovedCreditor, (addresses[1])));

        // Then: It reverts only with the guard.
        bytes memory expected;
        if (answers[0].reverts) expected = abi.encode(answers[0].reason);
        else if (answers[1].reverts) expected = abi.encode(answers[1].reason);
        assertRevert(success, result, expected);
        if (!success) return;

        // And: Else only the approved creditor of the caller is written.
        assertLocked(true, 2);
        assertEq(vm.load(account, others[0]), toWord(addresses[1]));
        assertState(state, others);
    }

    function prove_getCollateralValue_getLiquidationValue_getAccountValue_ReturnTheValueOfTheRegistry(
        State memory state,
        Assets memory assets,
        address numeraire,
        uint256[3] memory values,
        Revert[3] memory answers
    ) public {
        // Given: Any state, one asset of every type, and a registry that gives any answer.
        state.registry = registry;
        setState(state);
        setAssets(assets);
        (address[] memory addresses, uint256[] memory ids, uint256[] memory amounts) = toArrays(assets);
        bytes[3] memory registryCalls = [
            abi.encodeCall(IRegistry.getCollateralValue, (state.numeraire, state.creditor, addresses, ids, amounts)),
            abi.encodeCall(IRegistry.getLiquidationValue, (state.numeraire, state.creditor, addresses, ids, amounts)),
            abi.encodeCall(IRegistry.getTotalValue, (numeraire, state.creditor, addresses, ids, amounts))
        ];
        bytes[3] memory accountCalls = [
            abi.encodeCall(AccountV5.getCollateralValue, ()),
            abi.encodeCall(AccountV5.getLiquidationValue, ()),
            abi.encodeCall(AccountV5.getAccountValue, (numeraire))
        ];
        for (uint256 i; i < 3; ++i) {
            addViewAnswer(registry, registryCalls[i], 0, answers[i], abi.encode(values[i]));

            // When: Getting the value of the account.
            (bool success, bytes memory result) = account.staticcall(accountCalls[i]);

            // Then: It is the answer of the registry for all stored assets.
            assertEq(success, !answers[i].reverts);
            assertEq(bytes32(result), success ? bytes32(values[i]) : answers[i].reason);
            assertEq(result.length, 32);
        }
    }

    function prove_getUsedMargin_getFreeMargin_AreTheOpenPositionWithTheMinimumMarginAndTheRest(
        State memory state,
        bool withCreditor,
        Assets memory assets,
        uint256 openPosition,
        uint256 collateralValue
    ) public {
        // Given: Any state, a creditor or none, any open position and collateral value.
        setCreditor(state, withCreditor);
        setState(state);
        setAssets(assets);
        setMargin(state, assets, openPosition, collateralValue, 0);

        // When: Getting the margins.
        (bool success, bytes memory usedMargin) = account.staticcall(abi.encodeCall(AccountV5.getUsedMargin, ()));
        (bool freeSuccess, bytes memory freeMargin) = account.staticcall(abi.encodeCall(AccountV5.getFreeMargin, ()));

        // Then: The used margin is zero without a creditor, else the sum, unless that overflows.
        assertEq(freeSuccess, success);
        if (withCreditor && openPosition > type(uint256).max - state.minimumMargin) {
            assertFalse(success);
            assertEq(usedMargin, stdError.arithmeticError);
            assertEq(freeMargin, stdError.arithmeticError);
            return;
        }
        assertTrue(success);
        uint256 expected;
        if (withCreditor) expected = openPosition + state.minimumMargin;
        assertEq(abi.decode(usedMargin, (uint256)), expected);

        // And: The free margin is what the collateral value exceeds it by.
        if (collateralValue > expected) assertEq(abi.decode(freeMargin, (uint256)), collateralValue - expected);
        else assertEq(abi.decode(freeMargin, (uint256)), 0);
    }

    function prove_isAccountUnhealthy_isAccountLiquidatable_NeedAnOpenPositionAboveTheValue(
        State memory state,
        bool withCreditor,
        Assets memory assets,
        uint256 openPosition,
        uint256 collateralValue,
        uint256 liquidationValue
    ) public {
        // Given: Any state, a creditor or none, any open position and values.
        setCreditor(state, withCreditor);
        setState(state);
        setAssets(assets);
        setMargin(state, assets, openPosition, collateralValue, liquidationValue);

        // When: Checking the health of the account.
        (bool success, bytes memory unhealthy) = account.staticcall(abi.encodeCall(AccountV5.isAccountUnhealthy, ()));
        (bool liquidatableSuccess, bytes memory liquidatable) =
            account.staticcall(abi.encodeCall(AccountV5.isAccountLiquidatable, ()));

        // Then: They revert only when the used margin overflows.
        bool reverts = withCreditor && openPosition > type(uint256).max - state.minimumMargin;
        assertEq(success, !reverts);
        assertEq(liquidatableSuccess, !reverts);
        if (reverts) return;

        // And: They are true exactly for an open position with a value below the used margin.
        bool hasPosition = withCreditor && openPosition > 0;
        assertEq(abi.decode(unhealthy, (bool)), hasPosition && collateralValue < openPosition + state.minimumMargin);
        assertEq(abi.decode(liquidatable, (bool)), hasPosition && liquidationValue < openPosition + state.minimumMargin);
    }

    function prove_startLiquidation_RevertsAtItsFirstFailingCheckAndStartsTheAuction(
        State memory state,
        Assets memory assets,
        Liquidation memory liquidation
    ) public {
        // Given: Any state, one asset of every type, any values, open position and answers.
        setCreditor(state, liquidation.withCreditor);
        if (liquidation.isLiquidator) liquidation.caller = address(this);
        if (liquidation.isLiquidator) state.liquidator = address(this);
        else vm.assume(liquidation.caller != state.liquidator);
        setState(state);
        setAssets(assets);
        AssetValueAndRiskFactors[] memory values = new AssetValueAndRiskFactors[](2);
        for (uint256 i; i < 2; ++i) {
            values[i].assetValue = liquidation.assetValues[i];
            values[i].liquidationFactor = liquidation.liquidationFactors[i];
        }
        ActionData memory data;
        (data.assets, data.assetIds, data.assetAmounts) = toArrays(assets);
        addAnswer(liquidation.answers[0], "");
        bytes memory call_ = abi.encodeCall(
            IRegistry.getValuesInNumeraire,
            (state.numeraire, state.creditor, data.assets, data.assetIds, data.assetAmounts)
        );
        addViewAnswer(registry, call_, 1, liquidation.answers[1], abi.encode(values));
        addAnswer(liquidation.answers[2], abi.encode(liquidation.openPosition));
        addAnswer(liquidation.answers[3], "");

        // When: Any caller starts the liquidation for an initiator.
        (bool success, bytes memory result) =
            callAccount(liquidation.caller, abi.encodeCall(AccountV5.startLiquidation, (liquidation.initiator)));

        // Then: It reverts at its first failing check.
        uint256 liquidationValue = uint256(liquidation.assetValues[0]) * uint256(liquidation.liquidationFactors[0]);
        liquidationValue =
            (liquidationValue + uint256(liquidation.assetValues[1]) * uint256(liquidation.liquidationFactors[1]))
                / 10_000;
        bytes memory expected;
        bool isRevert = true;
        if (!liquidation.isLiquidator) {
            expected = abi.encodeWithSelector(AccountErrors.OnlyLiquidator.selector);
        } else if (liquidation.answers[0].reverts) {
            expected = abi.encode(liquidation.answers[0].reason);
        } else if (liquidation.answers[1].reverts) {
            expected = abi.encode(liquidation.answers[1].reason);
        } else if (!liquidation.withCreditor) {
            expected = "";
        } else if (liquidation.answers[2].reverts) {
            expected = abi.encode(liquidation.answers[2].reason);
        } else if (liquidation.openPosition > type(uint256).max - state.minimumMargin) {
            expected = stdError.arithmeticError;
        } else if (liquidation.openPosition == 0 || liquidationValue >= liquidation.openPosition + state.minimumMargin)
        {
            expected = abi.encodeWithSelector(AccountErrors.AccountNotLiquidatable.selector);
        } else if (liquidation.answers[3].reverts) {
            expected = abi.encode(liquidation.answers[3].reason);
        } else {
            isRevert = false;
        }
        assertEq(success, !isRevert);
        if (!success) {
            assertEq(keccak256(result), keccak256(expected));
            return;
        }

        // And: Else the creditor starts the liquidation, and the assets and terms are returned.
        assertLocked(false, 3);
        call_ = abi.encodeCall(ICreditor.startLiquidation, (liquidation.initiator, uint256(state.minimumMargin)));
        assertCall(1, creditor, 0, call_);
        expected = abi.encode(
            data.assets,
            data.assetIds,
            data.assetAmounts,
            state.creditor,
            state.minimumMargin,
            liquidation.openPosition,
            values
        );
        assertEq(keccak256(result), keccak256(expected));

        // And: Only the auction flag and the last action are written.
        state.inAuction = true;
        state.lastActionTimestamp = uint32(state.timestamp);
        assertState(state);
    }

    function prove_auctionBoughtIn_GivesTheAccountToTheRecipientForTheLiquidator(
        State memory state,
        address[2] memory addresses,
        Revert[3] memory answers
    ) public {
        // Given: Any state, and any answers of the guard and the factory.
        setState(state);
        for (uint256 i; i < 3; ++i) {
            addAnswer(answers[i], "");
        }

        // When: Any caller buys the account in.
        (bool success, bytes memory result) =
            callAccount(addresses[0], abi.encodeCall(AccountV5.auctionBoughtIn, (addresses[1])));

        // Then: It reverts at its first failing check.
        bytes memory expected;
        if (addresses[0] != state.liquidator) expected = abi.encodeWithSelector(AccountErrors.OnlyLiquidator.selector);
        else if (answers[0].reverts) expected = abi.encode(answers[0].reason);
        else if (answers[1].reverts) expected = abi.encode(answers[1].reason);
        else if (answers[2].reverts) expected = abi.encode(answers[2].reason);
        assertRevert(success, result, expected);
        if (!success) return;

        // And: Else only the owner is written, and the factory moves the NFT.
        assertLocked(false, 3);
        assertCall(1, factory, 0, abi.encodeCall(IFactory.safeTransferAccount, (addresses[1])));
        state.owner = addresses[1];
        assertState(state);
    }

    function prove_endAuction_ClearsOnlyTheAuctionForTheLiquidator(
        State memory state,
        address caller,
        Revert[2] memory answers
    ) public {
        // Given: Any state, and a guard that gives any answer.
        setState(state);
        addAnswer(answers[0], "");
        addAnswer(answers[1], "");

        // When: Any caller ends the auction.
        (bool success, bytes memory result) = callAccount(caller, abi.encodeCall(AccountV5.endAuction, ()));

        // Then: It reverts at its first failing check.
        bytes memory expected;
        if (caller != state.liquidator) expected = abi.encodeWithSelector(AccountErrors.OnlyLiquidator.selector);
        else if (answers[0].reverts) expected = abi.encode(answers[0].reason);
        else if (answers[1].reverts) expected = abi.encode(answers[1].reason);
        assertRevert(success, result, expected);
        if (!success) return;

        // And: Else only the auction flag is cleared.
        assertLocked(false, 2);
        state.inAuction = false;
        assertState(state);
    }

    function prove_increaseOpenPosition_NeedsACollateralValueOfTheUsedMargin(
        State memory state,
        address caller,
        Assets memory assets,
        uint256 openPosition,
        uint256 collateralValue,
        Revert[3] memory answers
    ) public {
        // Given: Any state, one asset of every type, any collateral value, and any answers.
        state.registry = registry;
        setState(state);
        setAssets(assets);
        (address[] memory addresses, uint256[] memory ids, uint256[] memory amounts) = toArrays(assets);
        bytes memory call_ =
            abi.encodeCall(IRegistry.getCollateralValue, (state.numeraire, state.creditor, addresses, ids, amounts));
        addAnswer(answers[0], "");
        addViewAnswer(registry, call_, 1, answers[1], abi.encode(collateralValue));
        addAnswer(answers[2], "");

        // When: Any caller increases the open position.
        (bool success, bytes memory result) =
            callAccount(caller, abi.encodeCall(AccountV5.increaseOpenPosition, (openPosition)));

        // Then: It reverts at its first failing check.
        bytes memory expected;
        if (caller != state.creditor) {
            expected = abi.encodeWithSelector(AccountErrors.OnlyCreditor.selector);
        } else if (answers[0].reverts) {
            expected = abi.encode(answers[0].reason);
        } else if (state.inAuction) {
            expected = abi.encodeWithSelector(AccountErrors.AccountInAuction.selector);
        } else if (openPosition > 0 && openPosition > type(uint256).max - state.minimumMargin) {
            expected = stdError.arithmeticError;
            if (answers[1].reverts && keccak256(result) != keccak256(expected)) {
                expected = abi.encode(answers[1].reason);
            }
        } else if (openPosition > 0 && answers[1].reverts) {
            expected = abi.encode(answers[1].reason);
        } else if (openPosition > 0 && collateralValue < openPosition + state.minimumMargin) {
            expected = abi.encodeWithSelector(AccountErrors.AccountUnhealthy.selector);
        } else if (answers[2].reverts) {
            expected = abi.encode(answers[2].reason);
        }
        assertRevert(success, result, expected);
        if (!success) return;

        // And: Else the version is returned, and only the last action is written.
        assertLocked(true, 2);
        assertEq(abi.decode(result, (uint256)), 5);
        state.lastActionTimestamp = uint32(state.timestamp);
        assertState(state);
    }

    function prove_fallback_RevertsForTheNativeToken(State memory state, uint128 value) public {
        // Given: Any state.
        setState(state);
        vm.deal(address(this), value);

        // When: Sending any value without calldata.
        (bool success,) = account.call{ value: value }("");

        // Then: It reverts.
        assertFalse(success);
        assertEq(account.balance, 0);
    }
}
