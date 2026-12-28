/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { Account_Symbolic_Test } from "./Account.symbolic.t.sol";
import { AccountErrors } from "../../../src/libraries/Errors.sol";
import { AccountV5 } from "../../../src/accounts/AccountV5.sol";
import { ActionData, IActionBase } from "../../../src/interfaces/IActionBase.sol";
import { CalleeMock } from "./CalleeMock.sol";
import { ERC20 } from "../../../lib/solmate/src/tokens/ERC20.sol";
import { IAccountsGuard } from "../../../src/interfaces/IAccountsGuard.sol";
import { ICreditor } from "../../../src/interfaces/ICreditor.sol";
import { IERC1155 } from "../../../src/interfaces/IERC1155.sol";
import { IERC721 } from "../../../src/interfaces/IERC721.sol";
import { IPermit2 } from "../../../src/interfaces/IPermit2.sol";
import { IRegistry } from "../../../src/interfaces/IRegistry.sol";
import { stdError } from "../../../lib/forge-std/src/StdError.sol";
import { Vm } from "../../../lib/forge-std/src/Vm.sol";

/**
 * @notice Symbolic tests for the flash actions of the contract "AccountV5".
 */
/// forge-config: default.symbolic.max_depth = 100000
contract AccountV5FlashAction_Symbolic_Test is Account_Symbolic_Test {
    /* //////////////////////////////////////////////////////////////
                                CONSTANTS
    ////////////////////////////////////////////////////////////// */

    address internal constant PERMIT2 = 0x000000000022D473030F116dDEE9F6B43aC78BA3;

    /* //////////////////////////////////////////////////////////////
                                 STRUCTS
    ////////////////////////////////////////////////////////////// */

    struct Action {
        bool withWithdrawal;
        bool withTransfer;
        bool withPermit;
        bool withDeposit;
        uint256 balance;
        uint256 withdrawAmount;
        uint256 transferAmount;
        uint256 permitAmount;
        uint256 depositAmount;
        uint256 assetType;
        uint256 id;
        uint256 nonce;
        uint256 deadline;
        bytes32 data;
        uint256 openPosition;
        uint256 collateralValue;
    }

    enum Call {
        None,
        Lock,
        FlashActionCallback,
        ProcessWithdrawal,
        Withdraw,
        MoveFromOldCreditor,
        MoveToNewCreditor,
        OpenMarginAccount,
        InRegistry,
        TransferFromOwner,
        Permit,
        ExecuteAction,
        GetAssetTypes,
        Deposit,
        ProcessDeposit,
        CloseMarginAccount,
        GetOpenPosition,
        GetCollateralValue,
        UnLock
    }

    struct Answers {
        uint256 revertingCall;
        bytes32 reason;
    }

    struct Refinance {
        bool success;
        address numeraire;
        address liquidator;
        uint256 minimumMargin;
        bool inRegistry;
    }

    /* //////////////////////////////////////////////////////////////
                             TEST CONTRACTS
    ////////////////////////////////////////////////////////////// */

    address internal actionTarget;
    address internal newCreditor;
    address internal newToken;
    address internal ownerToken;
    address internal token;

    /* //////////////////////////////////////////////////////////////
                                  SETUP
    ////////////////////////////////////////////////////////////// */

    function setUp() public override {
        super.setUp();
        actionTarget = address(new CalleeMock(address(calls)));
        newCreditor = address(new CalleeMock(address(calls)));
        newToken = address(new CalleeMock(address(calls)));
        ownerToken = address(new CalleeMock(address(calls)));
        token = address(new CalleeMock(address(calls)));
        vm.etch(PERMIT2, token.code);
        account = address(new AccountV5(factory, accountsGuard, address(0)));
    }

    /* //////////////////////////////////////////////////////////////
                              HELPER FUNCTIONS
    ////////////////////////////////////////////////////////////// */

    function setToken(Action memory action) internal {
        // Stages one stored ERC20 with any balance.
        vm.assume(action.balance > 0);
        vm.store(account, bytes32(uint256(5)), bytes32(uint256(1)));
        vm.store(account, elementSlot(5, 0), toWord(token));
        vm.store(account, erc20BalanceSlot(token), bytes32(action.balance));
        vm.store(account, erc20BalanceSlot(newToken), 0);
    }

    function toActionData(bool isPresent, address asset, uint256 id, uint256 amount, uint256 assetType)
        internal
        pure
        returns (ActionData memory actionData)
    {
        uint256 length;
        if (isPresent) length = 1;
        actionData.assets = new address[](length);
        actionData.assetIds = new uint256[](length);
        actionData.assetAmounts = new uint256[](length);
        actionData.assetTypes = new uint256[](length);
        if (!isPresent) return actionData;
        actionData.assets[0] = asset;
        actionData.assetIds[0] = id;
        actionData.assetAmounts[0] = amount;
        actionData.assetTypes[0] = assetType;
    }

    function toPermit(Action memory action) internal view returns (IPermit2.PermitBatchTransferFrom memory permit) {
        permit.nonce = action.nonce;
        permit.deadline = action.deadline;
        if (!action.withPermit) return permit;
        permit.permitted = new IPermit2.TokenPermissions[](1);
        permit.permitted[0].token = ownerToken;
        permit.permitted[0].amount = action.permitAmount;
    }

    function toCalldata(Action memory action) internal view returns (bytes memory) {
        return abi.encode(
            toActionData(action.withWithdrawal, token, 0, action.withdrawAmount, 1),
            toActionData(action.withTransfer, ownerToken, action.id, action.transferAmount, action.assetType),
            toPermit(action),
            abi.encodePacked(action.data),
            abi.encodePacked(action.data, action.data)
        );
    }

    function toAssets(Action memory action, bool isDeposited)
        internal
        view
        returns (address[] memory addresses, uint256[] memory ids, uint256[] memory amounts)
    {
        uint256 balance = action.balance;
        if (action.withWithdrawal) balance = action.balance - action.withdrawAmount;
        bool isNew = isDeposited && action.withDeposit && action.depositAmount > 0;
        bool[4] memory isPresent = toFlags([balance > 0, isNew, false, false]);
        uint256 length;
        if (isPresent[0]) ++length;
        if (isPresent[1]) ++length;
        addresses = new address[](length);
        ids = new uint256[](length);
        amounts = new uint256[](length);
        if (isPresent[0]) {
            addresses[0] = token;
            amounts[0] = balance;
        }
        if (!isPresent[1]) return (addresses, ids, amounts);
        addresses[length - 1] = newToken;
        amounts[length - 1] = action.depositAmount;
    }

    function toRevert(Answers memory answers, Call call) internal pure returns (Revert memory answer) {
        if (answers.revertingCall == uint256(call)) answer = Revert({ reverts: true, reason: answers.reason });
    }

    function expectTransfer(
        Expected memory expected,
        address asset,
        bytes memory data,
        Revert memory answer,
        bool isFrom
    ) internal {
        // Stages the answer to the transfer of an ERC20, which reverts with a reason of the library.
        bool reverts = expected.reverts;
        expectCall(expected, asset, data, answer, "");
        if (reverts || !expected.reverts) return;
        if (isFrom) expected.result = toError("TRANSFER_FROM_FAILED");
        else expected.result = toError("TRANSFER_FAILED");
    }

    function expectWithdrawal(Expected memory expected, Action memory action, Answers memory answers, address creditor_)
        internal
    {
        // Stages the withdrawal to the action target.
        ActionData memory withdrawData = toActionData(action.withWithdrawal, token, 0, action.withdrawAmount, 1);
        expectCall(
            expected,
            registry,
            abi.encodeCall(
                IRegistry.batchProcessWithdrawal,
                (creditor_, withdrawData.assets, withdrawData.assetIds, withdrawData.assetAmounts)
            ),
            toRevert(answers, Call.ProcessWithdrawal),
            abi.encode(withdrawData.assetTypes)
        );
        if (!action.withWithdrawal || action.withdrawAmount == 0) return;
        if (action.withdrawAmount > action.balance) {
            expectRevert(expected, stdError.arithmeticError);
            return;
        }
        expectTransfer(
            expected,
            token,
            abi.encodeCall(ERC20.transfer, (actionTarget, action.withdrawAmount)),
            toRevert(answers, Call.Withdraw),
            false
        );
    }

    function expectTransferFromOwner(
        Expected memory expected,
        Action memory action,
        Answers memory answers,
        address owner
    ) internal {
        // Stages the transfer from the owner with an approval, and the one with a permit.
        if (action.withTransfer && action.transferAmount > 0) {
            if (action.assetType == 1) {
                expectTransfer(
                    expected,
                    ownerToken,
                    abi.encodeCall(ERC20.transferFrom, (owner, actionTarget, action.transferAmount)),
                    toRevert(answers, Call.TransferFromOwner),
                    true
                );
            } else if (action.assetType == 2) {
                bytes memory data = abi.encodeCall(IERC721.safeTransferFrom, (owner, actionTarget, action.id));
                expectCall(expected, ownerToken, data, toRevert(answers, Call.TransferFromOwner), "");
            } else if (action.assetType == 3) {
                bytes memory data = abi.encodeCall(
                    IERC1155.safeTransferFrom, (owner, actionTarget, action.id, action.transferAmount, "")
                );
                expectCall(expected, ownerToken, data, toRevert(answers, Call.TransferFromOwner), "");
            } else {
                expectRevert(expected, abi.encodeWithSelector(AccountErrors.UnknownAssetType.selector));
            }
        }
        if (!action.withPermit) return;
        IPermit2.SignatureTransferDetails[] memory details = new IPermit2.SignatureTransferDetails[](1);
        details[0].to = actionTarget;
        details[0].requestedAmount = action.permitAmount;
        expectCall(
            expected,
            PERMIT2,
            abi.encodeCall(
                IPermit2.permitTransferFrom, (toPermit(action), details, owner, abi.encodePacked(action.data))
            ),
            toRevert(answers, Call.Permit),
            ""
        );
    }

    function expectDeposit(Expected memory expected, Action memory action, Answers memory answers, address creditor_)
        internal
    {
        // Stages the action and the deposit of the asset it returns.
        ActionData memory depositData = toActionData(action.withDeposit, newToken, 0, action.depositAmount, 1);
        expectCall(
            expected,
            actionTarget,
            abi.encodeCall(IActionBase.executeAction, (abi.encodePacked(action.data, action.data))),
            toRevert(answers, Call.ExecuteAction),
            abi.encode(depositData)
        );
        expectView(
            expected,
            registry,
            abi.encodeCall(IRegistry.batchGetAssetTypes, (depositData.assets)),
            toRevert(answers, Call.GetAssetTypes),
            abi.encode(depositData.assetTypes)
        );
        if (action.withDeposit && action.depositAmount > 0) {
            expectTransfer(
                expected,
                newToken,
                abi.encodeCall(ERC20.transferFrom, (actionTarget, account, action.depositAmount)),
                toRevert(answers, Call.Deposit),
                true
            );
        }
        expectCall(
            expected,
            registry,
            abi.encodeCall(
                IRegistry.batchProcessDeposit,
                (creditor_, depositData.assets, depositData.assetIds, depositData.assetAmounts)
            ),
            toRevert(answers, Call.ProcessDeposit),
            ""
        );
    }

    function expectHealthCheck(
        Expected memory expected,
        State memory state,
        Action memory action,
        Answers memory answers
    ) internal {
        // Stages the open position and the collateral value of the assets after the action.
        if (expected.reverts || state.creditor == address(0)) return;
        bytes memory data = abi.encodeCall(ICreditor.getOpenPosition, (account));
        expectView(
            expected, state.creditor, data, toRevert(answers, Call.GetOpenPosition), abi.encode(action.openPosition)
        );
        if (expected.reverts) return;
        if (action.openPosition > type(uint256).max - state.minimumMargin) {
            expectRevert(expected, stdError.arithmeticError);
            return;
        }
        if (action.openPosition == 0) return;
        (address[] memory addresses, uint256[] memory ids, uint256[] memory amounts) = toAssets(action, true);
        data = abi.encodeCall(IRegistry.getCollateralValue, (state.numeraire, state.creditor, addresses, ids, amounts));
        expectView(
            expected, registry, data, toRevert(answers, Call.GetCollateralValue), abi.encode(action.collateralValue)
        );
        if (action.collateralValue < action.openPosition + state.minimumMargin) {
            expectRevert(expected, abi.encodeWithSelector(AccountErrors.AccountUnhealthy.selector));
        }
    }

    function expectRefinance(
        Expected memory expected,
        State memory state,
        Action memory action,
        Answers memory answers,
        Refinance memory refinance
    ) internal {
        // Stages the move of the exposure to the new creditor, and its terms.
        (address[] memory addresses, uint256[] memory ids, uint256[] memory amounts) = toAssets(action, false);
        bytes memory data = abi.encodeCall(IRegistry.batchProcessWithdrawal, (state.creditor, addresses, ids, amounts));
        if (state.creditor != address(0)) {
            expectCall(
                expected, registry, data, toRevert(answers, Call.MoveFromOldCreditor), abi.encode(new uint256[](0))
            );
        }
        data = abi.encodeCall(IRegistry.batchProcessDeposit, (newCreditor, addresses, ids, amounts));
        expectCall(expected, registry, data, toRevert(answers, Call.MoveToNewCreditor), "");
        data = abi.encodeCall(ICreditor.openMarginAccount, (5));
        expectCall(
            expected,
            newCreditor,
            data,
            toRevert(answers, Call.OpenMarginAccount),
            abi.encode(refinance.success, refinance.numeraire, refinance.liquidator, refinance.minimumMargin)
        );
        if (!refinance.success) {
            expectRevert(expected, abi.encodeWithSelector(AccountErrors.InvalidAccountVersion.selector));
        }
        if (refinance.numeraire != state.numeraire) {
            data = abi.encodeCall(IRegistry.inRegistry, (refinance.numeraire));
            expectView(expected, registry, data, toRevert(answers, Call.InRegistry), abi.encode(refinance.inRegistry));
            if (!refinance.inRegistry) {
                expectRevert(expected, abi.encodeWithSelector(AccountErrors.NumeraireNotFound.selector));
            }
        }
        state.numeraire = refinance.numeraire;
        state.liquidator = refinance.liquidator;
        state.minimumMargin = uint96(refinance.minimumMargin);
    }

    function setAllParts(Action memory action) internal pure {
        // Stages an action with every part, each with one ERC20 and an amount above zero.
        action.withWithdrawal = true;
        action.withTransfer = true;
        action.withPermit = true;
        action.withDeposit = true;
        action.assetType = 1;
        vm.assume(action.withdrawAmount > 0);
        vm.assume(action.transferAmount > 0);
        vm.assume(action.depositAmount > 0);
    }

    function setSomeParts(Action memory action, bool[3] memory withAmounts) internal pure {
        // Stages an action with any of its parts, each with one ERC20 and an amount of zero or not.
        bool[4] memory flags =
            toFlags([action.withWithdrawal, action.withTransfer, action.withPermit, action.withDeposit]);
        action.withWithdrawal = flags[0];
        action.withTransfer = flags[1];
        action.withPermit = flags[2];
        action.withDeposit = flags[3];
        action.assetType = 1;
        vm.assume(action.withdrawAmount <= action.balance);
        if (action.withWithdrawal && withAmounts[0]) vm.assume(action.withdrawAmount > 0);
        else action.withdrawAmount = 0;
        if (action.withTransfer && withAmounts[1]) vm.assume(action.transferAmount > 0);
        else action.transferAmount = 0;
        if (action.withDeposit && withAmounts[2]) vm.assume(action.depositAmount > 0);
        else action.depositAmount = 0;
    }

    function assertAction(State memory state, Action memory action, address approver) internal view {
        uint256 balance = action.balance;
        if (action.withWithdrawal) balance = action.balance - action.withdrawAmount;
        uint256 newBalance;
        if (action.withDeposit) newBalance = action.depositAmount;
        assertEq(uint256(vm.load(account, erc20BalanceSlot(token))), balance);
        assertEq(uint256(vm.load(account, erc20BalanceSlot(newToken))), newBalance);
        uint256 length;
        if (balance > 0) assertEq(vm.load(account, elementSlot(5, length++)), toWord(token));
        if (newBalance > 0) assertEq(vm.load(account, elementSlot(5, length++)), toWord(newToken));
        assertEq(uint256(vm.load(account, bytes32(uint256(5)))), length);
        bytes32[] memory others = new bytes32[](6);
        others[0] = bytes32(uint256(5));
        others[1] = elementSlot(5, 0);
        others[2] = elementSlot(5, 1);
        others[3] = erc20BalanceSlot(token);
        others[4] = erc20BalanceSlot(newToken);
        others[5] = keccak256(abi.encode(approver, 12));
        assertState(state, others);
    }

    function assertTransfers(Vm.Log memory log, address from, address to, ActionData memory actionData) internal view {
        assertLog(
            log,
            account,
            AccountV5.Transfers.selector,
            from,
            to,
            abi.encode(actionData.assets, actionData.assetIds, actionData.assetAmounts, actionData.assetTypes)
        );
    }

    function executeFlashAction(State memory state, bool withCreditor, Action memory action, Answers memory answers)
        internal
    {
        // Stages the answers and executes the action for the owner, and asserts its calls and writes.
        state.inAuction = false;
        state.registry = registry;
        state.owner = address(this);
        if (withCreditor) state.creditor = creditor;
        else state.creditor = address(0);
        setState(state);
        setToken(action);
        Expected memory expected = newExpected();
        expectCall(
            expected, accountsGuard, abi.encodeCall(IAccountsGuard.lock, (true)), toRevert(answers, Call.Lock), ""
        );
        expectWithdrawal(expected, action, answers, state.creditor);
        expectTransferFromOwner(expected, action, answers, address(this));
        expectDeposit(expected, action, answers, state.creditor);
        expectHealthCheck(expected, state, action, answers);
        expectCall(
            expected, accountsGuard, abi.encodeCall(IAccountsGuard.unLock, ()), toRevert(answers, Call.UnLock), ""
        );

        (bool success, bytes memory result) =
            callAccount(address(this), abi.encodeCall(AccountV5.flashAction, (actionTarget, toCalldata(action))));

        assertExpected(expected, success, result);
        if (!success) return;

        state.lastActionTimestamp = uint32(state.timestamp);
        assertAction(state, action, address(0));

        Vm.Log[] memory logs = vm.getRecordedLogs();
        uint256 index;
        ActionData memory data;
        if (action.withWithdrawal) {
            data = toActionData(true, token, 0, action.withdrawAmount, 1);
            assertTransfers(logs[index++], account, actionTarget, data);
        }
        if (action.withTransfer) {
            data = toActionData(true, ownerToken, action.id, action.transferAmount, action.assetType);
            assertTransfers(logs[index++], address(this), actionTarget, data);
        }
        if (action.withPermit) {
            data = toActionData(true, ownerToken, 0, action.permitAmount, 1);
            assertTransfers(logs[index++], address(this), actionTarget, data);
        }
        if (action.withDeposit) {
            data = toActionData(true, newToken, 0, action.depositAmount, 1);
            assertTransfers(logs[index++], actionTarget, account, data);
        }
        assertEq(logs.length, index);
    }

    function executeFlashActionByCreditor(
        State memory state,
        bool withCreditor,
        bool isRefinance,
        Action memory action,
        Answers memory answers,
        Refinance memory refinance
    ) internal {
        // Stages the answers and executes the action for a creditor, and asserts its calls and writes.
        state.inAuction = false;
        state.registry = registry;
        if (withCreditor) state.creditor = creditor;
        else state.creditor = address(0);
        address caller = isRefinance ? newCreditor : creditor;
        setState(state);
        setToken(action);
        bytes32 slot = keccak256(abi.encode(state.owner, 12));
        vm.store(account, slot, toWord(newCreditor));

        Expected memory expected = newExpected();
        expectCall(
            expected, accountsGuard, abi.encodeCall(IAccountsGuard.lock, (true)), toRevert(answers, Call.Lock), ""
        );
        bytes memory data = abi.encodeCall(ICreditor.flashActionCallback, (abi.encodePacked(action.data)));
        expectCall(expected, caller, data, toRevert(answers, Call.FlashActionCallback), "");
        expectWithdrawal(expected, action, answers, state.creditor);
        if (isRefinance && !expected.reverts) expectRefinance(expected, state, action, answers, refinance);
        if (isRefinance) state.creditor = newCreditor;
        expectTransferFromOwner(expected, action, answers, state.owner);
        expectDeposit(expected, action, answers, state.creditor);
        data = abi.encodeCall(ICreditor.closeMarginAccount, (account));
        if (withCreditor && isRefinance) {
            expectCall(expected, creditor, data, toRevert(answers, Call.CloseMarginAccount), "");
        }
        expectHealthCheck(expected, state, action, answers);
        expectCall(
            expected, accountsGuard, abi.encodeCall(IAccountsGuard.unLock, ()), toRevert(answers, Call.UnLock), ""
        );

        data = abi.encodeCall(
            AccountV5.flashActionByCreditor, (abi.encodePacked(action.data), actionTarget, toCalldata(action))
        );
        (bool success, bytes memory result) = callAccount(caller, data);

        assertExpected(expected, success, result);
        if (!success) return;
        assertEq(abi.decode(result, (uint256)), 5);

        state.lastActionTimestamp = uint32(state.timestamp);
        assertAction(state, action, state.owner);
        assertEq(vm.load(account, slot), isRefinance ? bytes32(0) : toWord(newCreditor));
    }

    /* //////////////////////////////////////////////////////////////
                                  TESTS
    ////////////////////////////////////////////////////////////// */

    function prove_flashAction_OnlyForTheOwnerOrItsAssetManagerOutsideAnAuction(
        State memory state,
        address caller,
        bool isAssetManager,
        Revert memory lock
    ) public {
        // Given: Any state, and any caller that is or is not an asset manager of the owner.
        setState(state);
        vm.store(account, isAssetManagerSlot(state.owner, caller), toWord(isAssetManager));
        addAnswer(lock, "");

        // When: The caller executes an action without data.
        (bool success, bytes memory result) =
            callAccount(caller, abi.encodeCall(AccountV5.flashAction, (actionTarget, "")));

        // Then: It reverts at its first failing check.
        assertFalse(success);
        if (caller != state.owner && !isAssetManager) {
            assertEq(result, toError("A: Only Asset Manager"));
        } else if (lock.reverts) {
            assertEq(keccak256(result), keccak256(abi.encode(lock.reason)));
        } else if (state.inAuction) {
            assertEq(result, abi.encodeWithSelector(AccountErrors.AccountInAuction.selector));
        } else {
            assertEq(result, "");
        }
    }

    function prove_flashAction_MakesItsCallsInOrderAndEndsWithAHealthCheck(
        State memory state,
        bool withCreditor,
        Action memory action,
        Answers memory answers
    ) public {
        // Given: Any state outside an auction, a creditor or none, an action with every part.
        setAllParts(action);

        // When: The owner executes the action, with any answers.
        // Then: It makes its calls, or reverts at the first that reverts or at a failing check.
        executeFlashAction(state, withCreditor, action, answers);
    }

    function prove_flashAction_MakesNoTransferForAPartWithoutAssetsOrAmount(
        State memory state,
        Action memory action,
        bool[3] memory withAmounts
    ) public {
        // Given: An action with any of its parts, amounts of zero or not.
        setSomeParts(action, withAmounts);
        Answers memory answers;

        // When: The owner executes the action, and no call reverts.
        // Then: It transfers only amounts above zero and emits only the parts that it has.
        executeFlashAction(state, false, action, answers);
    }

    function prove_flashAction_TransfersAnAssetOfAnyTypeFromTheOwner(
        State memory state,
        Action memory action,
        Answers memory answers
    ) public {
        // Given: An action with only a transfer of an asset of any type from the owner.
        action.withWithdrawal = false;
        action.withTransfer = true;
        action.withPermit = false;
        action.withDeposit = false;

        // When: The owner executes the action, with any answers.
        // Then: It makes the transfer of the type, or reverts for an unknown type.
        executeFlashAction(state, false, action, answers);
    }

    function prove_flashActionByCreditor_OnlyForACreditorOfTheOwnerOutsideAnAuction(
        State memory state,
        address caller,
        address approvedCreditor,
        Revert memory lock
    ) public {
        // Given: Any state and approved creditor, and any caller that is neither creditor.
        vm.assume(caller != state.creditor);
        vm.assume(caller != approvedCreditor);
        setState(state);
        vm.store(account, keccak256(abi.encode(state.owner, 12)), toWord(approvedCreditor));
        addAnswer(lock, "");

        // When: The caller executes an action.
        (bool success, bytes memory result) =
            callAccount(caller, abi.encodeCall(AccountV5.flashActionByCreditor, ("", actionTarget, "")));

        // Then: It reverts at its first failing check.
        assertFalse(success);
        if (lock.reverts) assertEq(keccak256(result), keccak256(abi.encode(lock.reason)));
        else if (state.inAuction) assertEq(result, abi.encodeWithSelector(AccountErrors.AccountInAuction.selector));
        else assertEq(result, abi.encodeWithSelector(AccountErrors.OnlyCreditor.selector));
    }

    function prove_flashActionByCreditor_MakesItsCallsInOrderAndEndsWithAHealthCheck(
        State memory state,
        Action memory action,
        Answers memory answers
    ) public {
        // Given: Any state outside an auction with a creditor, an action with every part.
        setAllParts(action);
        Refinance memory refinance;

        // When: The creditor executes the action, with any answers.
        // Then: It makes its calls, or reverts at the first that reverts or at a failing check.
        executeFlashActionByCreditor(state, true, false, action, answers, refinance);
    }

    function prove_flashActionByCreditor_MovesTheAccountToAnApprovedCreditor(
        State memory state,
        bool withCreditor,
        Action memory action,
        Answers memory answers,
        Refinance memory refinance
    ) public {
        // Given: Any state outside an auction, a creditor or none, an action with every part.
        setAllParts(action);

        // When: The approved creditor of the owner executes the action, with any answers.
        // Then: It makes its calls, or reverts at the first that reverts or at a failing check.
        executeFlashActionByCreditor(state, withCreditor, true, action, answers, refinance);
    }

    function prove_flashActionByCreditor_MakesNoTransferForAPartWithoutAssetsOrAmount(
        State memory state,
        Action memory action,
        bool[3] memory withAmounts
    ) public {
        // Given: An action with any of its parts, amounts of zero or not.
        setSomeParts(action, withAmounts);
        action.openPosition = 0;
        Answers memory answers;
        Refinance memory refinance;

        // When: The creditor executes the action, and no call reverts.
        // Then: It transfers only amounts above zero.
        executeFlashActionByCreditor(state, true, false, action, answers, refinance);
    }
}
