/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { AccountErrors } from "../../../src/libraries/Errors.sol";
import { AccountsHandler } from "./AccountsHandler.sol";
import { AccountV5 } from "../../../src/accounts/AccountV5.sol";
import { ActionData } from "../../../src/interfaces/IActionBase.sol";
import { CreditorMock } from "../../utils/mocks/creditors/CreditorMock.sol";
import { Holdings } from "../libraries/Holdings.sol";
import { Ledger, Regime } from "./Ledger.sol";

/**
 * @notice Acts as the creditors, for the accounts they lend to and for those that approved them.
 */
contract CreditorHandler is AccountsHandler {
    using Holdings for ActionData;

    /* //////////////////////////////////////////////////////////////
                                VARIABLES
    ////////////////////////////////////////////////////////////// */

    // The accounts with an open position that moved to an approved creditor.
    uint256 public ghostRefinancedPositions;

    /* //////////////////////////////////////////////////////////////
                               CONSTRUCTOR
    ////////////////////////////////////////////////////////////// */

    constructor(Ledger ledger, address actionTarget) AccountsHandler(ledger, actionTarget) { }

    /* //////////////////////////////////////////////////////////////
                                 ACTIONS
    ////////////////////////////////////////////////////////////// */

    function increaseOpenPosition(uint256 accountSeed, uint256 amount)
        external
        countCall(this.increaseOpenPosition.selector)
        advanceBlock
    {
        address account = LEDGER.accountIn(Regime.Creditor, accountSeed);
        if (account == address(0)) return;
        address creditor = LEDGER.creditorOf(account);
        ActionData memory held = LEDGER.getHoldings(account);
        uint256 openPosition = _drawOpenPosition(amount, creditor, held, LEDGER.getOpenPosition(account));

        bytes4 expected = _actionRevert(account);
        if (expected == bytes4(0)) expected = _healthRevert(creditor, held, openPosition);
        (bool success,) = _call(
            this.increaseOpenPosition.selector,
            creditor,
            account,
            abi.encodeCall(AccountV5.increaseOpenPosition, (openPosition)),
            expected
        );
        if (!success) return;

        CreditorMock(creditor).setOpenPosition(account, openPosition);
        LEDGER.setActionTimestamp(account);
        _checkHealth(account);
        if (ACCOUNTS_GUARD.paused()) ghostActionsWhilePaused++;
    }

    function accrueInterest(uint256 accountSeed, uint256 amount)
        external
        countCall(this.accrueInterest.selector)
        advanceBlock
    {
        address account = LEDGER.accountIn(Regime.OpenPosition, accountSeed);
        if (account == address(0)) return;
        address creditor = LEDGER.creditorOf(account);
        address numeraire = LEDGER.numeraireOf(account);
        ActionData memory held = LEDGER.getHoldings(account);
        if (!LEDGER.isPriced(creditor, numeraire, held)) return;

        (, uint256 liquidationValue,) = LEDGER.getValues(creditor, numeraire, held);
        uint256 lowest = LEDGER.getOpenPosition(account) + LEDGER.getMinimumMargin(account);
        if (liquidationValue <= lowest) return;
        uint256 usedMargin = _isIllegal(amount)
            ? liquidationValue + _nextSeed(amount) / ILLEGAL_ODDS % 2
            : bound(amount, lowest, liquidationValue);
        CreditorMock(creditor).setOpenPosition(account, usedMargin - LEDGER.getMinimumMargin(account));
        successes[this.accrueInterest.selector]++;
    }

    function repay(uint256 accountSeed, uint256 amount) external countCall(this.repay.selector) advanceBlock {
        address account = LEDGER.accountIn(Regime.OpenPosition, accountSeed);
        if (account == address(0)) return;
        uint256 openPosition = LEDGER.getOpenPosition(account);

        CreditorMock(LEDGER.creditorOf(account)).setOpenPosition(account, openPosition - bound(amount, 1, openPosition));
        successes[this.repay.selector]++;
    }

    function setAccountVersion(uint256 creditorSeed, uint256 seed)
        external
        countCall(this.setAccountVersion.selector)
        advanceBlock
    {
        CreditorMock(LEDGER.creditorAt(creditorSeed)).setCallResult(!_isIllegal(seed));
        successes[this.setAccountVersion.selector]++;
    }

    function flashActionByCreditor(uint256 accountSeed, uint256 creditorSeed, uint256 assetSeed, uint256 amount)
        external
        countCall(this.flashActionByCreditor.selector)
        advanceBlock
    {
        bool isApproved = _nextSeed(creditorSeed) % 2 == 0;
        address account = LEDGER.accountIn(isApproved ? Regime.ApprovedCreditor : Regime.Creditor, accountSeed);
        if (account == address(0)) return;
        address creditor = isApproved
            ? LEDGER.approvedCreditorOf(account, FACTORY.ownerOfAccount(account))
            : LEDGER.creditorOf(account);
        if (_isIllegal(_nextSeed(creditorSeed))) creditor = LEDGER.creditorAt(creditorSeed);

        bool isRefinanced = creditor != LEDGER.creditorOf(account);
        uint256 oldOpenPosition = LEDGER.getOpenPosition(account);
        (bytes4 expected, ActionData memory next, bytes memory actionData) =
            _drawFlashAction(assetSeed, amount, account, creditor);
        CreditorMock(creditor).setCallbackAccount(account);
        (bool success,) = _call(
            this.flashActionByCreditor.selector,
            creditor,
            account,
            abi.encodeCall(AccountV5.flashActionByCreditor, ("", ACTION_TARGET, actionData)),
            expected
        );
        if (!success) return;

        _checkCaps(creditor, isRefinanced ? Holdings.create(0) : LEDGER.getHoldings(account), next);
        LEDGER.setHoldings(account, next);
        LEDGER.setActionTimestamp(account);
        if (isRefinanced) {
            LEDGER.setCreditor(account, creditor);
            LEDGER.setApprovedCreditor(account, FACTORY.ownerOfAccount(account), address(0));
            if (oldOpenPosition > 0) ghostRefinancedPositions++;
        }
        _checkHealth(account);
        if (ACCOUNTS_GUARD.paused()) ghostActionsWhilePaused++;
    }

    /* //////////////////////////////////////////////////////////////
                            EXPECTED REVERTS
    ////////////////////////////////////////////////////////////// */

    function _flashByCreditorRevert(
        address account,
        address creditor,
        ActionData memory withdrawData,
        ActionData memory depositData,
        bool isRepaid
    ) internal view returns (bytes4 expected, ActionData memory next) {
        expected = _actionRevert(account);
        if (expected != bytes4(0)) return (expected, next);
        if (creditor == LEDGER.creditorOf(account)) {
            return _flashRevert(creditor, LEDGER.getHoldings(account), withdrawData, depositData);
        }
        if (creditor != LEDGER.approvedCreditorOf(account, FACTORY.ownerOfAccount(account))) {
            return (AccountErrors.OnlyCreditor.selector, next);
        }
        (expected, next) = _refinanceRevert(account, creditor, withdrawData, depositData);
        if (expected == bytes4(0) && !isRepaid && LEDGER.getOpenPosition(account) > 0) {
            expected = CreditorMock.OpenPositionNonZero.selector;
        }
    }

    function _refinanceRevert(
        address account,
        address creditor,
        ActionData memory withdrawData,
        ActionData memory depositData
    ) internal view returns (bytes4 expected, ActionData memory next) {
        ActionData memory none = Holdings.create(0);
        (expected, next) = _withdrawalRevert(LEDGER.getHoldings(account), withdrawData);
        if (expected != bytes4(0)) return (expected, next);
        expected =
            _exposureRevert(creditor, none, none, withdrawData.assets.length == 0 ? _storedAssets(account) : next);
        if (expected == bytes4(0)) expected = _openRevert(creditor, LEDGER.numeraireOf(account));
        if (expected == bytes4(0)) (expected, next) = _depositRevert(creditor, next, none, next, depositData);
    }

    /* //////////////////////////////////////////////////////////////
                             HELPER FUNCTIONS
    ////////////////////////////////////////////////////////////// */

    function _drawFlashAction(uint256 seed, uint256 amount, address account, address creditor)
        internal
        returns (bytes4 expected, ActionData memory next, bytes memory actionData)
    {
        (ActionData memory withdrawData, ActionData memory transferFromOwnerData, ActionData memory depositData) =
            _flashBaskets(seed, account, creditor);
        {
            (,, uint64 maxRecursiveCalls) = REGISTRY.riskParams(creditor);
            if (creditor != LEDGER.creditorOf(account) && maxRecursiveCalls == 0) withdrawData = Holdings.create(0);
        }
        bool isRepaid = !_isIllegal(amount);
        (expected, next) = _flashByCreditorRevert(account, creditor, withdrawData, depositData, isRepaid);
        uint256 openPosition;
        if (expected == bytes4(0)) {
            openPosition = _drawOpenPosition(_nextSeed(amount), creditor, next, 0);
            expected = _healthRevert(creditor, next, openPosition);
        }
        actionData = _encodeAction(
            withdrawData,
            transferFromOwnerData,
            _encodePositions(account, creditor, openPosition, isRepaid, depositData)
        );
    }

    function _encodePositions(
        address account,
        address creditor,
        uint256 openPosition,
        bool isRepaid,
        ActionData memory depositData
    ) internal view returns (bytes memory actionTargetData) {
        address oldCreditor = LEDGER.creditorOf(account);
        uint256 length = isRepaid && oldCreditor != address(0) && oldCreditor != creditor ? 2 : 1;
        address[] memory to = new address[](length);
        bytes[] memory data = new bytes[](length);
        (to[0], data[0]) = (creditor, abi.encodeCall(CreditorMock.setOpenPosition, (account, openPosition)));
        if (length == 2) (to[1], data[1]) = (oldCreditor, abi.encodeCall(CreditorMock.setOpenPosition, (account, 0)));
        actionTargetData = abi.encode(depositData, to, data);
    }

    function _drawOpenPosition(uint256 seed, address creditor, ActionData memory held, uint256 lowest)
        internal
        view
        returns (uint256 openPosition)
    {
        address numeraire = CreditorMock(creditor).numeraire();
        uint256 minimumMargin = CreditorMock(creditor).minimumMargin();
        if (!LEDGER.isPriced(creditor, numeraire, held)) {
            return _isIllegal(seed) ? bound(seed, lowest, type(uint256).max - minimumMargin) : lowest;
        }

        (uint256 highest,,) = LEDGER.getValues(creditor, numeraire, held);
        highest = highest > minimumMargin ? highest - minimumMargin : 0;
        if (_isIllegal(seed)) return (highest > lowest ? highest : lowest) + 1 + _nextSeed(seed) % 1e4;
        if (highest <= lowest) return lowest;
        openPosition = _nextSeed(seed) % ILLEGAL_ODDS == 1 ? highest : bound(_nextSeed(seed), lowest, highest);
    }
}
