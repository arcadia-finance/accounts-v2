/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { ERC20Mock } from "../../../utils/mocks/tokens/ERC20Mock.sol";
import { ILeafVoter } from "../../../../src/asset-modules/Metadex03/interfaces/ILeafVoter.sol";
import { RootEmissionsHandler } from "../../../../lib/metadex/V3/src/handlers/RootEmissionsHandler.sol";

contract GaugeMock {
    /* //////////////////////////////////////////////////////////////
                                CONSTANTS
    ////////////////////////////////////////////////////////////// */

    ERC20Mock internal immutable REWARD_TOKEN;
    RootEmissionsHandler public immutable HANDLER;

    /* //////////////////////////////////////////////////////////////
                                STORAGE
    ////////////////////////////////////////////////////////////// */

    ILeafVoter.ChainStatus public chainStatus;
    mapping(address account => uint256) public deferredEmissions;
    mapping(uint256 id => uint256) public emissions;
    bool internal isRoot;
    uint256 public MIN_REDEEM_AMOUNT;

    /* //////////////////////////////////////////////////////////////
                                CONSTRUCTOR
    ////////////////////////////////////////////////////////////// */

    constructor(address rewardToken) {
        HANDLER = new RootEmissionsHandler(address(this));
        REWARD_TOKEN = ERC20Mock(rewardToken);
    }

    /* //////////////////////////////////////////////////////////////
                                LOGIC
    ////////////////////////////////////////////////////////////// */

    function setChain(bool isRoot_, uint256 minRedeemAmount, ILeafVoter.ChainStatus chainStatus_) external {
        isRoot = isRoot_;
        MIN_REDEEM_AMOUNT = minRedeemAmount;
        chainStatus = chainStatus_;
    }

    function setEmissions(address account, uint256 deferred, uint256 id, uint256 amount) external {
        deferredEmissions[account] = deferred;
        emissions[id] = amount;
    }

    function earned(address account, uint256[] calldata ids) external view returns (uint256 amount) {
        amount = deferredEmissions[account];
        for (uint256 i; i < ids.length; ++i) {
            amount += emissions[ids[i]];
        }
    }

    function claimEmissions(address account, address recipient, uint256[] calldata ids) external {
        require(msg.sender == account, "NA");
        require(recipient != address(0), "ZA");
        uint256 amount = deferredEmissions[account];
        require(ids.length > 0 || amount > 0, "NS");
        delete deferredEmissions[account];
        for (uint256 i; i < ids.length; ++i) {
            amount += emissions[ids[i]];
            delete emissions[ids[i]];
        }
        if (amount > 0) this.mintEmissions(recipient, amount);
    }

    function withdraw(uint256 id) external {
        uint256 amount = emissions[id];
        if (amount == 0) return;
        delete emissions[id];
        try this.mintEmissions(msg.sender, amount) { }
        catch {
            deferredEmissions[msg.sender] += amount;
        }
    }

    function mintEmissions(address recipient, uint256 amount) external {
        requireMintable();
        if (!isRoot) {
            REWARD_TOKEN.mint(recipient, amount);
            return;
        }
        address[] memory recipients = new address[](1);
        uint128[] memory amounts = new uint128[](1);
        recipients[0] = recipient;
        // forge-lint: disable-next-line(unsafe-typecast)
        amounts[0] = uint128(amount);
        HANDLER.handleEmissions(recipients, amounts);
    }

    function redeem(uint256 amount, address recipient, uint256, address) external payable {
        requireMintable();
        require(amount >= MIN_REDEEM_AMOUNT, "MRA");
        REWARD_TOKEN.mint(recipient, amount);
    }

    function requireMintable() internal view {
        require(chainStatus == ILeafVoter.ChainStatus.Active || chainStatus == ILeafVoter.ChainStatus.Sunset, "CS");
    }
}
