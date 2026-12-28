/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { AccountErrors, GuardianErrors, RegistryErrors } from "../../../src/libraries/Errors.sol";
import { AccountsGuard } from "../../../src/accounts/helpers/AccountsGuard.sol";
import { AccountsGuardExtension } from "../../utils/extensions/AccountsGuardExtension.sol";
import { AccountV5 } from "../../../src/accounts/AccountV5.sol";
import { ActionData } from "../../../src/interfaces/IActionBase.sol";
import { AssetModule } from "../../../src/asset-modules/abstracts/AbstractAM.sol";
import { BaseHandler } from "./BaseHandler.sol";
import { CreditorMock } from "../../utils/mocks/creditors/CreditorMock.sol";
import { ERC20Mock } from "../../utils/mocks/tokens/ERC20Mock.sol";
import { ERC721Mock } from "../../utils/mocks/tokens/ERC721Mock.sol";
import { ERC1155Mock } from "../../utils/mocks/tokens/ERC1155Mock.sol";
import { Factory } from "../../../src/Factory.sol";
import { Holdings } from "../libraries/Holdings.sol";
import { IPermit2 } from "../../../src/interfaces/IPermit2.sol";
import { Ledger, Regime } from "./Ledger.sol";
import { OracleModule } from "../../../src/oracle-modules/abstracts/AbstractOM.sol";
import { RegistryL2 } from "../../../src/registries/RegistryL2.sol";
import { stdError } from "../../../lib/forge-std/src/StdError.sol";

/**
 * @notice Common logic needed by all handlers that act on accounts.
 */
abstract contract AccountsHandler is BaseHandler {
    using Holdings for ActionData;

    /* //////////////////////////////////////////////////////////////
                                CONSTANTS
    ////////////////////////////////////////////////////////////// */

    uint256 internal constant COOL_DOWN_PERIOD = 5 minutes;
    uint256 internal constant MARGIN_VERSION = 5;

    /* //////////////////////////////////////////////////////////////
                                VARIABLES
    ////////////////////////////////////////////////////////////// */

    AccountsGuardExtension internal immutable ACCOUNTS_GUARD;
    address internal immutable ACTION_TARGET;
    Factory internal immutable FACTORY;
    Ledger internal immutable LEDGER;
    RegistryL2 internal immutable REGISTRY;

    // The actions after which the AccountsGuard was still held.
    uint256 public ghostGuardHeld;
    // The actions that left an account with an open position, and those that left it below its used margin.
    uint256 public ghostHealthChecks;
    uint256 public ghostUnhealthyAfterAction;
    // The assets deposited for a creditor, and those that brought its exposure to the maximum or above it.
    uint256 public ghostCapChecks;
    uint256 public ghostCapsExceeded;
    // The calls the AccountsGuard can pause that went through while it was paused.
    uint256 public ghostActionsWhilePaused;
    // The calls it cannot pause that went through while it was paused, and those it refused.
    uint256 public ghostOpenWhilePaused;
    uint256 public ghostRefusedWhilePaused;
    // The withdrawals of a creditor's asset at or above its cap, and those that a cap made revert.
    uint256 public ghostWithdrawalsAboveCap;
    uint256 public ghostWithdrawalsBlockedByCap;
    // The actions that needed a valuation and went through while the sequencer was down.
    uint256 public ghostValuedWhileDown;
    // The deposits and withdrawals without an open position while it was down, and those it stopped.
    uint256 public ghostMovedWhileDown;
    uint256 public ghostStoppedWhileDown;

    /* //////////////////////////////////////////////////////////////
                               CONSTRUCTOR
    ////////////////////////////////////////////////////////////// */

    constructor(Ledger ledger, address actionTarget) {
        LEDGER = ledger;
        ACTION_TARGET = actionTarget;
        ACCOUNTS_GUARD = ledger.ACCOUNTS_GUARD();
        FACTORY = ledger.FACTORY();
        REGISTRY = ledger.REGISTRY();
    }

    /* //////////////////////////////////////////////////////////////
                                 BASKETS
    ////////////////////////////////////////////////////////////// */

    function _accountIn(Regime regime, Regime otherRegime, uint256 seed) internal view returns (address account) {
        // An account in the state an action starts from, or in another state that has to refuse it.
        if (!_isIllegal(seed)) account = LEDGER.accountIn(regime, seed);
        if (account == address(0)) account = LEDGER.accountIn(otherRegime, seed);
    }

    function _depositBasket(uint256 seed, address account, address creditor, address holder, bool legal)
        internal
        returns (ActionData memory data)
    {
        // Assets to deposit that the holder owns and lets the account take.
        data = Holdings.create(bound(seed, 0, LEDGER.assetsLength()));
        for (uint256 i; i < data.assets.length; ++i) {
            seed = _nextSeed(seed);
            (address asset, uint256 id) = LEDGER.assetAt(seed);
            if (legal && !LEDGER.isListed(LEDGER.keyOf(asset, id))) continue;
            if (LEDGER.typeOf(asset) == 2) {
                id = bound(_nextSeed(seed), 0, LEDGER.nextTokenId());
                if (ERC721Mock(asset).getOwnerOf(id) != holder || data.amountOf(asset, id) > 0) {
                    id = LEDGER.useTokenId();
                }
            }
            data.set(i, asset, id, _depositAmount(seed, account, legal ? creditor : address(0), asset, id, data));
        }

        if (!legal && data.assets.length > 0) {
            uint256 index = seed % data.assets.length;
            uint256 assetType = LEDGER.typeOf(data.assets[index]);
            if (
                creditor != address(0) && assetType != 2 && (seed >> 8) % 2 == 0
                    && LEDGER.isListed(LEDGER.keyOf(data.assets[index], data.assetIds[index]))
            ) {
                (uint256 exposure, uint256 maxExposure) =
                    LEDGER.getExposure(creditor, data.assets[index], data.assetIds[index]);
                if (maxExposure > exposure) data.assetAmounts[index] = maxExposure - exposure;
                assetType = 0;
            }
            if (assetType == 1) data.assetIds[index] = bound(_nextSeed(seed), 1, type(uint256).max);
            if (assetType == 2 && seed % 2 == 0) {
                data.assetAmounts[index] = bound(_nextSeed(seed), 2, type(uint256).max);
            } else if (assetType == 2) {
                uint256 id = uint256(keccak256(abi.encode(seed, holder)));
                data.assetIds[index] = bound(id, LEDGER.MAX_ERC721_ID() + 1, type(uint256).max);
            }
            if (assetType == 3) data.assetIds[index] = bound(_nextSeed(seed), LEDGER.assetsLength(), type(uint96).max);
        }
        if (legal || seed % 2 == 0) data = data.compact();

        for (uint256 i; i < data.assets.length; ++i) {
            (address asset, uint256 id, uint256 amount) = (data.assets[i], data.assetIds[i], data.assetAmounts[i]);
            uint256 assetType = LEDGER.typeOf(asset);
            if (assetType == 1) ERC20Mock(asset).mint(holder, amount);
            if (assetType == 2 && ERC721Mock(asset).getOwnerOf(id) == address(0)) ERC721Mock(asset).mint(holder, id);
            if (assetType == 3) ERC1155Mock(asset).mint(holder, id, amount);
        }
        _approve(holder, account, data);
    }

    function _depositAmount(
        uint256 seed,
        address account,
        address creditor,
        address asset,
        uint256 id,
        ActionData memory data
    ) internal view returns (uint256 amount) {
        // An amount the owner of the account deposits, below the cap of the creditor if there is one.
        amount = 1;
        if (LEDGER.typeOf(asset) != 2) {
            uint256 maxAmount = LEDGER.maxAmountOf(LEDGER.ownerOf(account));
            uint256 held = LEDGER.getHoldings(account).amountOf(asset, id) + data.amountOf(asset, id);
            amount = bound(_nextSeed(seed), 0, maxAmount > held ? maxAmount - held : 0);
        }
        if (creditor == address(0)) return amount;

        (uint256 exposure, uint256 maxExposure) = LEDGER.getExposure(creditor, asset, id);
        exposure += _amountOfKey(data, LEDGER.keyOf(asset, id), data.assets.length);
        if (exposure + amount >= maxExposure) amount = maxExposure > exposure ? maxExposure - exposure - 1 : 0;
    }

    function _approve(address holder, address spender, ActionData memory data) internal {
        for (uint256 i; i < data.assets.length; ++i) {
            uint256 assetType = LEDGER.typeOf(data.assets[i]);
            if (assetType == 0) continue;
            vm.prank(holder);
            if (assetType == 1) ERC20Mock(data.assets[i]).approve(spender, type(uint256).max);
            else ERC721Mock(data.assets[i]).setApprovalForAll(spender, true);
        }
    }

    function _withdrawalBasket(uint256 seed, ActionData memory held, bool legal)
        internal
        view
        returns (ActionData memory data)
    {
        // Stored assets to withdraw: none, all or a part of each of them.
        data = Holdings.create(held.assets.length);
        for (uint256 i; i < held.assets.length; ++i) {
            seed = _nextSeed(seed);
            uint256 amount = held.assetAmounts[i];
            if (seed % 4 < 2) amount = 0;
            else if (seed % 4 == 2) amount = bound(_nextSeed(seed), LEDGER.typeOf(held.assets[i]) == 2 ? 1 : 0, amount);
            data.set(i, held.assets[i], held.assetIds[i], amount);
        }
        if (legal || held.assets.length == 0) return data;
        uint256 index = seed % held.assets.length;
        if (LEDGER.typeOf(held.assets[index]) == 2) {
            data.set(index, held.assets[index], type(uint256).max - held.assetIds[index], 1);
        } else {
            data.assetAmounts[index] = bound(_nextSeed(seed), held.assetAmounts[index] + 1, type(uint256).max);
        }
    }

    function _storedAssets(address account) internal view returns (ActionData memory held) {
        (address[] memory assets, uint256[] memory ids, uint256[] memory amounts) =
            AccountV5(account).generateAssetData();
        held = ActionData({ assets: assets, assetIds: ids, assetAmounts: amounts, assetTypes: new uint256[](0) });
    }

    function _flashBaskets(uint256 seed, address account, address creditor)
        internal
        returns (ActionData memory withdrawData, ActionData memory transferFromOwnerData, ActionData memory depositData)
    {
        // The assets a flash action takes from an account and its owner, and those it returns.
        bool legal = !_isIllegal(seed);
        seed = _nextSeed(_nextSeed(seed));
        address holder = legal && seed % 2 == 0 ? FACTORY.ownerOfAccount(account) : ACTION_TARGET;
        depositData = _depositBasket(seed, account, creditor, holder, legal);
        withdrawData = _withdrawalBasket(_nextSeed(seed), LEDGER.getHoldings(account), legal || seed % 2 == 0);
        transferFromOwnerData = Holdings.create(0);
        if (holder != ACTION_TARGET) {
            transferFromOwnerData = depositData.join(transferFromOwnerData);
            for (uint256 i; i < transferFromOwnerData.assets.length; ++i) {
                transferFromOwnerData.assetTypes[i] = LEDGER.typeOf(transferFromOwnerData.assets[i]);
            }
        }
        if (legal && (seed >> 1) % 2 == 0) depositData = withdrawData.join(depositData);
        _approve(ACTION_TARGET, account, depositData);
    }

    function _encodeAction(
        ActionData memory withdrawData,
        ActionData memory transferFromOwnerData,
        bytes memory actionTargetData
    ) internal pure returns (bytes memory actionData) {
        IPermit2.PermitBatchTransferFrom memory permit;
        actionData = abi.encode(withdrawData, transferFromOwnerData, permit, "", actionTargetData);
    }

    /* //////////////////////////////////////////////////////////////
                            EXPECTED REVERTS
    ////////////////////////////////////////////////////////////// */

    function _actionRevert(address account) internal view returns (bytes4 expected) {
        if (ACCOUNTS_GUARD.paused()) return AccountsGuard.Paused.selector;
        if (LEDGER.inAuctionOf(account)) return AccountErrors.AccountInAuction.selector;
    }

    function _withdrawalRevert(ActionData memory held, ActionData memory data)
        internal
        view
        returns (bytes4 expected, ActionData memory left)
    {
        left = held.compact();
        if (REGISTRY.withdrawPaused()) return (GuardianErrors.FunctionIsPaused.selector, left);
        for (uint256 i; i < data.assets.length; ++i) {
            if (data.assetAmounts[i] == 0) continue;
            uint256 assetType = LEDGER.typeOf(data.assets[i]);
            if (assetType == 1 && data.assetIds[i] != 0) return (AccountErrors.InvalidERC20Id.selector, left);
            if (assetType == 2 && data.assetAmounts[i] != 1) return (AccountErrors.InvalidERC721Amount.selector, left);
            if (!left.take(data.assets[i], data.assetIds[i], data.assetAmounts[i])) {
                expected = assetType == 2 ? AccountErrors.UnknownAsset.selector : _selectorOf(stdError.arithmeticError);
                return (expected, left);
            }
        }
        left = left.compact();
    }

    function _depositRevert(
        address creditor,
        ActionData memory held,
        ActionData memory removed,
        ActionData memory added,
        ActionData memory data
    ) internal view returns (bytes4 expected, ActionData memory joined) {
        joined = held.join(data);
        for (uint256 i; i < data.assets.length; ++i) {
            if (LEDGER.moduleOf(data.assets[i]) == address(0)) return (RegistryErrors.UnknownAsset.selector, joined);
        }
        for (uint256 i; i < data.assets.length; ++i) {
            if (data.assetAmounts[i] == 0) continue;
            uint256 assetType = LEDGER.typeOf(data.assets[i]);
            if (assetType == 1 && data.assetIds[i] != 0) return (AccountErrors.InvalidERC20Id.selector, joined);
            if (assetType == 2 && data.assetAmounts[i] != 1) {
                return (AccountErrors.InvalidERC721Amount.selector, joined);
            }
        }
        if (joined.assets.length > LEDGER.ASSET_LIMIT()) return (AccountErrors.TooManyAssets.selector, joined);
        expected = _exposureRevert(creditor, removed, added, data);
    }

    function _exposureRevert(
        address creditor,
        ActionData memory removed,
        ActionData memory added,
        ActionData memory data
    ) internal view returns (bytes4 expected) {
        if (REGISTRY.depositPaused()) return GuardianErrors.FunctionIsPaused.selector;
        (,, uint64 maxRecursiveCalls) = REGISTRY.riskParams(creditor);
        for (uint256 i; i < data.assets.length; ++i) {
            (address asset, uint256 id) = (data.assets[i], data.assetIds[i]);
            if (!LEDGER.isAllowed(asset, id)) return RegistryErrors.AssetNotAllowed.selector;
            if (creditor == address(0)) continue;

            (uint256 exposure, uint256 maxExposure) = LEDGER.getExposure(creditor, asset, id);
            bytes32 assetKey = LEDGER.keyOf(asset, id);
            exposure += _amountOfKey(added, assetKey, added.assets.length);
            exposure += _amountOfKey(data, assetKey, i + 1);
            exposure -= _amountOfKey(removed, assetKey, removed.assets.length);
            if (exposure >= maxExposure) return AssetModule.ExposureNotInLimits.selector;
            if (maxRecursiveCalls == 0) return RegistryErrors.MaxRecursiveCallsReached.selector;
        }
    }

    function _amountOfKey(ActionData memory data, bytes32 assetKey, uint256 length)
        internal
        view
        returns (uint256 amount)
    {
        for (uint256 i; i < length; ++i) {
            if (LEDGER.keyOf(data.assets[i], data.assetIds[i]) == assetKey) amount += data.assetAmounts[i];
        }
    }

    function _flashRevert(
        address creditor,
        ActionData memory held,
        ActionData memory withdrawData,
        ActionData memory depositData
    ) internal view returns (bytes4 expected, ActionData memory next) {
        (expected, next) = _withdrawalRevert(held, withdrawData);
        if (expected == bytes4(0)) {
            (expected, next) = _depositRevert(creditor, next, withdrawData, Holdings.create(0), depositData);
        }
    }

    function _openRevert(address creditor, address numeraire) internal view returns (bytes4 expected) {
        (bool success, address creditorNumeraire,,) = CreditorMock(creditor).openMarginAccount(MARGIN_VERSION);
        if (!success) return AccountErrors.InvalidAccountVersion.selector;
        if (creditorNumeraire == address(0) && numeraire != address(0)) {
            return AccountErrors.NumeraireNotFound.selector;
        }
    }

    function _healthRevert(address creditor, ActionData memory held, uint256 openPosition)
        internal
        view
        returns (bytes4 expected)
    {
        if (creditor == address(0) || openPosition == 0) return bytes4(0);
        address numeraire = CreditorMock(creditor).numeraire();
        expected = _valuationRevert(creditor, numeraire, held);
        if (expected != bytes4(0)) return expected;
        if (numeraire != address(0) && LEDGER.getRate(numeraire, 0) == 0) return EMPTY_REVERT;

        (uint256 collateralValue,,) = LEDGER.getValues(creditor, numeraire, held);
        if (collateralValue < openPosition + CreditorMock(creditor).minimumMargin()) {
            return AccountErrors.AccountUnhealthy.selector;
        }
    }

    function _valuationRevert(address creditor, address numeraire, ActionData memory held)
        internal
        view
        returns (bytes4 expected)
    {
        if (LEDGER.isSequencerDown(creditor)) return RegistryErrors.SequencerDown.selector;
        for (uint256 i; i < held.assets.length; ++i) {
            if (!LEDGER.isActive(held.assets[i], held.assetIds[i])) return OracleModule.InactiveOracle.selector;
        }
        if (numeraire != address(0) && !LEDGER.isActive(numeraire, 0)) return OracleModule.InactiveOracle.selector;
    }

    /* //////////////////////////////////////////////////////////////
                             HELPER FUNCTIONS
    ////////////////////////////////////////////////////////////// */

    function _afterAction() internal override {
        if (ACCOUNTS_GUARD.getAccount() != address(0)) ghostGuardHeld++;
    }

    function _checkHealth(address account) internal {
        uint256 openPosition = LEDGER.getOpenPosition(account);
        if (openPosition == 0) return;
        ghostHealthChecks++;
        if (LEDGER.isSequencerDown(LEDGER.creditorOf(account))) {
            ghostValuedWhileDown++;
        } else if (AccountV5(account).getCollateralValue() < openPosition + LEDGER.getMinimumMargin(account)) {
            ghostUnhealthyAfterAction++;
        }
    }

    function _countWhileDown(address account, bool success, bytes memory result) internal {
        if (LEDGER.getOpenPosition(account) > 0 || !LEDGER.isSequencerDown(LEDGER.creditorOf(account))) return;
        if (success) ghostMovedWhileDown++;
        else if (_selectorOf(result) == RegistryErrors.SequencerDown.selector) ghostStoppedWhileDown++;
    }

    function _checkCaps(address creditor, ActionData memory held, ActionData memory data) internal {
        if (creditor == address(0)) return;
        for (uint256 i; i < data.assets.length; ++i) {
            if (data.assetAmounts[i] <= held.amountOf(data.assets[i], data.assetIds[i])) continue;
            (uint256 exposure, uint256 maxExposure) = LEDGER.getExposure(creditor, data.assets[i], data.assetIds[i]);
            ghostCapChecks++;
            if (exposure >= maxExposure) ghostCapsExceeded++;
        }
    }

    function _isAboveCap(address creditor, ActionData memory data) internal view returns (bool isAboveCap) {
        if (creditor == address(0)) return false;
        (,, uint64 maxRecursiveCalls) = REGISTRY.riskParams(creditor);
        for (uint256 i; i < data.assets.length; ++i) {
            if (data.assetAmounts[i] == 0) continue;
            (uint256 exposure, uint256 maxExposure) = LEDGER.getExposure(creditor, data.assets[i], data.assetIds[i]);
            if (exposure >= maxExposure || maxRecursiveCalls == 0) return true;
        }
    }

    function _countWithdrawal(bool success, bytes memory result, bool isAboveCap) internal {
        if (success) {
            if (isAboveCap) ghostWithdrawalsAboveCap++;
            if (ACCOUNTS_GUARD.paused()) ghostOpenWhilePaused++;
            return;
        }
        bytes4 reason = _selectorOf(result);
        if (reason == AccountsGuard.Paused.selector) ghostRefusedWhilePaused++;
        if (
            reason == AssetModule.ExposureNotInLimits.selector
                || reason == RegistryErrors.MaxRecursiveCallsReached.selector
        ) ghostWithdrawalsBlockedByCap++;
    }
}
