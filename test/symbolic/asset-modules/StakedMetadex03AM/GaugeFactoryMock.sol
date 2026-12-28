/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { IGaugeFactory } from "../../../../lib/metadex/V3/src/interfaces/factories/IGaugeFactory.sol";

contract GaugeFactoryMock {
    /* //////////////////////////////////////////////////////////////
                                STORAGE
    ////////////////////////////////////////////////////////////// */

    IGaugeFactory.PenaltyConfig internal penaltyConfig;
    uint256 internal referralShare;

    /* //////////////////////////////////////////////////////////////
                                LOGIC
    ////////////////////////////////////////////////////////////// */

    function setConfig(uint256 minStakeBlocks, uint256 penaltyRate, uint256 referralShare_) external {
        penaltyConfig = IGaugeFactory.PenaltyConfig(minStakeBlocks, penaltyRate);
        referralShare = referralShare_;
    }

    function effectivePenaltyConfig(address) external view returns (IGaugeFactory.PenaltyConfig memory) {
        return penaltyConfig;
    }

    function emergencyWithdrawEnabled() external pure returns (bool) {
        return true;
    }

    function recordGaugeTape(uint256) external { }

    function referralConfig(address) external view returns (address referral, uint256 share) {
        return (address(this), referralShare);
    }
}
