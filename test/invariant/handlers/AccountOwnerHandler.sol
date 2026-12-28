/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { AccountErrors, FactoryErrors, GuardianErrors } from "../../../src/libraries/Errors.sol";
import { AccountsGuard } from "../../../src/accounts/helpers/AccountsGuard.sol";
import { AccountsHandler } from "./AccountsHandler.sol";
import { AccountV5 } from "../../../src/accounts/AccountV5.sol";
import { ActionData } from "../../../src/interfaces/IActionBase.sol";
import { Constants } from "../../utils/Constants.sol";
import { CreateProxyLib } from "../../../src/libraries/CreateProxyLib.sol";
import { CreditorMock } from "../../utils/mocks/creditors/CreditorMock.sol";
import { Factory } from "../../../src/Factory.sol";
import { Holdings } from "../libraries/Holdings.sol";
import { Ledger, Regime } from "./Ledger.sol";

/**
 * @notice Acts as the owners of the accounts and as the asset managers they set.
 */
contract AccountOwnerHandler is AccountsHandler {
    using Holdings for ActionData;

    /* //////////////////////////////////////////////////////////////
                                VARIABLES
    ////////////////////////////////////////////////////////////// */

    address internal immutable REFUSING_RECIPIENT;

    // The deposits into an account with a value, and those that lowered its collateral value.
    uint256 public ghostValuedDeposits;
    uint256 public ghostCollateralLowered;
    // The transfers that went through during the cool-down or an auction.
    uint256 public ghostTransfersInCoolDown;
    uint256 public ghostTransfersInAuction;
    // The flash actions of asset managers, and those of a manager the current owner did not set.
    uint256 public ghostManagerActions;
    uint256 public ghostUnsetManagerActions;
    // The accounts created with or upgraded to a blocked version.
    uint256 public ghostAccountsOfBlockedVersions;

    /* //////////////////////////////////////////////////////////////
                               CONSTRUCTOR
    ////////////////////////////////////////////////////////////// */

    constructor(Ledger ledger, address actionTarget, address refusingRecipient) AccountsHandler(ledger, actionTarget) {
        REFUSING_RECIPIENT = refusingRecipient;
    }

    /* //////////////////////////////////////////////////////////////
                                 FACTORY
    ////////////////////////////////////////////////////////////// */

    function createAccount(uint256 ownerSeed, uint32 userSalt, uint256 versionSeed, uint256 creditorSeed)
        external
        countCall(this.createAccount.selector)
        advanceBlock
    {
        address owner = LEDGER.ownerAt(ownerSeed);
        uint256 latestVersion = FACTORY.latestAccountVersion();
        uint256 version = _isIllegal(versionSeed) ? bound(versionSeed, 0, latestVersion + 1) : MARGIN_VERSION;
        address creditor = _nextSeed(creditorSeed) % 2 == 0 ? address(0) : LEDGER.creditorAt(creditorSeed);

        bytes4 expected = _createRevert(owner, userSalt, version == 0 ? latestVersion : version, creditor);
        (bool success, bytes memory result) = _call(
            this.createAccount.selector,
            owner,
            address(FACTORY),
            abi.encodeCall(Factory.createAccount, (userSalt, version, creditor)),
            expected
        );
        if (!success) return;

        if (version == 0) version = latestVersion;
        if (version != MARGIN_VERSION) creditor = address(0);
        LEDGER.addAccount(abi.decode(result, (address)), version, owner, creditor);
        if (FACTORY.accountVersionBlocked(version)) ghostAccountsOfBlockedVersions++;
    }

    function transferAccount(uint256 accountSeed, uint256 recipientSeed, uint256 callSeed)
        external
        countCall(this.transferAccount.selector)
        advanceBlock
    {
        address account = LEDGER.accountAt(accountSeed);
        address owner = FACTORY.ownerOfAccount(account);
        uint256 id = FACTORY.accountIndex(account);
        address recipient = LEDGER.ownerAt(recipientSeed);
        if (_isIllegal(recipientSeed)) {
            uint256 kind = (_nextSeed(recipientSeed) >> 2) % 3;
            recipient = kind == 0 ? account : kind == 1 ? address(0) : REFUSING_RECIPIENT;
        }
        callSeed = _nextSeed(callSeed);
        if (callSeed % 4 == 0 && recipient == REFUSING_RECIPIENT) recipient = owner;

        uint256 coolDownEnd = LEDGER.actionTimestampOf(account) + COOL_DOWN_PERIOD;
        if ((callSeed >> 2) % ILLEGAL_ODDS != 0 && vm.getBlockTimestamp() <= coolDownEnd) vm.warp(coolDownEnd + 1);

        bytes4 expected = _transferRevert(account, recipient);
        address caller = owner;
        if (expected == bytes4(0) && (callSeed >> 4) % 2 == 0) {
            caller = LEDGER.assetManagerAt(callSeed);
            vm.prank(owner);
            FACTORY.approve(caller, id);
        }
        (bool success,) = _call(
            this.transferAccount.selector,
            caller,
            address(FACTORY),
            _encodeTransfer(callSeed % 4, owner, recipient, account, id),
            expected
        );
        if (!success) return;

        LEDGER.setOwner(account, recipient);
        if (vm.getBlockTimestamp() <= coolDownEnd) ghostTransfersInCoolDown++;
        if (LEDGER.inAuctionOf(account)) ghostTransfersInAuction++;
    }

    function upgradeAccount(uint256 accountSeed, uint256 versionSeed)
        external
        countCall(this.upgradeAccount.selector)
        advanceBlock
    {
        Regime regime = _nextSeed(accountSeed) % 2 == 0 ? Regime.Version4 : Regime.NoCreditor;
        address account = LEDGER.accountIn(regime, accountSeed);
        if (account == address(0) || _isIllegal(versionSeed)) account = LEDGER.accountAt(accountSeed);
        uint256 currentVersion = LEDGER.versionOf(account);
        uint256 version = currentVersion == 4 ? MARGIN_VERSION : 4;
        if (_isIllegal(_nextSeed(versionSeed))) version = bound(versionSeed, 0, FACTORY.latestAccountVersion() + 1);

        bytes32[] memory proofs = new bytes32[](1);
        proofs[0] = currentVersion == 4 ? Constants.PROOF_5_TO_4 : Constants.PROOF_4_TO_5;
        bytes4 expected = _upgradeRevert(account, currentVersion, version);
        (bool success,) = _call(
            this.upgradeAccount.selector,
            FACTORY.ownerOfAccount(account),
            address(FACTORY),
            abi.encodeCall(Factory.upgradeAccountVersion, (account, version, proofs)),
            expected
        );
        if (!success) return;

        LEDGER.upgradeAccount(account, version);
        LEDGER.setActionTimestamp(account);
        if (FACTORY.accountVersionBlocked(version)) ghostAccountsOfBlockedVersions++;
    }

    /* //////////////////////////////////////////////////////////////
                             ACCOUNT SETTINGS
    ////////////////////////////////////////////////////////////// */

    function openMarginAccount(uint256 accountSeed, uint256 creditorSeed)
        external
        countCall(this.openMarginAccount.selector)
        advanceBlock
    {
        Regime regime = _nextSeed(creditorSeed) % 2 == 0 ? Regime.NoCreditor : Regime.NoOpenPosition;
        address account = _accountIn(regime, Regime.Version5, accountSeed);
        if (account == address(0)) return;
        address oldCreditor = LEDGER.creditorOf(account);
        address creditor = LEDGER.creditorAt(creditorSeed);
        if (_isIllegal(_nextSeed(creditorSeed))) creditor = creditorSeed % 2 == 0 ? address(0) : oldCreditor;

        bytes4 expected = _openMarginAccountRevert(account, oldCreditor, creditor);
        (bool success, bytes memory result) = _call(
            this.openMarginAccount.selector,
            FACTORY.ownerOfAccount(account),
            account,
            abi.encodeCall(AccountV5.openMarginAccount, (creditor)),
            expected
        );
        _countWhileDown(account, success, result);
        if (!success) return;

        LEDGER.setCreditor(account, creditor);
        LEDGER.setActionTimestamp(account);
        _checkCaps(creditor, Holdings.create(0), LEDGER.getHoldings(account));
        if (ACCOUNTS_GUARD.paused()) ghostActionsWhilePaused++;
    }

    function closeMarginAccount(uint256 accountSeed) external countCall(this.closeMarginAccount.selector) advanceBlock {
        address account = _accountIn(Regime.NoOpenPosition, Regime.Version5, accountSeed);
        if (account == address(0)) return;
        address creditor = LEDGER.creditorOf(account);

        bytes4 expected;
        if (LEDGER.inAuctionOf(account)) expected = AccountErrors.AccountInAuction.selector;
        else if (creditor == address(0)) expected = AccountErrors.CreditorNotSet.selector;
        else if (REGISTRY.withdrawPaused()) expected = GuardianErrors.FunctionIsPaused.selector;
        else if (LEDGER.getOpenPosition(account) > 0) expected = CreditorMock.OpenPositionNonZero.selector;
        bool isAboveCap = _isAboveCap(creditor, LEDGER.getHoldings(account));
        (bool success, bytes memory result) = _call(
            this.closeMarginAccount.selector,
            FACTORY.ownerOfAccount(account),
            account,
            abi.encodeCall(AccountV5.closeMarginAccount, ()),
            expected
        );
        _countWithdrawal(success, result, isAboveCap);
        if (success) LEDGER.setCreditor(account, address(0));
    }

    function setNumeraire(uint256 accountSeed, uint256 numeraireSeed)
        external
        countCall(this.setNumeraire.selector)
        advanceBlock
    {
        address account = _accountIn(Regime.NoCreditor, Regime.Version5, accountSeed);
        if (account == address(0)) return;
        (address numeraire,) = LEDGER.assetAt(numeraireSeed);
        if (_isIllegal(numeraireSeed)) numeraire = address(0);

        bytes4 expected;
        if (ACCOUNTS_GUARD.paused()) expected = AccountsGuard.Paused.selector;
        else if (LEDGER.creditorOf(account) != address(0)) expected = AccountErrors.CreditorAlreadySet.selector;
        else if (LEDGER.moduleOf(numeraire) == address(0)) expected = AccountErrors.NumeraireNotFound.selector;
        (bool success,) = _call(
            this.setNumeraire.selector,
            FACTORY.ownerOfAccount(account),
            account,
            abi.encodeCall(AccountV5.setNumeraire, (numeraire)),
            expected
        );
        if (success) LEDGER.setNumeraire(account, numeraire);
    }

    function setApprovedCreditor(uint256 accountSeed, uint256 callerSeed, uint256 creditorSeed)
        external
        countCall(this.setApprovedCreditor.selector)
        advanceBlock
    {
        address account = LEDGER.accountIn(Regime.Version5, accountSeed);
        if (account == address(0)) return;
        address caller = _isIllegal(callerSeed) ? LEDGER.ownerAt(callerSeed) : FACTORY.ownerOfAccount(account);
        address creditor = LEDGER.creditorAt(creditorSeed);

        (bool success,) = _call(
            this.setApprovedCreditor.selector,
            caller,
            account,
            abi.encodeCall(AccountV5.setApprovedCreditor, (creditor)),
            ACCOUNTS_GUARD.paused() ? AccountsGuard.Paused.selector : bytes4(0)
        );
        if (success) LEDGER.setApprovedCreditor(account, caller, creditor);
    }

    function setAssetManager(uint256 accountSeed, uint256 assetManagerSeed, bool status)
        external
        countCall(this.setAssetManager.selector)
        advanceBlock
    {
        address account = LEDGER.accountIn(Regime.Version5, accountSeed);
        if (account == address(0)) return;
        address owner = FACTORY.ownerOfAccount(account);

        address[] memory assetManagers = new address[](1);
        bool[] memory statuses = new bool[](1);
        (assetManagers[0], statuses[0]) = (LEDGER.assetManagerAt(assetManagerSeed), status);
        (bool success,) = _call(
            this.setAssetManager.selector,
            owner,
            account,
            abi.encodeCall(AccountV5.setAssetManagers, (assetManagers, statuses, new bytes[](1))),
            ACCOUNTS_GUARD.paused() ? AccountsGuard.Paused.selector : bytes4(0)
        );
        if (!success) return;

        LEDGER.setAssetManager(account, owner, assetManagers[0], status);
        LEDGER.setActionTimestamp(account);
    }

    function removeAssetManager(uint256 accountSeed, uint256 callerSeed, uint256 assetManagerSeed)
        external
        countCall(this.removeAssetManager.selector)
        advanceBlock
    {
        address account = LEDGER.accountIn(Regime.Version5, accountSeed);
        if (account == address(0)) return;
        address caller = LEDGER.ownerAt(callerSeed);
        address assetManager = _drawAssetManager(assetManagerSeed, account, FACTORY.ownerOfAccount(account));

        (bool success,) = _call(
            this.removeAssetManager.selector,
            caller,
            account,
            abi.encodeCall(AccountV5.removeAssetManager, (assetManager)),
            bytes4(0)
        );
        if (success) LEDGER.setAssetManager(account, caller, assetManager, false);
    }

    /* //////////////////////////////////////////////////////////////
                                  ASSETS
    ////////////////////////////////////////////////////////////// */

    function deposit(uint256 accountSeed, uint256 assetSeed) external countCall(this.deposit.selector) advanceBlock {
        address account = LEDGER.accountIn(Regime.Version5, accountSeed);
        if (account == address(0)) return;
        address owner = FACTORY.ownerOfAccount(account);
        address creditor = LEDGER.creditorOf(account);
        ActionData memory data = _depositBasket(_nextSeed(assetSeed), account, creditor, owner, !_isIllegal(assetSeed));
        ActionData memory held = LEDGER.getHoldings(account);

        bytes4 expected = _actionRevert(account);
        ActionData memory next;
        if (expected == bytes4(0)) {
            (expected, next) = _depositRevert(creditor, held, Holdings.create(0), Holdings.create(0), data);
        }
        bool isPriced = expected == bytes4(0) && LEDGER.isPriced(creditor, LEDGER.numeraireOf(account), next);
        uint256 collateralValue = isPriced ? AccountV5(account).getCollateralValue() : 0;
        (bool success, bytes memory result) = _call(
            this.deposit.selector,
            owner,
            account,
            abi.encodeCall(AccountV5.deposit, (data.assets, data.assetIds, data.assetAmounts)),
            expected
        );
        _countWhileDown(account, success, result);
        if (!success) return;

        LEDGER.setHoldings(account, next);
        _checkCaps(creditor, held, next);
        if (ACCOUNTS_GUARD.paused()) ghostActionsWhilePaused++;
        if (!isPriced) return;
        ghostValuedDeposits++;
        if (AccountV5(account).getCollateralValue() < collateralValue) ghostCollateralLowered++;
    }

    function withdraw(uint256 accountSeed, uint256 assetSeed) external countCall(this.withdraw.selector) advanceBlock {
        address account = LEDGER.accountIn(Regime.Version5, accountSeed);
        if (account == address(0)) return;
        address creditor = LEDGER.creditorOf(account);
        ActionData memory held = LEDGER.getHoldings(account);
        ActionData memory data = _withdrawalBasket(_nextSeed(assetSeed), held, !_isIllegal(assetSeed));

        bytes4 expected = AccountErrors.AccountInAuction.selector;
        ActionData memory left;
        if (!LEDGER.inAuctionOf(account)) {
            (expected, left) = _withdrawalRevert(held, data);
            if (expected == bytes4(0)) expected = _healthRevert(creditor, left, LEDGER.getOpenPosition(account));
        }
        bool isAboveCap = _isAboveCap(creditor, data);
        (bool success, bytes memory result) = _call(
            this.withdraw.selector,
            FACTORY.ownerOfAccount(account),
            account,
            abi.encodeCall(AccountV5.withdraw, (data.assets, data.assetIds, data.assetAmounts)),
            expected
        );
        _countWithdrawal(success, result, isAboveCap);
        _countWhileDown(account, success, result);
        if (!success) return;

        LEDGER.setHoldings(account, left);
        LEDGER.setActionTimestamp(account);
        _checkHealth(account);
    }

    function skim(uint256 accountSeed, uint256 assetSeed, uint256 assetType)
        external
        countCall(this.skim.selector)
        advanceBlock
    {
        address account = LEDGER.accountIn(Regime.Version5, accountSeed);
        if (account == address(0)) return;
        address owner = FACTORY.ownerOfAccount(account);
        ActionData memory surplus = LEDGER.getSurplus(account);
        (address asset, uint256 id) = LEDGER.assetAt(assetSeed);
        if (!_isIllegal(assetSeed) && surplus.assets.length > 0) {
            uint256 index = (_nextSeed(assetSeed) >> 2) % surplus.assets.length;
            (asset, id) = (surplus.assets[index], surplus.assetIds[index]);
        } else if (LEDGER.typeOf(asset) == 2) {
            id = bound(_nextSeed(assetSeed), 0, LEDGER.nextTokenId());
        }
        assetType = _isIllegal(assetType) ? bound(assetType, 4, type(uint256).max) : LEDGER.typeOf(asset);

        bytes4 expected;
        if (asset == address(0)) {
            if (owner.code.length > 0) expected = _errorOf("");
        } else if (assetType > 3) {
            expected = AccountErrors.UnknownAssetType.selector;
        } else if (
            assetType == 2 && LEDGER.getHoldings(account).amountOf(asset, id) == 0 && surplus.amountOf(asset, id) == 0
        ) {
            expected = _errorOf("WRONG_FROM");
        }
        (bool success,) = _call(
            this.skim.selector, owner, account, abi.encodeCall(AccountV5.skim, (asset, id, assetType)), expected
        );
        if (!success) return;

        surplus.take(asset, id, surplus.amountOf(asset, id));
        LEDGER.setSurplus(account, surplus);
        LEDGER.setActionTimestamp(account);
    }

    function flashAction(uint256 accountSeed, uint256 callerSeed, uint256 assetSeed)
        external
        countCall(this.flashAction.selector)
        advanceBlock
    {
        address account = LEDGER.accountIn(Regime.Version5, accountSeed);
        if (account == address(0)) return;
        address owner = FACTORY.ownerOfAccount(account);
        address caller = _nextSeed(callerSeed) % 2 == 0 ? owner : _drawAssetManager(callerSeed, account, owner);
        bool isSet = caller == owner || LEDGER.isAssetManager(account, owner, caller);

        (bytes4 expected, ActionData memory next, bytes memory actionData) = _drawFlashAction(assetSeed, account, isSet);
        (bool success,) = _call(
            this.flashAction.selector,
            caller,
            account,
            abi.encodeCall(AccountV5.flashAction, (ACTION_TARGET, actionData)),
            expected
        );
        if (!success) return;

        _checkCaps(LEDGER.creditorOf(account), LEDGER.getHoldings(account), next);
        LEDGER.setHoldings(account, next);
        LEDGER.setActionTimestamp(account);
        _checkHealth(account);
        if (ACCOUNTS_GUARD.paused()) ghostActionsWhilePaused++;
        if (caller != owner) ghostManagerActions++;
        if (!isSet) ghostUnsetManagerActions++;
    }

    /* //////////////////////////////////////////////////////////////
                            EXPECTED REVERTS
    ////////////////////////////////////////////////////////////// */

    function _createRevert(address owner, uint32 userSalt, uint256 version, address creditor)
        internal
        view
        returns (bytes4 expected)
    {
        if (FACTORY.createPaused()) return GuardianErrors.FunctionIsPaused.selector;
        if (version > FACTORY.latestAccountVersion()) return FactoryErrors.InvalidAccountVersion.selector;
        if (FACTORY.accountVersionBlocked(version)) return FactoryErrors.AccountVersionBlocked.selector;
        if (FACTORY.getAccountAddress(owner, userSalt, version).code.length > 0) {
            return CreateProxyLib.ProxyCreationFailed.selector;
        }
        if (ACCOUNTS_GUARD.paused()) return AccountsGuard.Paused.selector;
        if (version == MARGIN_VERSION && creditor != address(0)) expected = _openRevert(creditor, address(0));
    }

    function _transferRevert(address account, address recipient) internal view returns (bytes4 expected) {
        if (recipient == account) return FactoryErrors.InvalidRecipient.selector;
        if (LEDGER.inAuctionOf(account)) return AccountErrors.AccountInAuction.selector;
        if (vm.getBlockTimestamp() <= LEDGER.actionTimestampOf(account) + COOL_DOWN_PERIOD) {
            return AccountErrors.CoolDownPeriodNotPassed.selector;
        }
        if (recipient == address(0)) return _errorOf("INVALID_RECIPIENT");
        if (recipient == REFUSING_RECIPIENT) return _errorOf("UNSAFE_RECIPIENT");
    }

    function _upgradeRevert(address account, uint256 currentVersion, uint256 version)
        internal
        view
        returns (bytes4 expected)
    {
        if (FACTORY.accountVersionBlocked(version)) return FactoryErrors.AccountVersionBlocked.selector;
        bool isAllowed =
            currentVersion == 4 ? version == MARGIN_VERSION : currentVersion == MARGIN_VERSION && version == 4;
        if (!isAllowed) return FactoryErrors.InvalidUpgrade.selector;
        if (LEDGER.inAuctionOf(account)) return AccountErrors.AccountInAuction.selector;
        address creditor = LEDGER.creditorOf(account);
        if (creditor == address(0)) return bytes4(0);
        (bool success,,,) = CreditorMock(creditor).openMarginAccount(version);
        expected = success ? AccountErrors.InvalidUpgrade.selector : AccountErrors.InvalidAccountVersion.selector;
    }

    function _openMarginAccountRevert(address account, address oldCreditor, address creditor)
        internal
        view
        returns (bytes4 expected)
    {
        expected = _actionRevert(account);
        if (expected != bytes4(0)) return expected;
        if (creditor == oldCreditor) return AccountErrors.CreditorAlreadySet.selector;
        if (oldCreditor != address(0) && REGISTRY.withdrawPaused()) return GuardianErrors.FunctionIsPaused.selector;
        expected = _exposureRevert(creditor, Holdings.create(0), Holdings.create(0), _storedAssets(account));
        if (expected != bytes4(0)) return expected;
        if (creditor == address(0)) return EMPTY_REVERT;
        expected = _openRevert(creditor, LEDGER.numeraireOf(account));
        if (expected != bytes4(0)) return expected;
        if (LEDGER.getOpenPosition(account) > 0) return CreditorMock.OpenPositionNonZero.selector;
    }

    /* //////////////////////////////////////////////////////////////
                             HELPER FUNCTIONS
    ////////////////////////////////////////////////////////////// */

    function _drawAssetManager(uint256 seed, address account, address owner)
        internal
        view
        returns (address assetManager)
    {
        assetManager = LEDGER.assetManagerAt(seed);
        if (_isIllegal(_nextSeed(seed))) return assetManager;
        for (uint256 i; i < LEDGER.assetManagersLength(); ++i) {
            if (LEDGER.isAssetManager(account, owner, LEDGER.assetManagers(i))) return LEDGER.assetManagers(i);
        }
    }

    function _drawFlashAction(uint256 seed, address account, bool isSet)
        internal
        returns (bytes4 expected, ActionData memory next, bytes memory actionData)
    {
        address creditor = LEDGER.creditorOf(account);
        (ActionData memory withdrawData, ActionData memory transferFromOwnerData, ActionData memory depositData) =
            _flashBaskets(seed, account, creditor);
        expected = isSet ? _actionRevert(account) : _errorOf("A: Only Asset Manager");
        if (expected == bytes4(0)) {
            (expected, next) = _flashRevert(creditor, LEDGER.getHoldings(account), withdrawData, depositData);
        }
        if (expected == bytes4(0)) expected = _healthRevert(creditor, next, LEDGER.getOpenPosition(account));
        actionData = _encodeAction(
            withdrawData, transferFromOwnerData, abi.encode(depositData, new address[](0), new bytes[](0))
        );
    }

    function _encodeTransfer(uint256 kind, address owner, address recipient, address account, uint256 id)
        internal
        pure
        returns (bytes memory data)
    {
        if (kind == 0) {
            data = abi.encodeWithSignature("transferFrom(address,address,uint256)", owner, recipient, id);
        }
        if (kind == 1) {
            data = abi.encodeWithSignature("safeTransferFrom(address,address,address)", owner, recipient, account);
        }
        if (kind == 2) {
            data = abi.encodeWithSignature("safeTransferFrom(address,address,uint256)", owner, recipient, id);
        }
        if (kind == 3) {
            data = abi.encodeWithSignature("safeTransferFrom(address,address,uint256,bytes)", owner, recipient, id, "");
        }
    }
}
