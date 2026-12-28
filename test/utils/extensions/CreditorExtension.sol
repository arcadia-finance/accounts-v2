/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { Creditor } from "../../../src/abstracts/Creditor.sol";

// forge-lint: disable-next-item(empty-block)
contract CreditorExtension is Creditor {
    /* //////////////////////////////////////////////////////////////
                                CONSTRUCTOR
    ////////////////////////////////////////////////////////////// */

    constructor(address riskManager_) Creditor(riskManager_) { }

    /* //////////////////////////////////////////////////////////////
                                LOGIC
    ////////////////////////////////////////////////////////////// */

    function setAccountVersion(uint256 accountVersion, bool isValid) external {
        _setAccountVersion(accountVersion, isValid);
    }

    function openMarginAccount(uint256)
        external
        override
        returns (bool success, address numeraire, address liquidator, uint256 minimumMargin)
    { }

    function closeMarginAccount(address) external override { }

    function getOpenPosition(address) external view override returns (uint256 openPosition) { }

    function _flashActionCallback(address, bytes calldata) internal virtual override { }

    function startLiquidation(address, uint256) external override returns (uint256 openPosition) { }
}
