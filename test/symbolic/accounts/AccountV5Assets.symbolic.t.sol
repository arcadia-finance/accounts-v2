/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { Account_Symbolic_Test } from "./Account.symbolic.t.sol";
import { AccountErrors } from "../../../src/libraries/Errors.sol";
import { AccountV5 } from "../../../src/accounts/AccountV5.sol";
import { ActionData } from "../../../src/interfaces/IActionBase.sol";
import { CalleeMock } from "./CalleeMock.sol";
import { ERC20 } from "../../../lib/solmate/src/tokens/ERC20.sol";
import { ICreditor } from "../../../src/interfaces/ICreditor.sol";
import { IERC1155 } from "../../../src/interfaces/IERC1155.sol";
import { IERC721 } from "../../../src/interfaces/IERC721.sol";
import { IRegistry } from "../../../src/interfaces/IRegistry.sol";
import { stdError } from "../../../lib/forge-std/src/StdError.sol";
import { Vm } from "../../../lib/forge-std/src/Vm.sol";

/**
 * @notice Symbolic tests for the assets of the contract "AccountV5".
 */
/// forge-config: default.symbolic.max_depth = 100000
contract AccountV5Assets_Symbolic_Test is Account_Symbolic_Test {
    /* //////////////////////////////////////////////////////////////
                                CONSTANTS
    ////////////////////////////////////////////////////////////// */

    uint256 internal constant ERC20_STORED_SLOT = 5;
    uint256 internal constant ERC721_STORED_SLOT = 6;
    uint256 internal constant ERC1155_STORED_SLOT = 7;
    uint256 internal constant ERC721_IDS_SLOT = 8;
    uint256 internal constant ERC1155_IDS_SLOT = 9;

    /* //////////////////////////////////////////////////////////////
                                 STRUCTS
    ////////////////////////////////////////////////////////////// */

    struct Asset {
        uint256 id;
        uint256 amount;
        uint256 assetType;
        uint256 balance;
        uint256 storedId;
        bool returnsWord;
        uint256 word;
    }

    struct Stored {
        address[4] addresses;
        uint256[4] ids;
        uint256 length;
        uint256 index;
        uint256 id;
        uint256 balance;
        uint256 amount;
    }

    struct Deposit {
        State state;
        uint256[3] lengths;
        address caller;
        bool isOwner;
        Revert[5] answers;
    }

    struct Withdrawal {
        State state;
        bool withCreditor;
        address caller;
        bool isOwner;
        uint256 openPosition;
        uint256 collateralValue;
        Revert[6] answers;
    }

    struct Bid {
        State state;
        address caller;
        bool isLiquidator;
        address bidder;
        bool isOwned;
        Revert[6] answers;
    }

    /* //////////////////////////////////////////////////////////////
                             TEST CONTRACTS
    ////////////////////////////////////////////////////////////// */

    address internal recipient;
    address internal token;

    /* //////////////////////////////////////////////////////////////
                                  SETUP
    ////////////////////////////////////////////////////////////// */

    function setUp() public override {
        super.setUp();
        recipient = address(new CalleeMock(address(calls)));
        token = address(new CalleeMock(address(calls)));
        account = address(new AccountV5(factory, accountsGuard, address(0)));
    }

    /* //////////////////////////////////////////////////////////////
                              HELPER FUNCTIONS
    ////////////////////////////////////////////////////////////// */

    function toArray(address value) internal pure returns (address[] memory values) {
        values = new address[](1);
        values[0] = value;
    }

    function toArray(uint256 value) internal pure returns (uint256[] memory values) {
        values = new uint256[](1);
        values[0] = value;
    }

    function toArray(address first, address second) internal pure returns (address[] memory values) {
        values = new address[](2);
        values[0] = first;
        values[1] = second;
    }

    function toArray(uint256 first, uint256 second) internal pure returns (uint256[] memory values) {
        values = new uint256[](2);
        values[0] = first;
        values[1] = second;
    }

    function setErc20(State memory state, uint256 balance) internal returns (Stored memory stored) {
        // Stages an ERC20 that is stored when its balance is not zero.
        stored.balance = balance;
        if (balance > 0) stored.length = 1;
        if (balance > 0) stored.addresses[0] = token;
        setStored(state, stored, 1);
    }

    function toLength(uint256 length, uint256 maximum) internal pure returns (uint256 length_) {
        // Stages a length of at most the maximum.
        vm.assume(length <= maximum);
        while (length_ < length) ++length_;
    }

    function addTransfer(Asset memory asset, Revert memory answer) internal {
        // Stages the answer to the transfer of the token.
        if (asset.returnsWord) addAnswer(answer, abi.encode(asset.word));
        else addAnswer(answer, "");
    }

    function balanceSlot(Asset memory asset) internal view returns (bytes32) {
        if (asset.assetType == 1) return erc20BalanceSlot(token);
        return erc1155BalanceSlot(token, asset.id);
    }

    function toDepositRevert(Asset memory asset, Revert memory answer) internal pure returns (bytes memory) {
        if (asset.assetType == 1) {
            if (asset.id != 0) return abi.encodeWithSelector(AccountErrors.InvalidERC20Id.selector);
            if (answer.reverts || (asset.returnsWord && asset.word != 1)) {
                return toError("TRANSFER_FROM_FAILED");
            }
            return "";
        }
        if (asset.assetType == 2 && asset.amount != 1) {
            return abi.encodeWithSelector(AccountErrors.InvalidERC721Amount.selector);
        }
        if (asset.assetType == 0 || asset.assetType > 3) {
            return abi.encodeWithSelector(AccountErrors.UnknownAssetType.selector);
        }
        if (answer.reverts) return abi.encode(answer.reason);
        return "";
    }

    function toDepositCall(Asset memory asset) internal view returns (bytes memory) {
        if (asset.assetType == 1) return abi.encodeCall(ERC20.transferFrom, (address(this), account, asset.amount));
        if (asset.assetType == 2) {
            return abi.encodeCall(IERC721.safeTransferFrom, (address(this), account, asset.id));
        }
        return abi.encodeCall(IERC1155.safeTransferFrom, (address(this), account, asset.id, asset.amount, ""));
    }

    function depositAsset(Deposit memory deposit, Asset memory asset) internal {
        // Stages the state and the deposit, and asserts its first failing check or its writes and calls.
        State memory state = deposit.state;
        Revert[5] memory answers = deposit.answers;
        uint256[3] memory lengths = deposit.lengths;
        state.registry = registry;
        deposit.caller = setOwner(state, deposit.caller, deposit.isOwner);
        setState(state);
        for (uint256 i; i < 3; ++i) {
            vm.assume(lengths[i] <= type(uint64).max);
            if (asset.assetType == i + 1) lengths[i] = toLength(lengths[i], 2);
            vm.store(account, bytes32(ERC20_STORED_SLOT + i), bytes32(lengths[i]));
        }
        bool isNew = asset.amount > 0 && (asset.assetType == 2 || asset.balance == 0);
        bytes32[] memory others = new bytes32[](5);
        if (isNew && asset.assetType > 0 && asset.assetType <= 3) {
            uint256 slot = ERC20_STORED_SLOT + asset.assetType - 1;
            others[1] = bytes32(slot);
            others[2] = elementSlot(slot, lengths[asset.assetType - 1]);
            if (asset.assetType > 1) others[3] = bytes32(slot + 2);
            if (asset.assetType > 1) others[4] = elementSlot(slot + 2, lengths[asset.assetType - 1]);
        }
        vm.store(account, bytes32(ERC721_IDS_SLOT), bytes32(lengths[1]));
        vm.store(account, bytes32(ERC1155_IDS_SLOT), bytes32(lengths[2]));
        if (asset.assetType == 1 || asset.assetType == 3) {
            vm.store(account, balanceSlot(asset), bytes32(asset.balance));
        }
        addAnswer(answers[0], "");
        addViewAnswer(
            registry,
            abi.encodeCall(IRegistry.batchGetAssetTypes, (toArray(token))),
            1,
            answers[1],
            abi.encode(toArray(asset.assetType))
        );
        if (asset.amount > 0) addTransfer(asset, answers[2]);
        addAnswer(answers[3], "");
        addAnswer(answers[4], "");

        bytes memory call_ =
            abi.encodeCall(AccountV5.deposit, (toArray(token), toArray(asset.id), toArray(asset.amount)));
        (bool success, bytes memory result) = callAccount(deposit.caller, call_);

        bytes memory expected;
        if (!deposit.isOwner) expected = abi.encodeWithSelector(AccountErrors.OnlyOwner.selector);
        else if (answers[0].reverts) expected = abi.encode(answers[0].reason);
        else if (state.inAuction) expected = abi.encodeWithSelector(AccountErrors.AccountInAuction.selector);
        else if (answers[1].reverts) expected = abi.encode(answers[1].reason);
        else if (asset.amount > 0) expected = toDepositRevert(asset, answers[2]);
        if (expected.length == 0) {
            if (lengths[0] + lengths[1] + lengths[2] + (isNew ? 1 : 0) > 15) {
                expected = abi.encodeWithSelector(AccountErrors.TooManyAssets.selector);
            } else if (answers[3].reverts) {
                expected = abi.encode(answers[3].reason);
            } else if (answers[4].reverts) {
                expected = abi.encode(answers[4].reason);
            }
        }
        assertRevert(success, result, expected);
        if (!success) return;

        uint256 index = 1;
        if (asset.amount > 0) {
            assertCall(1, token, 0, toDepositCall(asset));
            index = 2;
        }
        assertLocked(true, index + 2);
        call_ = abi.encodeCall(
            IRegistry.batchProcessDeposit, (state.creditor, toArray(token), toArray(asset.id), toArray(asset.amount))
        );
        assertCall(index, registry, 0, call_);
        assertTransfers(address(this), account, asset);

        if (asset.amount > 0 && asset.assetType != 2) {
            others[0] = balanceSlot(asset);
            unchecked {
                assertEq(uint256(vm.load(account, others[0])), asset.balance + asset.amount);
            }
        }
        if (isNew) {
            uint256 length = lengths[asset.assetType - 1];
            assertEq(uint256(vm.load(account, others[1])), length + 1);
            assertEq(vm.load(account, others[2]), toWord(token));
            if (asset.assetType > 1) {
                assertEq(uint256(vm.load(account, others[3])), length + 1);
                assertEq(uint256(vm.load(account, others[4])), asset.id);
            }
        }
        assertState(state, others);
    }

    function setStored(Asset memory asset) internal returns (Assets memory assets) {
        // Stages the token as the only stored asset of every type, with its id and balance.
        assets.addresses = [token, token, token];
        assets.ids = [0, asset.storedId, asset.id];
        assets.amounts = [asset.balance, 1, asset.balance];
        setAssets(assets);
    }

    function toRemaining(Assets memory assets, uint256 removed)
        internal
        pure
        returns (address[] memory addresses, uint256[] memory ids, uint256[] memory amounts)
    {
        if (removed == 3) return toArrays(assets);
        addresses = new address[](2);
        ids = new uint256[](2);
        amounts = new uint256[](2);
        uint256 index;
        for (uint256 i; i < 3; ++i) {
            if (i == removed) continue;
            addresses[index] = assets.addresses[i];
            ids[index] = assets.ids[i];
            amounts[index] = assets.amounts[i];
            ++index;
        }
    }

    function toWithdrawRevert(Asset memory asset, Revert memory answer) internal pure returns (bytes memory) {
        if (asset.assetType == 1) {
            if (asset.id != 0) return abi.encodeWithSelector(AccountErrors.InvalidERC20Id.selector);
            if (asset.amount > asset.balance) return stdError.arithmeticError;
            if (answer.reverts || (asset.returnsWord && asset.word != 1)) {
                return toError("TRANSFER_FAILED");
            }
            return "";
        }
        if (asset.assetType == 2) {
            if (asset.amount != 1) return abi.encodeWithSelector(AccountErrors.InvalidERC721Amount.selector);
            if (asset.id != asset.storedId) return abi.encodeWithSelector(AccountErrors.UnknownAsset.selector);
        } else if (asset.assetType == 3) {
            if (asset.amount > asset.balance) return stdError.arithmeticError;
        } else {
            return abi.encodeWithSelector(AccountErrors.UnknownAssetType.selector);
        }
        if (answer.reverts) return abi.encode(answer.reason);
        return "";
    }

    function toWithdrawCall(Asset memory asset, address to) internal view returns (bytes memory) {
        if (asset.assetType == 1) return abi.encodeCall(ERC20.transfer, (to, asset.amount));
        if (asset.assetType == 2) return abi.encodeCall(IERC721.safeTransferFrom, (account, to, asset.id));
        return abi.encodeCall(IERC1155.safeTransferFrom, (account, to, asset.id, asset.amount, ""));
    }

    function assertWithdrawn(State memory state, Asset memory asset) internal view returns (uint256 removed) {
        removed = 3;
        bytes32[] memory others = new bytes32[](5);
        if (asset.amount > 0) {
            if (asset.assetType != 2) {
                others[0] = balanceSlot(asset);
                assertEq(uint256(vm.load(account, others[0])), asset.balance - asset.amount);
            }
            if (asset.assetType == 2 || asset.balance == asset.amount) removed = asset.assetType - 1;
        }
        if (removed < 3) {
            others[1] = bytes32(ERC20_STORED_SLOT + removed);
            others[2] = elementSlot(ERC20_STORED_SLOT + removed, 0);
            if (removed > 0) others[3] = bytes32(ERC20_STORED_SLOT + removed + 2);
            if (removed > 0) others[4] = elementSlot(ERC20_STORED_SLOT + removed + 2, 0);
            for (uint256 i = 1; i < (removed > 0 ? 5 : 3); ++i) {
                assertEq(vm.load(account, others[i]), 0);
            }
        }
        assertState(state, others);
    }

    function setStored(State memory state, Stored memory stored, uint256 assetType) internal {
        // Stages up to four different stored assets of one type, for an owner without a creditor.
        state.inAuction = false;
        state.registry = registry;
        state.owner = address(this);
        state.creditor = address(0);
        setState(state);
        uint256 length = toLength(stored.length, 4);
        stored.length = length;
        uint256 slot = ERC20_STORED_SLOT + assetType - 1;
        vm.store(account, bytes32(slot), bytes32(length));
        if (assetType > 1) vm.store(account, bytes32(slot + 2), bytes32(length));
        for (uint256 i; i < 4; ++i) {
            if (i >= length) stored.addresses[i] = address(0);
            if (i >= length || assetType == 1) stored.ids[i] = 0;
            vm.store(account, elementSlot(slot, i), toWord(stored.addresses[i]));
            if (assetType > 1) vm.store(account, elementSlot(slot + 2, i), bytes32(stored.ids[i]));
        }
        if (assetType == 1) vm.store(account, erc20BalanceSlot(token), bytes32(stored.balance));
        if (assetType == 3) vm.store(account, erc1155BalanceSlot(token, stored.id), bytes32(stored.balance));
    }

    function placeAsset(Stored memory stored, uint256 assetType) internal view {
        // Stages the asset of the call at any place of its list, and only there.
        stored.length = toLength(stored.length, 4);
        vm.assume(stored.length > 0);
        stored.index = toLength(stored.index, stored.length - 1);
        if (assetType == 1) stored.id = 0;
        for (uint256 i; i < stored.length; ++i) {
            if (i == stored.index) {
                stored.addresses[i] = token;
                stored.ids[i] = stored.id;
            } else if (assetType == 1) {
                vm.assume(stored.addresses[i] != token);
            } else if (stored.addresses[i] == token) {
                vm.assume(stored.ids[i] != stored.id);
            }
        }
    }

    function assertStored(State memory state, Stored memory stored, uint256 assetType) internal view {
        uint256 slot = ERC20_STORED_SLOT + assetType - 1;
        bytes32[] memory others = new bytes32[](11);
        others[0] = bytes32(slot);
        if (assetType > 1) others[1] = bytes32(slot + 2);
        assertEq(uint256(vm.load(account, bytes32(slot))), stored.length);
        if (assetType > 1) assertEq(uint256(vm.load(account, bytes32(slot + 2))), stored.length);
        for (uint256 i; i < 4; ++i) {
            others[2 + 2 * i] = elementSlot(slot, i);
            assertEq(vm.load(account, others[2 + 2 * i]), toWord(stored.addresses[i]));
            if (assetType == 1) continue;
            others[3 + 2 * i] = elementSlot(slot + 2, i);
            assertEq(uint256(vm.load(account, others[3 + 2 * i])), stored.ids[i]);
        }
        if (assetType == 1) others[10] = erc20BalanceSlot(token);
        if (assetType == 3) others[10] = erc1155BalanceSlot(token, stored.id);
        if (assetType != 2) assertEq(uint256(vm.load(account, others[10])), stored.balance);
        assertState(state, others);
    }

    function withdrawStored(State memory state, Stored memory stored, uint256 assetType) internal {
        placeAsset(stored, assetType);
        setStored(state, stored, assetType);
        Revert memory answer;
        addAnswer(answer, "");
        addAnswer(answer, abi.encode(toArray(assetType)));
        addAnswer(answer, "");
        addAnswer(answer, "");
        bytes memory call_ =
            abi.encodeCall(AccountV5.withdraw, (toArray(token), toArray(stored.id), toArray(stored.amount)));
        (bool success,) = callAccount(address(this), call_);
        assertTrue(success);
        state.lastActionTimestamp = uint32(state.timestamp);
        stored.balance -= stored.amount;
        if (assetType == 2 || stored.balance == 0) {
            uint256 last = stored.length - 1;
            stored.addresses[stored.index] = stored.addresses[last];
            stored.ids[stored.index] = stored.ids[last];
            stored.addresses[last] = address(0);
            stored.ids[last] = 0;
            stored.length = last;
        }
        assertStored(state, stored, assetType);
    }

    function assertTransfers(address from, address to, Asset memory asset) internal view {
        Vm.Log[] memory logs = vm.getRecordedLogs();
        assertEq(logs.length, 1);
        bytes memory data =
            abi.encode(toArray(token), toArray(asset.id), toArray(asset.amount), toArray(asset.assetType));
        assertLog(logs[0], account, AccountV5.Transfers.selector, from, to, data);
    }

    function withdrawAsset(Withdrawal memory withdrawal, Asset memory asset) internal {
        // Stages the state and the withdrawal, and asserts its first failing check or its writes and calls.
        State memory state = withdrawal.state;
        Revert[6] memory answers = withdrawal.answers;
        vm.assume(asset.balance > 0);
        state.registry = registry;
        if (withdrawal.withCreditor) state.creditor = creditor;
        else state.creditor = address(0);
        withdrawal.caller = setOwner(state, withdrawal.caller, withdrawal.isOwner);
        setState(state);
        Assets memory assets = setStored(asset);
        addAnswer(answers[0], "");
        addAnswer(answers[1], abi.encode(toArray(asset.assetType)));
        if (asset.amount > 0) addTransfer(asset, answers[2]);
        addAnswer(answers[3], "");

        uint256 length = asset.amount > 0 ? 3 : 2;
        bytes memory call_ = abi.encodeCall(ICreditor.getOpenPosition, (account));
        addViewAnswer(creditor, call_, length, answers[4], abi.encode(withdrawal.openPosition));
        uint256 removed = 3;
        if (asset.amount > 0) {
            if (asset.assetType == 1 && asset.balance == asset.amount) removed = 0;
            if (asset.assetType == 2) removed = 1;
            if (asset.assetType == 3 && asset.balance == asset.amount) removed = 2;
            unchecked {
                if (asset.assetType == 1) assets.amounts[0] -= asset.amount;
                if (asset.assetType == 3) assets.amounts[2] -= asset.amount;
            }
        }
        ActionData memory data;
        (data.assets, data.assetIds, data.assetAmounts) = toRemaining(assets, removed);
        call_ = abi.encodeCall(
            IRegistry.getCollateralValue,
            (state.numeraire, state.creditor, data.assets, data.assetIds, data.assetAmounts)
        );
        addViewAnswer(registry, call_, length, answers[5], abi.encode(withdrawal.collateralValue));

        call_ = abi.encodeCall(AccountV5.withdraw, (toArray(token), toArray(asset.id), toArray(asset.amount)));
        (bool success, bytes memory result) = callAccount(withdrawal.caller, call_);

        bytes memory expected;
        if (!withdrawal.isOwner) expected = abi.encodeWithSelector(AccountErrors.OnlyOwner.selector);
        else if (answers[0].reverts) expected = abi.encode(answers[0].reason);
        else if (state.inAuction) expected = abi.encodeWithSelector(AccountErrors.AccountInAuction.selector);
        else if (answers[1].reverts) expected = abi.encode(answers[1].reason);
        else if (asset.amount > 0) expected = toWithdrawRevert(asset, answers[2]);
        if (expected.length == 0) {
            if (withdrawal.withCreditor && answers[4].reverts) {
                expected = abi.encode(answers[4].reason);
            } else if (withdrawal.withCreditor && withdrawal.openPosition > type(uint256).max - state.minimumMargin) {
                expected = stdError.arithmeticError;
            } else if (withdrawal.withCreditor && withdrawal.openPosition > 0 && answers[5].reverts) {
                expected = abi.encode(answers[5].reason);
            } else if (
                withdrawal.withCreditor && withdrawal.openPosition > 0
                    && withdrawal.collateralValue < withdrawal.openPosition + state.minimumMargin
            ) {
                expected = abi.encodeWithSelector(AccountErrors.AccountUnhealthy.selector);
            } else if (answers[3].reverts) {
                expected = abi.encode(answers[3].reason);
            }
        }
        assertRevert(success, result, expected);
        if (!success) return;

        assertLocked(false, length + 1);
        call_ = abi.encodeCall(
            IRegistry.batchProcessWithdrawal, (state.creditor, toArray(token), toArray(asset.id), toArray(asset.amount))
        );
        assertCall(1, registry, 0, call_);
        if (asset.amount > 0) assertCall(2, token, 0, toWithdrawCall(asset, address(this)));
        assertTransfers(account, address(this), asset);

        state.lastActionTimestamp = uint32(state.timestamp);
        assertEq(assertWithdrawn(state, asset), removed);
    }

    function bidOnAsset(Bid memory bid, Asset memory asset) internal {
        // Stages the state and the bid, and asserts its first failing check or its writes and calls.
        State memory state = bid.state;
        Revert[6] memory answers = bid.answers;
        state.registry = registry;
        if (bid.isLiquidator) state.liquidator = address(this);
        if (bid.isLiquidator) bid.caller = address(this);
        else vm.assume(bid.caller != state.liquidator);
        setState(state);
        setStored(asset);
        uint256 amount = asset.amount;
        uint256 balance = asset.balance;
        if (asset.assetType == 2) balance = bid.isOwned ? 1 : 0;
        if (asset.amount > balance) asset.amount = balance;
        addAnswer(answers[0], "");
        bytes memory call_ = abi.encodeCall(IRegistry.batchGetAssetTypes, (toArray(token)));
        addViewAnswer(registry, call_, 1, answers[1], abi.encode(toArray(asset.assetType)));
        call_ = abi.encodeCall(IERC721.ownerOf, (asset.id));
        if (bid.isOwned) addViewAnswer(token, call_, 1, answers[2], abi.encode(account));
        else addViewAnswer(token, call_, 1, answers[2], abi.encode(bid.bidder));
        vm.assume(bid.bidder != account);
        addAnswer(answers[3], abi.encode(toArray(asset.assetType)));
        if (asset.amount > 0) addTransfer(asset, answers[4]);
        addAnswer(answers[5], "");

        call_ = abi.encodeCall(AccountV5.auctionBid, (toArray(token), toArray(asset.id), toArray(amount), bid.bidder));
        (bool success, bytes memory result) = callAccount(bid.caller, call_);

        bytes memory expected;
        if (!bid.isLiquidator) {
            expected = abi.encodeWithSelector(AccountErrors.OnlyLiquidator.selector);
        } else if (answers[0].reverts) {
            expected = abi.encode(answers[0].reason);
        } else if (answers[1].reverts) {
            expected = abi.encode(answers[1].reason);
        } else if (amount > 0 && (asset.assetType == 0 || asset.assetType > 3)) {
            expected = abi.encodeWithSelector(AccountErrors.UnknownAssetType.selector);
        } else if (amount > 0 && asset.assetType == 2 && answers[2].reverts) {
            expected = abi.encode(answers[2].reason);
        } else if (answers[3].reverts) {
            expected = abi.encode(answers[3].reason);
        } else if (asset.amount > 0) {
            expected = toWithdrawRevert(asset, answers[4]);
        }
        if (expected.length == 0 && answers[5].reverts) expected = abi.encode(answers[5].reason);
        assertRevert(success, result, expected);
        if (!success) return;

        assertEq(keccak256(result), keccak256(abi.encode(toArray(asset.amount))));
        if (asset.amount == 0) {
            assertLocked(false, 3);
            call_ = abi.encodeCall(
                IRegistry.batchProcessWithdrawal, (state.creditor, new address[](0), new uint256[](0), new uint256[](0))
            );
            assertEq(vm.getRecordedLogs().length, 0);
        } else {
            assertLocked(false, 4);
            call_ = abi.encodeCall(
                IRegistry.batchProcessWithdrawal,
                (state.creditor, toArray(token), toArray(asset.id), toArray(asset.amount))
            );
            assertCall(2, token, 0, toWithdrawCall(asset, bid.bidder));
            assertTransfers(account, bid.bidder, asset);
        }
        assertCall(1, registry, 0, call_);

        assertWithdrawn(state, asset);
    }

    /* //////////////////////////////////////////////////////////////
                                  TESTS
    ////////////////////////////////////////////////////////////// */

    function prove_generateAssetData_ListsEveryStoredAssetWithItsIdAndBalance(
        uint256[3] memory lengths,
        address[6] memory addresses,
        uint256[6] memory ids,
        uint256[6] memory balances
    ) public {
        // Given: At most two stored assets of every type, with any contract, id and balance.
        for (uint256 i; i < 3; ++i) {
            lengths[i] = toLength(lengths[i], 2);
            vm.store(account, bytes32(ERC20_STORED_SLOT + i), bytes32(lengths[i]));
            if (i > 0) vm.store(account, bytes32(ERC20_STORED_SLOT + i + 2), bytes32(lengths[i]));
            for (uint256 j; j < lengths[i]; ++j) {
                uint256 k = 2 * i + j;
                vm.store(account, elementSlot(ERC20_STORED_SLOT + i, j), toWord(addresses[k]));
                if (i > 0) vm.store(account, elementSlot(ERC20_STORED_SLOT + i + 2, j), bytes32(ids[k]));
                if (i == 0) vm.store(account, erc20BalanceSlot(addresses[k]), bytes32(balances[k]));
                if (i == 2) vm.store(account, erc1155BalanceSlot(addresses[k], ids[k]), bytes32(balances[k]));
            }
        }

        // When: Getting the assets.
        (bool success, bytes memory result) = account.staticcall(abi.encodeCall(AccountV5.generateAssetData, ()));

        // Then: The ERC20s come first, then the ERC721s and the ERC1155s, in stored order.
        assertTrue(success);
        ActionData memory data;
        (data.assets, data.assetIds, data.assetAmounts) = abi.decode(result, (address[], uint256[], uint256[]));
        uint256 index;
        for (uint256 i; i < 3; ++i) {
            for (uint256 j; j < lengths[i]; ++j) {
                uint256 k = 2 * i + j;
                assertEq(data.assets[index], addresses[k]);
                assertEq(data.assetIds[index], i == 0 ? 0 : ids[k]);
                bytes32 amount = bytes32(uint256(1));
                if (i == 0) amount = vm.load(account, erc20BalanceSlot(addresses[k]));
                if (i == 2) amount = vm.load(account, erc1155BalanceSlot(addresses[k], ids[k]));
                assertEq(bytes32(data.assetAmounts[index]), amount);
                ++index;
            }
        }
        assertEq(data.assets.length, index);
        assertEq(data.assetIds.length, index);
        assertEq(data.assetAmounts.length, index);
    }

    function prove_deposit_StoresAnERC20Once(Deposit memory deposit, Asset memory asset) public {
        // Given: Any state, any amount and stored balance of an ERC20, at most two stored ERC20s.
        asset.assetType = 1;
        vm.assume(asset.amount > 0);

        // When: Any caller deposits the ERC20.
        // Then: It reverts at its first failing check, else the balance grows.
        depositAsset(deposit, asset);
    }

    function prove_deposit_StoresAnERC721(Deposit memory deposit, Asset memory asset) public {
        // Given: Any state, any id and amount of an ERC721, at most two stored ERC721s.
        asset.assetType = 2;
        vm.assume(asset.amount > 0);

        // When: Any caller deposits the ERC721.
        // Then: It reverts at its first failing check, else the ERC721 is added to the list.
        depositAsset(deposit, asset);
    }

    function prove_deposit_StoresAnERC1155Once(Deposit memory deposit, Asset memory asset) public {
        // Given: Any state, any id, amount and stored balance of an ERC1155, at most two stored.
        asset.assetType = 3;
        vm.assume(asset.amount > 0);

        // When: Any caller deposits the ERC1155.
        // Then: It reverts at its first failing check, else the balance grows.
        depositAsset(deposit, asset);
    }

    function prove_deposit_RevertsForAnUnknownAssetType(Deposit memory deposit, Asset memory asset) public {
        // Given: Any state, and an asset of another type than an ERC20, ERC721 or ERC1155.
        vm.assume(asset.assetType == 0 || asset.assetType > 3);
        vm.assume(asset.amount > 0);

        // When: Any caller deposits the asset.
        // Then: It reverts at its first failing check.
        depositAsset(deposit, asset);
    }

    function prove_deposit_StoresNothingForAnAmountOfZero(Deposit memory deposit, Asset memory asset) public {
        // Given: Any state, and an amount of zero of an asset with any type.
        asset.amount = 0;

        // When: Any caller deposits the asset.
        // Then: It reverts at its first failing check, else nothing is written.
        depositAsset(deposit, asset);
    }

    function prove_deposit_StoresAnERC20OfTwoAmountsOnce(State memory state, uint256[2] memory amounts, uint256 balance)
        public
    {
        // Given: An ERC20 with any stored balance and two amounts, their sum below 2^256.
        uint256 sum;
        unchecked {
            sum = balance + amounts[0];
            vm.assume(sum >= balance);
            sum += amounts[1];
            vm.assume(sum >= amounts[1]);
        }
        Stored memory stored = setErc20(state, balance);
        Revert memory answer;
        addAnswer(answer, "");
        bytes memory call_ = abi.encodeCall(IRegistry.batchGetAssetTypes, (toArray(token, token)));
        addViewAnswer(registry, call_, 1, answer, abi.encode(toArray(1, 1)));
        for (uint256 i; i < 4; ++i) {
            addAnswer(answer, "");
        }

        // When: The owner deposits both amounts, zero or not, in one call.
        call_ = abi.encodeCall(
            AccountV5.deposit, (toArray(token, token), toArray(0, 0), toArray(amounts[0], amounts[1]))
        );
        (bool success,) = callAccount(address(this), call_);

        // Then: Every amount above zero is transferred.
        assertTrue(success);
        uint256 index = 1;
        for (uint256 i; i < 2; ++i) {
            if (amounts[i] == 0) continue;
            assertCall(index, token, 0, abi.encodeCall(ERC20.transferFrom, (address(this), account, amounts[i])));
            ++index;
        }
        assertLocked(true, index + 2);

        // And: It is stored once, with the sum of the balance and the amounts.
        stored.balance = sum;
        if (stored.balance > 0) stored.length = 1;
        if (stored.balance > 0) stored.addresses[0] = token;
        assertStored(state, stored, 1);
    }

    function prove_deposit_withdraw_WithoutAssetsTransferNothing(State memory state, bool isDeposit) public {
        // Given: Any state without a creditor and an auction, and answers that do not revert.
        state.inAuction = false;
        state.registry = registry;
        state.owner = address(this);
        state.creditor = address(0);
        setState(state);
        uint256[] memory none = new uint256[](0);
        Revert memory answer;
        addAnswer(answer, "");
        bytes memory call_ = abi.encodeCall(IRegistry.batchGetAssetTypes, (new address[](0)));
        if (isDeposit) addViewAnswer(registry, call_, 1, answer, abi.encode(none));
        addAnswer(answer, abi.encode(none));
        addAnswer(answer, "");

        // When: The owner deposits or withdraws no assets.
        if (isDeposit) call_ = abi.encodeCall(AccountV5.deposit, (new address[](0), none, none));
        else call_ = abi.encodeCall(AccountV5.withdraw, (new address[](0), none, none));
        (bool success,) = callAccount(address(this), call_);

        // Then: Only the registry is called, and nothing is emitted.
        assertTrue(success);
        assertLocked(isDeposit, 3);
        if (isDeposit) {
            call_ = abi.encodeCall(IRegistry.batchProcessDeposit, (address(0), new address[](0), none, none));
        } else {
            call_ = abi.encodeCall(IRegistry.batchProcessWithdrawal, (address(0), new address[](0), none, none));
        }
        assertCall(1, registry, 0, call_);
        assertEq(vm.getRecordedLogs().length, 0);
        if (!isDeposit) state.lastActionTimestamp = uint32(state.timestamp);
        assertState(state);
    }

    function prove_withdraw_OfAnERC20EndsWithAHealthCheck(Withdrawal memory withdrawal, Asset memory asset) public {
        // Given: Any state, a creditor or none, any amount and stored balance of an ERC20.
        asset.assetType = 1;
        vm.assume(asset.amount > 0);

        // When: Any caller withdraws the ERC20.
        // Then: It reverts at its first failing check, else the balance falls.
        withdrawAsset(withdrawal, asset);
    }

    function prove_withdraw_OfAnERC721EndsWithAHealthCheck(Withdrawal memory withdrawal, Asset memory asset) public {
        // Given: Any state, a creditor or none, any id and amount of an ERC721.
        asset.assetType = 2;
        vm.assume(asset.amount > 0);

        // When: Any caller withdraws the ERC721.
        // Then: It reverts at its first failing check, else the ERC721 leaves its list.
        withdrawAsset(withdrawal, asset);
    }

    function prove_withdraw_OfAnERC1155EndsWithAHealthCheck(Withdrawal memory withdrawal, Asset memory asset) public {
        // Given: Any state, a creditor or none, any amount and stored balance of an ERC1155.
        asset.assetType = 3;
        vm.assume(asset.amount > 0);

        // When: Any caller withdraws the ERC1155.
        // Then: It reverts at its first failing check, else the balance falls.
        withdrawAsset(withdrawal, asset);
    }

    function prove_withdraw_RevertsForAnUnknownAssetType(Withdrawal memory withdrawal, Asset memory asset) public {
        // Given: Any state, and an asset of another type than an ERC20, ERC721 or ERC1155.
        vm.assume(asset.assetType == 0 || asset.assetType > 3);
        vm.assume(asset.amount > 0);

        // When: Any caller withdraws the asset.
        // Then: It reverts at its first failing check.
        withdrawAsset(withdrawal, asset);
    }

    function prove_withdraw_OfAnAmountOfZeroEndsWithAHealthCheck(Withdrawal memory withdrawal, Asset memory asset)
        public
    {
        // Given: Any state, and an amount of zero of an asset with any type.
        asset.amount = 0;

        // When: Any caller withdraws the asset.
        // Then: It reverts at its first failing check, else only the last action is written.
        withdrawAsset(withdrawal, asset);
    }

    function prove_withdraw_RemovesAnERC20FromAnyPlaceOfItsList(State memory state, Stored memory stored) public {
        // Given: At most four different stored ERC20s, one of which has any balance.
        vm.assume(stored.balance > 0);
        vm.assume(stored.amount > 0);
        vm.assume(stored.amount <= stored.balance);

        // When: The owner withdraws an amount of it.
        // Then: At a balance of zero the last of the list takes its place, else the list stays.
        withdrawStored(state, stored, 1);
    }

    function prove_withdraw_RemovesAnERC721FromAnyPlaceOfItsList(State memory state, Stored memory stored) public {
        // Given: At most four different stored ERC721s.
        stored.balance = 1;
        stored.amount = 1;

        // When: The owner withdraws one of them.
        // Then: The last of the list takes its place.
        withdrawStored(state, stored, 2);
    }

    function prove_withdraw_RemovesAnERC1155FromAnyPlaceOfItsList(State memory state, Stored memory stored) public {
        // Given: At most four different stored ERC1155s, one of which has any balance.
        vm.assume(stored.balance > 0);
        vm.assume(stored.amount > 0);
        vm.assume(stored.amount <= stored.balance);

        // When: The owner withdraws an amount of it.
        // Then: At a balance of zero the last of the list takes its place, else the list stays.
        withdrawStored(state, stored, 3);
    }

    function prove_withdraw_RevertsForAnERC721ThatIsNotInItsList(State memory state, Stored memory stored) public {
        // Given: At most four stored ERC721s, and another ERC721.
        stored.length = toLength(stored.length, 4);
        for (uint256 i; i < stored.length; ++i) {
            if (stored.addresses[i] == token) vm.assume(stored.ids[i] != stored.id);
        }
        setStored(state, stored, 2);
        Revert memory answer;
        addAnswer(answer, "");
        addAnswer(answer, abi.encode(toArray(2)));

        // When: The owner withdraws the other one.
        bytes memory call_ = abi.encodeCall(AccountV5.withdraw, (toArray(token), toArray(stored.id), toArray(1)));
        (bool success, bytes memory result) = callAccount(address(this), call_);

        // Then: It reverts.
        assertFalse(success);
        assertEq(result, abi.encodeWithSelector(AccountErrors.UnknownAsset.selector));
    }

    function prove_auctionBid_CapsAnERC20AtItsBalance(Bid memory bid, Asset memory asset) public {
        // Given: Any state, any amount and stored balance of an ERC20.
        asset.assetType = 1;
        vm.assume(asset.amount > 0);

        // When: Any caller bids on the ERC20 for a bidder.
        // Then: It reverts at its first failing check, else the bidder gets up to the balance.
        bidOnAsset(bid, asset);
    }

    function prove_auctionBid_TransfersAnERC721ThatTheAccountOwns(Bid memory bid, Asset memory asset) public {
        // Given: Any state, any id and amount of an ERC721, owned by the account or not.
        asset.assetType = 2;
        vm.assume(asset.amount > 0);

        // When: Any caller bids on the ERC721 for a bidder.
        // Then: It reverts at its first failing check, else the bidder gets one that is owned.
        bidOnAsset(bid, asset);
    }

    function prove_auctionBid_CapsAnERC1155AtItsBalance(Bid memory bid, Asset memory asset) public {
        // Given: Any state, any id, amount and stored balance of an ERC1155.
        asset.assetType = 3;
        vm.assume(asset.amount > 0);

        // When: Any caller bids on the ERC1155 for a bidder.
        // Then: It reverts at its first failing check, else the bidder gets up to the balance.
        bidOnAsset(bid, asset);
    }

    function prove_auctionBid_RevertsForAnUnknownAssetType(Bid memory bid, Asset memory asset) public {
        // Given: Any state, and an asset of another type than an ERC20, ERC721 or ERC1155.
        vm.assume(asset.assetType == 0 || asset.assetType > 3);
        vm.assume(asset.amount > 0);

        // When: Any caller bids on the asset for a bidder.
        // Then: It reverts at its first failing check.
        bidOnAsset(bid, asset);
    }

    function prove_auctionBid_TransfersNothingForAnAmountOfZero(Bid memory bid, Asset memory asset) public {
        // Given: Any state, and an amount of zero of an asset with any type.
        asset.amount = 0;

        // When: Any caller bids on the asset for a bidder.
        // Then: It reverts at its first failing check, else nothing is transferred.
        bidOnAsset(bid, asset);
    }

    function prove_withdraw_RemovesAnERC20OfTwoAmountsOnce(
        State memory state,
        uint256[2] memory amounts,
        uint256 balance
    ) public {
        // Given: An ERC20 with any stored balance, and answers that do not revert.
        Stored memory stored = setErc20(state, balance);
        Revert memory answer;
        addAnswer(answer, "");
        addAnswer(answer, abi.encode(toArray(1, 1)));
        for (uint256 i; i < 3; ++i) {
            addAnswer(answer, "");
        }

        // When: The owner withdraws two amounts of it, zero or not, in one call.
        bytes memory call_ = abi.encodeCall(
            AccountV5.withdraw, (toArray(token, token), toArray(0, 0), toArray(amounts[0], amounts[1]))
        );
        (bool success, bytes memory result) = callAccount(address(this), call_);

        // Then: It reverts exactly when the amounts are above the balance.
        bool reverts = amounts[0] > balance;
        if (!reverts) reverts = amounts[1] > balance - amounts[0];
        assertRevert(success, result, reverts ? stdError.arithmeticError : bytes(""));
        if (!success) return;

        // And: Else every amount above zero is transferred.
        uint256 index = 2;
        for (uint256 i; i < 2; ++i) {
            if (amounts[i] == 0) continue;
            assertCall(index, token, 0, abi.encodeCall(ERC20.transfer, (address(this), amounts[i])));
            ++index;
        }
        assertLocked(false, index + 1);

        // And: The balance falls by the amounts, and the ERC20 leaves its list exactly at zero.
        state.lastActionTimestamp = uint32(state.timestamp);
        stored.balance = balance - amounts[0] - amounts[1];
        if (stored.balance == 0) stored.length = 0;
        if (stored.balance == 0) stored.addresses[0] = address(0);
        assertStored(state, stored, 1);
    }

    function prove_auctionBid_LeavesOutTheAssetsWithoutAnAmountOrABalance(
        State memory state,
        uint256[2] memory ids,
        uint256[2] memory amounts,
        uint256[2] memory balances
    ) public {
        // Given: Two ERC1155s with any ids and stored balances, and answers that do not revert.
        state.liquidator = address(this);
        state.registry = registry;
        setState(state);
        address[2] memory tokens = [token, recipient];
        for (uint256 i; i < 2; ++i) {
            uint256 slot = ERC1155_STORED_SLOT + 2 * i;
            vm.store(account, bytes32(slot), bytes32(uint256(2)));
            for (uint256 j; j < 2; ++j) {
                vm.store(account, elementSlot(slot, j), i == 0 ? toWord(tokens[j]) : bytes32(ids[j]));
            }
            vm.store(account, erc1155BalanceSlot(tokens[i], ids[i]), bytes32(balances[i]));
        }
        Revert memory answer;
        addAnswer(answer, "");
        bytes memory call_ = abi.encodeCall(IRegistry.batchGetAssetTypes, (toArray(token, recipient)));
        addViewAnswer(registry, call_, 1, answer, abi.encode(toArray(3, 3)));

        // And: The amounts up to the balances, of which only those above zero are withdrawn.
        uint256[2] memory withdrawn;
        for (uint256 i; i < 2; ++i) {
            withdrawn[i] = amounts[i];
            if (amounts[i] > balances[i]) withdrawn[i] = balances[i];
        }
        bool[4] memory isWithdrawn = toFlags([withdrawn[0] > 0, withdrawn[1] > 0, false, false]);
        uint256 length;
        for (uint256 i; i < 2; ++i) {
            if (isWithdrawn[i]) ++length;
        }
        address[] memory addresses = new address[](length);
        uint256[] memory withdrawnIds = new uint256[](length);
        uint256[] memory withdrawals = new uint256[](length);
        uint256 index;
        for (uint256 i; i < 2; ++i) {
            if (!isWithdrawn[i]) continue;
            addresses[index] = tokens[i];
            withdrawnIds[index] = ids[i];
            withdrawals[index] = withdrawn[i];
            ++index;
        }
        addAnswer(answer, abi.encode(toArray(3, 3)));
        for (uint256 i; i < 3; ++i) {
            addAnswer(answer, "");
        }

        // When: The liquidator bids on both for a bidder.
        call_ = abi.encodeCall(
            AccountV5.auctionBid,
            (toArray(token, recipient), toArray(ids[0], ids[1]), toArray(amounts[0], amounts[1]), creditor)
        );
        (bool success, bytes memory result) = callAccount(address(this), call_);

        // Then: The registry and the transfers get only those, and both amounts are returned.
        assertTrue(success);
        assertEq(keccak256(result), keccak256(abi.encode(toArray(withdrawn[0], withdrawn[1]))));
        assertLocked(false, length + 3);
        call_ = abi.encodeCall(IRegistry.batchProcessWithdrawal, (state.creditor, addresses, withdrawnIds, withdrawals));
        assertCall(1, registry, 0, call_);
        for (uint256 i; i < length; ++i) {
            call_ = abi.encodeCall(IERC1155.safeTransferFrom, (account, creditor, withdrawnIds[i], withdrawals[i], ""));
            assertCall(i + 2, addresses[i], 0, call_);
        }
    }

    function prove_auctionBid_RevertsForArraysOfAnotherLength(State memory state, uint256[3] memory lengths) public {
        // Given: Any state, and arrays of at most one element that differ in length.
        state.liquidator = address(this);
        setState(state);
        uint256[3] memory lengths_;
        for (uint256 i; i < 3; ++i) {
            vm.assume(lengths[i] <= 1);
            if (lengths[i] == 1) lengths_[i] = 1;
        }
        vm.assume(lengths_[0] != lengths_[1] || lengths_[0] != lengths_[2]);
        Revert memory answer;
        addAnswer(answer, "");

        // When: The liquidator bids.
        bytes memory call_ = abi.encodeCall(
            AccountV5.auctionBid,
            (new address[](lengths_[0]), new uint256[](lengths_[1]), new uint256[](lengths_[2]), address(this))
        );
        (bool success, bytes memory result) = callAccount(address(this), call_);

        // Then: It reverts.
        assertFalse(success);
        assertEq(result, abi.encodeWithSelector(AccountErrors.LengthMismatch.selector));
    }

    function prove_skim_TransfersOnlyWhatIsNotStoredToTheOwner(
        State memory state,
        address caller,
        bool isOwner,
        bool isNative,
        Asset memory asset,
        uint128 balance,
        Revert[4] memory answers
    ) public {
        // Given: Any state, any stored balance and id, and any balance of the account.
        if (isOwner) state.owner = recipient;
        if (isOwner) caller = recipient;
        else vm.assume(caller != state.owner);
        setState(state);
        setStored(asset);
        address token_ = isNative ? address(0) : token;
        uint256 amount;
        if (isNative) vm.deal(account, balance);
        if (isNative) amount = balance;
        else if (asset.assetType == 2) amount = asset.id == asset.storedId ? 0 : 1;
        else if (balance > asset.balance) amount = balance - asset.balance;
        asset.amount = amount;
        addAnswer(answers[0], "");
        bytes memory call_ = abi.encodeWithSignature("balanceOf(address)", account);
        if (asset.assetType == 3) call_ = abi.encodeCall(IERC1155.balanceOf, (account, asset.id));
        addViewAnswer(token, call_, 1, answers[1], abi.encode(uint256(balance)));
        if (isNative || amount > 0) addTransfer(asset, answers[2]);
        addAnswer(answers[3], "");

        // When: Any caller skims a token or the native token.
        (bool success, bytes memory result) =
            callAccount(caller, abi.encodeCall(AccountV5.skim, (token_, asset.id, asset.assetType)));

        // Then: It reverts at its first failing check.
        bytes memory expected;
        if (!isOwner) {
            expected = abi.encodeWithSelector(AccountErrors.OnlyOwner.selector);
        } else if (answers[0].reverts) {
            expected = abi.encode(answers[0].reason);
        } else if (isNative) {
            if (answers[2].reverts) {
                expected = toError(string(abi.encodePacked(answers[2].reason)));
            }
        } else if (asset.assetType == 0 || asset.assetType > 3) {
            expected = abi.encodeWithSelector(AccountErrors.UnknownAssetType.selector);
        } else if (asset.assetType != 2 && answers[1].reverts) {
            expected = abi.encode(answers[1].reason);
        } else if (amount > 0 && asset.assetType == 1) {
            if (answers[2].reverts || (asset.returnsWord && asset.word != 1)) {
                expected = toError("TRANSFER_FAILED");
            }
        } else if (amount > 0 && answers[2].reverts) {
            expected = abi.encode(answers[2].reason);
        }
        if (expected.length == 0 && answers[3].reverts) expected = abi.encode(answers[3].reason);
        assertRevert(success, result, expected);
        if (!success) return;

        // And: Else the owner gets what is above the stored balance, or an id that is not stored.
        assertLocked(false, isNative || amount > 0 ? 3 : 2);
        if (isNative) assertCall(1, recipient, balance, "");
        else if (amount > 0) assertCall(1, token, 0, toWithdrawCall(asset, recipient));
        Vm.Log[] memory logs = vm.getRecordedLogs();
        assertEq(logs.length, amount > 0 ? 1 : 0);
        call_ = abi.encode(token_, asset.id, amount, asset.assetType);
        if (amount > 0) assertLog(logs[0], account, AccountV5.Skim.selector, account, recipient, call_);

        // And: Only the last action is written.
        state.lastActionTimestamp = uint32(state.timestamp);
        assertState(state);
    }
}
