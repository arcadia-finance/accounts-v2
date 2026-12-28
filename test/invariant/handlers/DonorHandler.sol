/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { ActionData } from "../../../src/interfaces/IActionBase.sol";
import { BaseHandler } from "./BaseHandler.sol";
import { ERC20Mock } from "../../utils/mocks/tokens/ERC20Mock.sol";
import { ERC721Mock } from "../../utils/mocks/tokens/ERC721Mock.sol";
import { ERC1155Mock } from "../../utils/mocks/tokens/ERC1155Mock.sol";
import { Holdings } from "../libraries/Holdings.sol";
import { Ledger } from "./Ledger.sol";

/**
 * @notice Sends tokens straight to accounts.
 */
contract DonorHandler is BaseHandler {
    using Holdings for ActionData;

    /* //////////////////////////////////////////////////////////////
                                VARIABLES
    ////////////////////////////////////////////////////////////// */

    Ledger internal immutable LEDGER;

    /* //////////////////////////////////////////////////////////////
                               CONSTRUCTOR
    ////////////////////////////////////////////////////////////// */

    constructor(Ledger ledger) {
        LEDGER = ledger;
    }

    /* //////////////////////////////////////////////////////////////
                                 ACTIONS
    ////////////////////////////////////////////////////////////// */

    function donate(uint256 accountSeed, uint256 assetSeed, uint256 amount)
        external
        countCall(this.donate.selector)
        advanceBlock
    {
        address account = LEDGER.accountAt(accountSeed);
        (address asset, uint256 id) = LEDGER.assetAt(assetSeed);
        amount = bound(amount, 1, LEDGER.MAX_AMOUNT());
        uint256 assetType = LEDGER.typeOf(asset);
        bool isRefused = assetType == 3 && LEDGER.versionOf(account) != 4 && LEDGER.versionOf(account) != 5;
        if (_isIllegal(assetSeed) || isRefused) {
            (asset, id) = (address(0), 0);
            vm.deal(account, account.balance + amount);
        } else if (assetType == 1) {
            ERC20Mock(asset).mint(account, amount);
        } else if (assetType == 2) {
            (id, amount) = (LEDGER.useTokenId(), 1);
            ERC721Mock(asset).mint(account, id);
        } else {
            ERC1155Mock(asset).mint(account, id, amount);
        }

        ActionData memory data = Holdings.create(1);
        data.set(0, asset, id, amount);
        LEDGER.setSurplus(account, LEDGER.getSurplus(account).join(data));
        successes[this.donate.selector]++;
    }
}
