/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { AccountErrors, FactoryErrors, RegistryErrors } from "../../../src/libraries/Errors.sol";
import { AccountsHandler } from "./AccountsHandler.sol";
import { AccountV5 } from "../../../src/accounts/AccountV5.sol";
import { ActionData } from "../../../src/interfaces/IActionBase.sol";
import { CreditorMock } from "../../utils/mocks/creditors/CreditorMock.sol";
import { Holdings } from "../libraries/Holdings.sol";
import { Ledger, Regime } from "./Ledger.sol";
import { PrimaryAM } from "../../../src/asset-modules/abstracts/AbstractPrimaryAM.sol";

/**
 * @notice Acts as the liquidator of the creditors, and as the bidders and the creditor's recipient it serves.
 */
contract LiquidatorHandler is AccountsHandler {
    using Holdings for ActionData;

    /* //////////////////////////////////////////////////////////////
                                VARIABLES
    ////////////////////////////////////////////////////////////// */

    address internal immutable LIQUIDATOR;
    address internal immutable REFUSING_RECIPIENT;

    // The hash of the creditor, owner and assets the last call of the liquidator left in an account.
    mapping(address account => bytes32 state) public ghostAuctionState;

    /* //////////////////////////////////////////////////////////////
                               CONSTRUCTOR
    ////////////////////////////////////////////////////////////// */

    constructor(Ledger ledger, address actionTarget, address liquidator, address refusingRecipient)
        AccountsHandler(ledger, actionTarget)
    {
        LIQUIDATOR = liquidator;
        REFUSING_RECIPIENT = refusingRecipient;
    }

    /* //////////////////////////////////////////////////////////////
                                 ACTIONS
    ////////////////////////////////////////////////////////////// */

    function startLiquidation(uint256 accountSeed, address initiator)
        external
        countCall(this.startLiquidation.selector)
        advanceBlock
    {
        address account = _accountIn(Regime.Liquidatable, Regime.Creditor, accountSeed);
        if (account == address(0)) return;

        (bool success, bytes memory result) = _call(
            this.startLiquidation.selector,
            LIQUIDATOR,
            account,
            abi.encodeCall(AccountV5.startLiquidation, (initiator)),
            _liquidationRevert(account)
        );
        _countWithdrawal(success, result, false);
        if (!success) return;

        LEDGER.setInAuction(account, true);
        LEDGER.setActionTimestamp(account);
        ghostAuctionState[account] = getState(account);
    }

    function auctionBid(uint256 accountSeed, uint256 assetSeed, uint256 bidderSeed, uint256 amount)
        external
        countCall(this.auctionBid.selector)
        advanceBlock
    {
        address account = LEDGER.accountIn(Regime.InAuction, accountSeed);
        if (account == address(0)) return;
        ActionData memory data = _bidBasket(assetSeed, account);
        bytes memory callData = abi.encodeCall(
            AccountV5.auctionBid, (data.assets, data.assetIds, data.assetAmounts, LEDGER.ownerAt(bidderSeed))
        );
        (bytes4 expected, ActionData memory left) = _bidRevert(account, data);

        (bool success, bytes memory result) = _call(this.auctionBid.selector, LIQUIDATOR, account, callData, expected);
        _countWithdrawal(success, result, false);
        if (!success) return;

        LEDGER.setHoldings(account, left);
        uint256 openPosition = LEDGER.getOpenPosition(account);
        CreditorMock(LEDGER.creditorOf(account)).setOpenPosition(account, bound(amount, 0, openPosition));
        ghostAuctionState[account] = getState(account);
    }

    function auctionBoughtIn(uint256 accountSeed, uint256 recipientSeed)
        external
        countCall(this.auctionBoughtIn.selector)
        advanceBlock
    {
        address account = LEDGER.accountIn(Regime.InAuction, accountSeed);
        if (account == address(0)) return;
        address recipient = LEDGER.ownerAt(recipientSeed);
        bytes4 expected;
        if (_isIllegal(recipientSeed)) {
            uint256 kind = (_nextSeed(recipientSeed) >> 2) % 3;
            recipient = kind == 0 ? account : kind == 1 ? address(0) : REFUSING_RECIPIENT;
            expected = kind == 2 ? FactoryErrors.UnsafeRecipient.selector : FactoryErrors.InvalidRecipient.selector;
        }

        (bool success, bytes memory result) = _call(
            this.auctionBoughtIn.selector,
            LIQUIDATOR,
            account,
            abi.encodeCall(AccountV5.auctionBoughtIn, (recipient)),
            expected
        );
        _countWithdrawal(success, result, false);
        if (!success) return;

        LEDGER.setOwner(account, recipient);
        CreditorMock(LEDGER.creditorOf(account)).setOpenPosition(account, 0);
        ghostAuctionState[account] = getState(account);
    }

    function endAuction(uint256 accountSeed, bool isRepaid) external countCall(this.endAuction.selector) advanceBlock {
        address account = LEDGER.accountIn(Regime.InAuction, accountSeed);
        if (account == address(0)) return;

        (bool success, bytes memory result) =
            _call(this.endAuction.selector, LIQUIDATOR, account, abi.encodeCall(AccountV5.endAuction, ()), bytes4(0));
        _countWithdrawal(success, result, false);
        if (!success) return;

        LEDGER.setInAuction(account, false);
        if (isRepaid) CreditorMock(LEDGER.creditorOf(account)).setOpenPosition(account, 0);
    }

    /* //////////////////////////////////////////////////////////////
                             VIEW FUNCTIONS
    ////////////////////////////////////////////////////////////// */

    function getState(address account) public view returns (bytes32 state) {
        state = keccak256(abi.encode(AccountV5(account).creditor(), AccountV5(account).owner(), _storedAssets(account)));
    }

    /* //////////////////////////////////////////////////////////////
                            EXPECTED REVERTS
    ////////////////////////////////////////////////////////////// */

    function _liquidationRevert(address account) internal view returns (bytes4 expected) {
        address creditor = LEDGER.creditorOf(account);
        address numeraire = LEDGER.numeraireOf(account);
        ActionData memory held = LEDGER.getHoldings(account);
        expected = _valuationRevert(creditor, numeraire, held);
        if (expected != bytes4(0)) return expected;

        uint256 liquidationValue;
        if (held.assets.length > 0) {
            if (numeraire != address(0) && LEDGER.getRate(numeraire, 0) == 0) return EMPTY_REVERT;
            for (uint256 i; i < held.assets.length; ++i) {
                (address asset, uint256 id) = (held.assets[i], held.assetIds[i]);
                uint256 usdValue = LEDGER.getUsdValue(creditor, asset, id, held.assetAmounts[i]);
                (,,, uint16 liquidationFactor) =
                    PrimaryAM(LEDGER.moduleOf(asset)).riskParams(creditor, LEDGER.keyOf(asset, id));
                liquidationValue += LEDGER.toNumeraire(numeraire, usdValue) * liquidationFactor;
            }
        }
        uint256 openPosition = LEDGER.getOpenPosition(account);
        if (openPosition == 0 || liquidationValue / 1e4 >= openPosition + LEDGER.getMinimumMargin(account)) {
            expected = AccountErrors.AccountNotLiquidatable.selector;
        }
    }

    function _bidRevert(address account, ActionData memory data)
        internal
        view
        returns (bytes4 expected, ActionData memory left)
    {
        ActionData memory held = LEDGER.getHoldings(account);
        ActionData memory bid = Holdings.create(data.assets.length);
        ActionData memory surplus = LEDGER.getSurplus(account);
        for (uint256 i; i < data.assets.length; ++i) {
            (address asset, uint256 id) = (data.assets[i], data.assetIds[i]);
            if (LEDGER.moduleOf(asset) == address(0)) return (RegistryErrors.UnknownAsset.selector, held);
            uint256 balance = held.amountOf(asset, LEDGER.typeOf(asset) == 1 ? 0 : id);
            if (LEDGER.typeOf(asset) == 2) balance += surplus.amountOf(asset, id);
            bid.set(i, asset, id, data.assetAmounts[i] < balance ? data.assetAmounts[i] : balance);
        }
        (expected, left) = _withdrawalRevert(held, bid);
    }

    /* //////////////////////////////////////////////////////////////
                             HELPER FUNCTIONS
    ////////////////////////////////////////////////////////////// */

    function _bidBasket(uint256 seed, address account) internal view returns (ActionData memory data) {
        ActionData memory held = LEDGER.getHoldings(account);
        ActionData memory surplus = LEDGER.getSurplus(account);
        bool legal = !_isIllegal(seed);
        data = Holdings.create(held.assets.length + 1);
        for (uint256 i; i < held.assets.length; ++i) {
            seed = _nextSeed(seed);
            uint256 amount = held.assetAmounts[i];
            if (seed % 4 == 0) amount = 0;
            else if (seed % 4 == 1) amount = bound(_nextSeed(seed), 1, amount);
            else if (seed % 4 == 2) amount = bound(_nextSeed(seed), amount, type(uint256).max);
            data.set(i, held.assets[i], held.assetIds[i], amount);
        }
        (address asset, uint256 id) = LEDGER.assetAt(0);
        data.set(held.assets.length, asset, id, 0);
        if (legal) return data;

        if (surplus.assets.length > 0 && surplus.assets[0] != address(0)) {
            data.set(held.assets.length, surplus.assets[0], surplus.assetIds[0], 1);
        } else if (held.assets.length > 0 && LEDGER.typeOf(held.assets[0]) == 1) {
            data.set(held.assets.length, held.assets[0], 1, 1);
        }
    }
}
