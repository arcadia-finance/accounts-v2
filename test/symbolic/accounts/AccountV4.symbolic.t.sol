/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { AccountErrors } from "../../../src/libraries/Errors.sol";
import { AccountSpot_Symbolic_Test } from "./AccountSpot.symbolic.t.sol";
import { AccountV4 } from "../../../src/accounts/AccountV4.sol";
import { ActionData, IActionBase } from "../../../src/interfaces/IActionBase.sol";
import { CalleeMock } from "./CalleeMock.sol";
import { ERC20 } from "../../../lib/solmate/src/tokens/ERC20.sol";
import { IAccount } from "../../../src/interfaces/IAccount.sol";
import { IAccountsGuard } from "../../../src/interfaces/IAccountsGuard.sol";
import { IERC1155 } from "../../../src/interfaces/IERC1155.sol";
import { IERC721 } from "../../../src/interfaces/IERC721.sol";
import { IPermit2 } from "../../../src/interfaces/IPermit2.sol";
import { Proxy } from "../../../src/Proxy.sol";
import { Vm } from "../../../lib/forge-std/src/Vm.sol";

/**
 * @notice Symbolic tests for the contract "AccountV4".
 */
/// forge-config: default.symbolic.max_depth = 100000
contract AccountV4_Symbolic_Test is AccountSpot_Symbolic_Test {
    /* //////////////////////////////////////////////////////////////
                                CONSTANTS
    ////////////////////////////////////////////////////////////// */

    address internal constant PERMIT2 = 0x000000000022D473030F116dDEE9F6B43aC78BA3;

    /* //////////////////////////////////////////////////////////////
                                 STRUCTS
    ////////////////////////////////////////////////////////////// */

    struct Asset {
        bool isNative;
        uint256 id;
        uint128 amount;
        uint256 assetType;
        Revert answer;
        bool returnsWord;
        uint256 word;
    }

    struct Permit {
        IPermit2.TokenPermissions permission;
        uint256 nonce;
        uint256 deadline;
        bytes32 data;
    }

    /* //////////////////////////////////////////////////////////////
                             TEST CONTRACTS
    ////////////////////////////////////////////////////////////// */

    address internal actionTarget;
    address internal owner;
    address internal ownerToken;
    address internal token;

    /* //////////////////////////////////////////////////////////////
                                  SETUP
    ////////////////////////////////////////////////////////////// */

    function setUp() public override {
        super.setUp();
        actionTarget = address(new CalleeMock(address(calls)));
        owner = address(new CalleeMock(address(calls)));
        ownerToken = address(new CalleeMock(address(calls)));
        token = address(new CalleeMock(address(calls)));
        vm.etch(PERMIT2, token.code);
        version = 4;
        implementation = address(new AccountV4(factory, accountsGuard, address(0)));
        account = address(new Proxy(implementation));
    }

    /* //////////////////////////////////////////////////////////////
                              HELPER FUNCTIONS
    ////////////////////////////////////////////////////////////// */

    function toActionData(bool isPresent, address asset, Asset memory asset_)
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
        actionData.assetIds[0] = asset_.id;
        actionData.assetAmounts[0] = asset_.amount;
        actionData.assetTypes[0] = asset_.assetType;
    }

    function expectTransfer(Expected memory expected, address asset, Asset memory asset_, address from, address to)
        internal
    {
        // Stages the answer to the transfer of an asset from the account, or to it with an approval.
        if (expected.reverts || asset_.amount == 0) return;
        bytes memory result;
        if (asset_.returnsWord) result = abi.encode(asset_.word);
        if (asset_.assetType == 1) {
            bytes memory data = abi.encodeCall(ERC20.transferFrom, (from, to, asset_.amount));
            if (from == account) data = abi.encodeCall(ERC20.transfer, (to, asset_.amount));
            expectCall(expected, asset, data, asset_.answer, result);
            if (!asset_.answer.reverts && (!asset_.returnsWord || asset_.word == 1)) return;
            expected.reverts = true;
            if (from == account) expected.result = toError("TRANSFER_FAILED");
            else expected.result = toError("TRANSFER_FROM_FAILED");
        } else if (asset_.assetType == 2) {
            bytes memory data = abi.encodeCall(IERC721.safeTransferFrom, (from, to, asset_.id));
            expectCall(expected, asset, data, asset_.answer, result);
        } else if (asset_.assetType == 3) {
            bytes memory data = abi.encodeCall(IERC1155.safeTransferFrom, (from, to, asset_.id, asset_.amount, ""));
            expectCall(expected, asset, data, asset_.answer, result);
        } else {
            expectRevert(expected, abi.encodeWithSelector(AccountErrors.UnknownAssetType.selector));
        }
    }

    function assertTransfers(Vm.Log memory log, address from, address to, ActionData memory actionData) internal view {
        assertLog(
            log,
            account,
            AccountV4.Transfers.selector,
            from,
            to,
            abi.encode(actionData.assets, actionData.assetIds, actionData.assetAmounts, actionData.assetTypes)
        );
    }

    function executeFlashAction(
        State memory state,
        bool[4] memory with,
        Asset[3] memory assets,
        Permit memory permit_,
        Revert[4] memory answers
    ) internal {
        // Stages the answers and executes the action for the owner, and asserts its calls and writes.
        state.owner = address(this);
        setState(state);
        ActionData[4] memory datas;
        datas[0] = toActionData(with[0], token, assets[0]);
        datas[1] = toActionData(with[1], ownerToken, assets[1]);
        datas[3] = toActionData(with[3], token, assets[2]);
        IPermit2.PermitBatchTransferFrom memory permit;
        permit.nonce = permit_.nonce;
        permit.deadline = permit_.deadline;
        if (with[2]) {
            permit.permitted = new IPermit2.TokenPermissions[](1);
            permit.permitted[0] = permit_.permission;
        }
        Expected memory expected = newExpected();
        expectCall(expected, accountsGuard, abi.encodeCall(IAccountsGuard.lock, (true)), answers[0], "");
        if (with[0]) expectTransfer(expected, token, assets[0], account, actionTarget);
        if (with[1]) expectTransfer(expected, ownerToken, assets[1], address(this), actionTarget);
        bytes memory call_;
        if (with[2]) {
            IPermit2.SignatureTransferDetails[] memory details = new IPermit2.SignatureTransferDetails[](1);
            details[0].to = actionTarget;
            details[0].requestedAmount = permit_.permission.amount;
            call_ = abi.encodeCall(
                IPermit2.permitTransferFrom, (permit, details, address(this), abi.encodePacked(permit_.data))
            );
            expectCall(expected, PERMIT2, call_, answers[1], "");
        }
        call_ = abi.encodeCall(IActionBase.executeAction, (abi.encodePacked(permit_.data, permit_.data)));
        expectCall(expected, actionTarget, call_, answers[2], abi.encode(datas[3]));
        if (with[3]) expectTransfer(expected, token, assets[2], actionTarget, account);
        expectCall(expected, accountsGuard, abi.encodeCall(IAccountsGuard.unLock, ()), answers[3], "");

        call_ = abi.encode(
            datas[0], datas[1], permit, abi.encodePacked(permit_.data), abi.encodePacked(permit_.data, permit_.data)
        );
        (bool success, bytes memory result) =
            callAccount(address(this), abi.encodeCall(AccountV4.flashAction, (actionTarget, call_)));

        assertExpected(expected, success, result);
        if (!success) return;

        state.lastActionTimestamp = uint32(state.timestamp);
        assertState(state);
        datas[2] = toActionData(true, permit_.permission.token, assets[0]);
        datas[2].assetIds[0] = 0;
        datas[2].assetAmounts[0] = permit_.permission.amount;
        datas[2].assetTypes[0] = 1;
        uint256 index;
        Vm.Log[] memory logs = vm.getRecordedLogs();
        if (with[0]) assertTransfers(logs[index++], account, actionTarget, datas[0]);
        if (with[1]) assertTransfers(logs[index++], address(this), actionTarget, datas[1]);
        if (with[2]) assertTransfers(logs[index++], address(this), actionTarget, datas[2]);
        if (with[3]) assertTransfers(logs[index++], actionTarget, account, datas[3]);
        assertEq(logs.length, index);
    }

    /* //////////////////////////////////////////////////////////////
                                  TESTS
    ////////////////////////////////////////////////////////////// */

    function prove_constructor_SetsTheFactoryTheGuardAndTheDistributor(address[3] memory addresses) public {
        // Given: Any factory, guard and distributor.
        // When: Deploying the account.
        AccountV4 deployed;
        try new AccountV4(addresses[0], addresses[1], addresses[2]) returns (AccountV4 deployed_) {
            deployed = deployed_;
        } catch { }

        // Then: They are set, and the deployer owns the account.
        assertTrue(address(deployed) != address(0));
        assertEq(deployed.FACTORY(), addresses[0]);
        assertEq(address(deployed.ACCOUNTS_GUARD()), addresses[1]);
        assertEq(address(deployed.MERKL_DISTRIBUTOR()), addresses[2]);
        assertEq(deployed.owner(), address(this));
        assertEq(deployed.ACCOUNT_VERSION(), 4);
        assertEq(deployed.COOL_DOWN_PERIOD(), 300);
    }

    function prove_upgradeHook_ClearsTheMarginAndTheStoredAssetsForTheAccountItself(
        State memory state,
        address caller,
        bool isSelf,
        Assets memory assets,
        bool isEmpty
    ) public {
        // Given: Any state, with one stored asset of every type or none.
        setState(state);
        if (!isEmpty) setAssets(assets);
        if (isSelf) caller = account;
        else vm.assume(caller != account);

        // When: The account or any other caller calls the hook.
        (bool success, bytes memory result) =
            callAccount(caller, abi.encodeCall(IAccount.upgradeHook, (address(0), address(0), 0, "")));

        // Then: It reverts at its first failing check.
        bytes memory expected;
        if (!isSelf) {
            expected = abi.encodeWithSelector(AccountErrors.OnlySelf.selector);
        } else if (state.registry == address(0)) {
            expected = abi.encodeWithSelector(AccountErrors.InvalidRegistry.selector);
        } else if (state.creditor != address(0) || state.inAuction) {
            expected = abi.encodeWithSelector(AccountErrors.InvalidUpgrade.selector);
        }
        assertRevert(success, result, expected);
        if (!success) return;

        // And: Else the liquidator, the minimum margin, the numeraire and the assets are cleared.
        state.liquidator = address(0);
        state.minimumMargin = 0;
        state.numeraire = address(0);
        bytes32[] memory others = new bytes32[](12);
        for (uint256 i; i < 5; ++i) {
            others[2 * i] = bytes32(5 + i);
            others[2 * i + 1] = elementSlot(5 + i, 0);
        }
        others[10] = erc20BalanceSlot(assets.addresses[0]);
        others[11] = erc1155BalanceSlot(assets.addresses[2], assets.ids[2]);
        for (uint256 i; i < (isEmpty ? 0 : 12); ++i) {
            assertEq(vm.load(account, others[i]), 0);
        }
        assertState(state, others);
    }

    function prove_deposit_TransfersTheAssetFromTheOwnerAndStoresNothing(
        State memory state,
        address caller,
        bool isOwner,
        Asset memory asset,
        uint128 value,
        Revert[2] memory answers
    ) public {
        // Given: Any state, any asset with any type, and any value.
        caller = setOwner(state, caller, isOwner);
        setState(state);
        vm.deal(address(this), value);
        Expected memory expected = newExpected();
        if (!isOwner) expectRevert(expected, abi.encodeWithSelector(AccountErrors.OnlyOwner.selector));
        expectCall(expected, accountsGuard, abi.encodeCall(IAccountsGuard.lock, (true)), answers[0], "");
        expectTransfer(expected, token, asset, address(this), account);
        expectCall(expected, accountsGuard, abi.encodeCall(IAccountsGuard.unLock, ()), answers[1], "");
        ActionData memory data = toActionData(true, token, asset);

        // When: Any caller deposits the asset, the owner with the value.
        vm.record();
        vm.recordLogs();
        vm.prank(caller);
        (bool success, bytes memory result) = account.call{ value: isOwner ? value : 0 }(
            abi.encodeCall(AccountV4.deposit, (data.assets, data.assetIds, data.assetAmounts, data.assetTypes))
        );

        // Then: It makes these calls, or reverts at the first that reverts or at a failing check.
        assertExpected(expected, success, result);
        if (!success) return;

        // And: Nothing is written, and the account has the value.
        assertState(state);
        assertEq(account.balance, value);
        Vm.Log[] memory logs = vm.getRecordedLogs();
        assertEq(logs.length, 1);
        assertTransfers(logs[0], address(this), account, data);
    }

    function prove_withdraw_TransfersTheAssetToTheOwnerAndStoresNothing(
        State memory state,
        address caller,
        bool isOwner,
        Asset memory asset,
        uint128 balance,
        Revert[2] memory answers
    ) public {
        // Given: Any state, any asset with any type, and any balance of the native token.
        if (isOwner) state.owner = owner;
        if (isOwner) caller = owner;
        else vm.assume(caller != state.owner);
        setState(state);
        vm.deal(account, balance);
        Expected memory expected = newExpected();
        if (!isOwner) expectRevert(expected, abi.encodeWithSelector(AccountErrors.OnlyOwner.selector));
        expectCall(expected, accountsGuard, abi.encodeCall(IAccountsGuard.lock, (false)), answers[0], "");
        address token_ = token;
        uint256 value;
        if (asset.isNative) token_ = address(0);
        if (asset.isNative) value = asset.amount;
        if (!asset.isNative) {
            expectTransfer(expected, token, asset, account, owner);
        } else if (value > 0 && value > balance) {
            expectRevert(expected, toError(""));
        } else if (value > 0 && !expected.reverts) {
            expectCall(expected, owner, "", asset.answer, "");
            bytes32 reason = asset.answer.reason;
            if (expected.reverts) {
                expected.result = toError(string(abi.encodePacked(reason)));
            }
        }
        expectCall(expected, accountsGuard, abi.encodeCall(IAccountsGuard.unLock, ()), answers[1], "");
        ActionData memory data = toActionData(true, token_, asset);

        // When: Any caller withdraws the asset.
        (bool success, bytes memory result) = callAccount(
            caller, abi.encodeCall(AccountV4.withdraw, (data.assets, data.assetIds, data.assetAmounts, data.assetTypes))
        );

        // Then: It makes these calls, or reverts at the first that reverts or at a failing check.
        assertExpected(expected, success, result, value > 0 ? 1 : type(uint256).max, value);
        if (!success) return;

        // And: Only the last action is written, and the native token leaves the account.
        state.lastActionTimestamp = uint32(state.timestamp);
        assertState(state);
        assertEq(account.balance, balance - value);
        Vm.Log[] memory logs = vm.getRecordedLogs();
        assertEq(logs.length, 1);
        assertTransfers(logs[0], account, owner, data);
    }

    function prove_deposit_withdraw_TransferEveryAssetInOrder(
        State memory state,
        bool isDeposit,
        uint128[2] memory amounts,
        Revert[2] memory answers
    ) public {
        // Given: Any state, two ERC20s with any amounts, and any answers to their transfers.
        state.owner = address(this);
        setState(state);
        address[] memory tokens = new address[](2);
        uint256[] memory assetAmounts = new uint256[](2);
        uint256[] memory assetTypes = new uint256[](2);
        tokens[0] = token;
        tokens[1] = ownerToken;
        Expected memory expected = newExpected();
        Revert memory answer;
        expectCall(expected, accountsGuard, abi.encodeCall(IAccountsGuard.lock, (isDeposit)), answer, "");
        for (uint256 i; i < 2; ++i) {
            assetAmounts[i] = amounts[i];
            assetTypes[i] = 1;
            Asset memory asset;
            asset.amount = amounts[i];
            asset.assetType = 1;
            asset.answer = answers[i];
            if (isDeposit) expectTransfer(expected, tokens[i], asset, address(this), account);
            else expectTransfer(expected, tokens[i], asset, account, address(this));
        }
        expectCall(expected, accountsGuard, abi.encodeCall(IAccountsGuard.unLock, ()), answer, "");

        // When: The owner deposits or withdraws both.
        bytes memory call_;
        if (isDeposit) {
            call_ = abi.encodeCall(AccountV4.deposit, (tokens, new uint256[](2), assetAmounts, assetTypes));
        } else {
            call_ = abi.encodeCall(AccountV4.withdraw, (tokens, new uint256[](2), assetAmounts, assetTypes));
        }
        (bool success, bytes memory result) = callAccount(address(this), call_);

        // Then: Every amount above zero is transferred in order, or it reverts at the first.
        assertExpected(expected, success, result);
    }

    function prove_flashAction_OnlyForTheOwnerOrItsAssetManager(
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
            callAccount(caller, abi.encodeCall(AccountV4.flashAction, (actionTarget, "")));

        // Then: It reverts at its first failing check.
        assertFalse(success);
        if (caller != state.owner && !isAssetManager) {
            assertEq(result, toError("A: Only Asset Manager"));
        } else if (lock.reverts) {
            assertEq(keccak256(result), keccak256(abi.encode(lock.reason)));
        } else {
            assertEq(result, "");
        }
    }

    function prove_flashAction_MakesItsCallsInOrder(
        State memory state,
        Asset[3] memory assets,
        Permit memory permit,
        Revert[4] memory answers
    ) public {
        // Given: Any state, and an action with every part, each with one ERC20.
        bool[4] memory with = [true, true, true, true];
        for (uint256 i; i < 3; ++i) {
            assets[i].assetType = 1;
            assets[i].returnsWord = false;
            vm.assume(assets[i].amount > 0);
        }

        // When: The owner executes the action, with any answers.
        // Then: It makes its calls, or reverts at the first that reverts.
        executeFlashAction(state, with, assets, permit, answers);
    }

    function prove_flashAction_MakesNoTransferForAPartWithoutAssetsOrAmount(
        State memory state,
        bool[4] memory with,
        bool[3] memory withAmounts,
        Asset[3] memory assets,
        Permit memory permit
    ) public {
        // Given: An action with any of its parts, amounts of zero or not.
        with = toFlags(with);
        Revert memory answer;
        Revert[4] memory answers;
        for (uint256 i; i < 3; ++i) {
            assets[i].assetType = 1;
            assets[i].returnsWord = false;
            assets[i].answer = answer;
            if (with[i == 2 ? 3 : i] && withAmounts[i]) vm.assume(assets[i].amount > 0);
            else assets[i].amount = 0;
        }

        // When: The owner executes the action, and no call reverts.
        // Then: It transfers only amounts above zero and emits only the parts that it has.
        executeFlashAction(state, with, assets, permit, answers);
    }

    function prove_flashAction_TransfersAnAssetOfAnyType(
        State memory state,
        uint8 part,
        Asset memory asset,
        Permit memory permit
    ) public {
        // Given: An action that only withdraws, transfers or deposits an asset of any type.
        vm.assume(part < 3);
        bool[4] memory with;
        Asset[3] memory assets;
        Revert[4] memory answers;
        for (uint256 i; i < 3; ++i) {
            if (part != i) continue;
            with[i == 2 ? 3 : i] = true;
            assets[i] = asset;
        }

        // When: The owner executes the action, with any answer to the transfer.
        // Then: It makes the transfer of the type, or reverts for an unknown type.
        executeFlashAction(state, with, assets, permit, answers);
    }

    function prove_flashAction_WithdrawsTheNativeTokenAndKeepsItsValue(
        State memory state,
        uint128 balance,
        uint128 value,
        Asset memory asset
    ) public {
        // Given: Any state and native balance, an action that only withdraws the native token.
        state.owner = address(this);
        setState(state);
        vm.deal(account, balance);
        vm.deal(address(this), value);
        vm.assume(asset.amount > 0);
        Asset memory none;
        ActionData memory empty = toActionData(false, address(0), none);
        IPermit2.PermitBatchTransferFrom memory permit;
        Expected memory expected = newExpected();
        Revert memory answer;
        expectCall(expected, accountsGuard, abi.encodeCall(IAccountsGuard.lock, (true)), answer, "");
        if (asset.amount > uint256(balance) + value) {
            expectRevert(expected, toError(""));
        } else {
            expectCall(expected, actionTarget, "", asset.answer, "");
            bytes32 reason = asset.answer.reason;
            if (expected.reverts) {
                expected.result = toError(string(abi.encodePacked(reason)));
            }
        }
        expectCall(expected, actionTarget, abi.encodeCall(IActionBase.executeAction, ("")), answer, abi.encode(empty));
        expectCall(expected, accountsGuard, abi.encodeCall(IAccountsGuard.unLock, ()), answer, "");

        // When: The owner executes the action with any value.
        bytes memory call_ = abi.encode(toActionData(true, address(0), asset), empty, permit, bytes(""), bytes(""));
        vm.record();
        (bool success, bytes memory result) =
            account.call{ value: value }(abi.encodeCall(AccountV4.flashAction, (actionTarget, call_)));

        // Then: The action target gets the amount, or it reverts with the reason of the transfer.
        assertExpected(expected, success, result, 1, asset.amount);
        if (!success) return;

        // And: The account keeps the rest, and only the last action is written.
        assertEq(account.balance, uint256(balance) + value - asset.amount);
        state.lastActionTimestamp = uint32(state.timestamp);
        assertState(state);
    }

    function prove_receive_AcceptsTheNativeToken(State memory state, uint128 balance, uint128 value) public {
        // Given: Any state and balance.
        setState(state);
        vm.deal(account, balance);
        vm.deal(address(this), value);

        // When: Sending the native token.
        vm.record();
        (bool success,) = account.call{ value: value }("");

        // Then: The account has it, and nothing is written.
        assertTrue(success);
        assertEq(account.balance, uint256(balance) + value);
        assertState(state);
    }
}
