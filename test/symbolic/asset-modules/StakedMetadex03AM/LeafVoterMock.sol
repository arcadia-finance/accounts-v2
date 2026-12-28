/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { ERC20Mock } from "../../../utils/mocks/tokens/ERC20Mock.sol";
import { ILeafVoter } from "../../../../src/asset-modules/Metadex03/interfaces/ILeafVoter.sol";
import { RootEmissionsHandler } from "../../../../lib/metadex/V3/src/handlers/RootEmissionsHandler.sol";

contract LeafVoterMock {
    /* //////////////////////////////////////////////////////////////
                                CONSTANTS
    ////////////////////////////////////////////////////////////// */

    ERC20Mock internal immutable REWARD_TOKEN;
    RootEmissionsHandler public immutable HANDLER;

    /* //////////////////////////////////////////////////////////////
                                STORAGE
    ////////////////////////////////////////////////////////////// */

    uint256 public MIN_REDEEM_AMOUNT;
    ILeafVoter.ChainStatus public chainStatus;
    bool internal isRoot;
    bool internal mintReverts;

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

    function setChain(bool isRoot_, uint256 minRedeemAmount, ILeafVoter.ChainStatus chainStatus_, bool mintReverts_)
        external
    {
        isRoot = isRoot_;
        MIN_REDEEM_AMOUNT = minRedeemAmount;
        chainStatus = chainStatus_;
        mintReverts = mintReverts_;
    }

    function FACTORY_REGISTRY() external view returns (address) {
        return address(this);
    }

    function projectedCumulativeRewardShare(address) external pure returns (uint256) {
        return 0;
    }

    function settleGauge(address) external returns (uint256) { }

    function forfeitEmissions(uint128) external { }

    function mintEmissions(address[] calldata recipients, uint128[] calldata amounts) external {
        requireMintable();
        if (isRoot) HANDLER.handleEmissions(recipients, amounts);
        else REWARD_TOKEN.mint(recipients[0], amounts[0]);
    }

    function redeem(uint256 amount, address recipient, uint256, address) external payable {
        requireMintable();
        REWARD_TOKEN.mint(recipient, amount);
    }

    function requireMintable() internal view {
        require(!mintReverts);
        require(chainStatus == ILeafVoter.ChainStatus.Active || chainStatus == ILeafVoter.ChainStatus.Sunset);
    }
}
