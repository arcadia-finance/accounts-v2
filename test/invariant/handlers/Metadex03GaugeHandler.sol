/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { BaseHandler } from "./BaseHandler.sol";
import { ILeafVoter } from "../../utils/fixtures/metadex03/interfaces/ILeafVoter.sol";
import { IMetadex03V2GaugeFactory } from "../../utils/fixtures/metadex03/interfaces/IMetadex03V2GaugeFactory.sol";

/**
 * @notice Changes the emissions of gauges, the status of the chain and the settings of the gauge factories.
 */
// forge-lint: disable-next-item(unsafe-typecast)
contract Metadex03GaugeHandler is BaseHandler {
    /* //////////////////////////////////////////////////////////////
                                CONSTANTS
    ////////////////////////////////////////////////////////////// */

    uint256 internal constant MIN_REDEEM_AMOUNT = 1_000_000;
    uint256 internal constant MAX_BASE_RATE = 730_750_818_665_456_651_398_700_951_213;
    uint256 internal constant MAX_BLOCKS = 1 days / BLOCK_TIME;
    uint256 internal constant MAX_PIPS = 1_000_000;
    uint128 internal constant VOTING_POWER = 1e18;

    /* //////////////////////////////////////////////////////////////
                                VARIABLES
    ////////////////////////////////////////////////////////////// */

    address internal immutable FACTORY_ADMIN;
    ILeafVoter internal immutable LEAF_VOTER;
    address internal immutable VOTER_ADMIN;
    address internal immutable MESSAGE_ORCHESTRATOR;
    address public immutable REFERRAL;

    address[] internal gauges;
    IMetadex03V2GaugeFactory[] internal gaugeFactories;

    mapping(address gaugeFactory => bool enabled) public isEmergencyWithdrawEnabled;
    mapping(address gauge => uint256 share) public referralShareOf;
    mapping(address gauge => uint256 minStakeBlocks) public minStakeBlocksOf;

    /* //////////////////////////////////////////////////////////////
                               CONSTRUCTOR
    ////////////////////////////////////////////////////////////// */

    constructor(
        address[] memory gauges_,
        IMetadex03V2GaugeFactory[] memory gaugeFactories_,
        ILeafVoter leafVoter,
        address messageOrchestrator,
        address voterAdmin,
        address factoryAdmin,
        address referral
    ) {
        gauges = gauges_;
        gaugeFactories = gaugeFactories_;
        LEAF_VOTER = leafVoter;
        MESSAGE_ORCHESTRATOR = messageOrchestrator;
        VOTER_ADMIN = voterAdmin;
        FACTORY_ADMIN = factoryAdmin;
        REFERRAL = referral;
    }

    /* //////////////////////////////////////////////////////////////
                                 ACTIONS
    ////////////////////////////////////////////////////////////// */

    function setEmissions(uint256 emissions) external countCall(this.setEmissions.selector) advanceBlock {
        // Emissions per second around the amount the root handler redeems from, or up to the highest rate.
        emissions = bound(emissions, 0, _nextSeed(emissions) % 2 == 0 ? MIN_REDEEM_AMOUNT : MAX_BASE_RATE / 1 weeks);
        ILeafVoter.TokenSnapshot memory snapshot =
            ILeafVoter.TokenSnapshot({ staked: VOTING_POWER, stakeEnd: 0, isPermanent: true });
        for (uint256 i; i < gauges.length; ++i) {
            bytes memory data = abi.encodeCall(
                ILeafVoter.applyChainAllocation, (uint256(uint160(gauges[i])), 0, emissions, true, false, snapshot)
            );
            _call(this.setEmissions.selector, MESSAGE_ORCHESTRATOR, address(LEAF_VOTER), data, bytes4(0));
        }
    }

    function setChainStatus(uint256 statusSeed) external countCall(this.setChainStatus.selector) advanceBlock {
        // An active chain in half of the draws, a sunset chain can only be suspended.
        ILeafVoter.ChainStatus current = LEAF_VOTER.chainStatus();
        ILeafVoter.ChainStatus status = ILeafVoter.ChainStatus.Active;
        if (_nextSeed(statusSeed) % 2 == 0) status = ILeafVoter.ChainStatus(bound(statusSeed, 2, 4));
        if (current == ILeafVoter.ChainStatus.Sunset) status = ILeafVoter.ChainStatus.Suspended;
        if (status == current) status = ILeafVoter.ChainStatus.Active;
        if (current == ILeafVoter.ChainStatus.Suspended && status == ILeafVoter.ChainStatus.Paused) {
            status = ILeafVoter.ChainStatus.Active;
        }
        if (status == current) return;
        bytes memory data = abi.encodeCall(ILeafVoter.setChainStatus, (status));
        _call(this.setChainStatus.selector, VOTER_ADMIN, address(LEAF_VOTER), data, bytes4(0));
    }

    function setPenalty(uint256 factorySeed, uint256 minStakeBlocks, uint256 penaltyRate)
        external
        countCall(this.setPenalty.selector)
        advanceBlock
    {
        // No penalty, a window that can pass, or one that stays open.
        IMetadex03V2GaugeFactory gaugeFactory = gaugeFactories[factorySeed % gaugeFactories.length];
        uint256 seed = _nextSeed(minStakeBlocks);
        minStakeBlocks = bound(minStakeBlocks, 1, seed % 4 == 0 ? type(uint128).max : MAX_BLOCKS);
        penaltyRate = bound(penaltyRate, 1, MAX_PIPS);
        if (seed % 2 == 1) (minStakeBlocks, penaltyRate) = (0, 0);
        bytes memory data = abi.encodeCall(IMetadex03V2GaugeFactory.setPenaltyConfig, (minStakeBlocks, penaltyRate));
        _call(this.setPenalty.selector, FACTORY_ADMIN, address(gaugeFactory), data, bytes4(0));
        for (uint256 i; i < gauges.length; ++i) {
            if (!gaugeFactory.isGauge(gauges[i])) continue;
            data = abi.encodeCall(IMetadex03V2GaugeFactory.setMinStakeBlocks, (gauges[i], minStakeBlocks));
            _call(this.setPenalty.selector, FACTORY_ADMIN, address(gaugeFactory), data, bytes4(0));
            minStakeBlocksOf[gauges[i]] = minStakeBlocks;
        }
    }

    function setReferral(uint256 gaugeSeed, uint256 share) external countCall(this.setReferral.selector) advanceBlock {
        address gauge = gauges[gaugeSeed % gauges.length];
        share = _nextSeed(share) % 2 == 0 ? 0 : bound(share, 1, MAX_PIPS);
        bytes memory data = abi.encodeCall(
            IMetadex03V2GaugeFactory.setReferralConfig, (gauge, share == 0 ? address(0) : REFERRAL, share)
        );
        (bool success,) = _call(this.setReferral.selector, FACTORY_ADMIN, address(_factoryOf(gauge)), data, bytes4(0));
        if (success) referralShareOf[gauge] = share;
    }

    function setEmergencyWithdrawEnabled(uint256 factorySeed, bool enabled)
        external
        countCall(this.setEmergencyWithdrawEnabled.selector)
        advanceBlock
    {
        address gaugeFactory = address(gaugeFactories[factorySeed % gaugeFactories.length]);
        bytes memory data = abi.encodeCall(IMetadex03V2GaugeFactory.setEmergencyWithdrawEnabled, (enabled));
        _call(this.setEmergencyWithdrawEnabled.selector, FACTORY_ADMIN, gaugeFactory, data, bytes4(0));
        isEmergencyWithdrawEnabled[gaugeFactory] = enabled;
    }

    function passBlocks(uint256 blocks) external countCall(this.passBlocks.selector) advanceBlock {
        blocks = bound(blocks, 1, MAX_BLOCKS);
        vm.roll(vm.getBlockNumber() + blocks);
        vm.warp(vm.getBlockTimestamp() + blocks * BLOCK_TIME);
        successes[this.passBlocks.selector]++;
    }

    /* //////////////////////////////////////////////////////////////
                             HELPER FUNCTIONS
    ////////////////////////////////////////////////////////////// */

    function isEmergencyWithdrawEnabledOf(address gauge) external view returns (bool enabled) {
        enabled = isEmergencyWithdrawEnabled[address(_factoryOf(gauge))];
    }

    function _factoryOf(address gauge) internal view returns (IMetadex03V2GaugeFactory gaugeFactory) {
        for (uint256 i; i < gaugeFactories.length; ++i) {
            if (gaugeFactories[i].isGauge(gauge)) return gaugeFactories[i];
        }
    }
}
