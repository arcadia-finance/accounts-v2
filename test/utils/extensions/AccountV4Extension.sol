/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { AccountV4 } from "../../../src/accounts/AccountV4.sol";

contract AccountV4Extension is AccountV4 {
    constructor(address factory, address accountsGuard, address merklDistributor)
        AccountV4(factory, accountsGuard, merklDistributor)
    { }

    function getLocked() external view returns (uint256 locked_) {
        locked_ = locked;
    }

    function setLocked(uint8 locked_) external {
        locked = locked_;
    }

    function setLastActionTimestamp(uint32 lastActionTimestamp_) external {
        lastActionTimestamp = lastActionTimestamp_;
    }

    function setOwner(address newOwner) public {
        owner = newOwner;
    }

    function setRegistry(address registry_) public {
        registry = registry_;
    }

    function setLiquidator(address liquidator_) public {
        liquidator = liquidator_;
    }

    function setMinimumMargin(uint96 minimumMargin_) public {
        minimumMargin = minimumMargin_;
    }

    function setNumeraire(address numeraire_) public {
        numeraire = numeraire_;
    }

    function getLengths() external view returns (uint256, uint256, uint256, uint256, uint256) {
        return (
            erc20Stored.length, erc721Stored.length, erc721TokenIds.length, erc1155Stored.length, erc1155TokenIds.length
        );
    }

    function getCoolDownPeriod() public pure returns (uint256 coolDownPeriod) {
        coolDownPeriod = COOL_DOWN_PERIOD;
    }

    function setAssetManager(address assetManager, bool value) external {
        isAssetManager[msg.sender][assetManager] = value;
    }
}
