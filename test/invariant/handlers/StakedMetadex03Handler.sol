/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { ILeafVoter } from "../../utils/fixtures/metadex03/interfaces/ILeafVoter.sol";
import { IMetadex03V2Gauge } from "../../utils/fixtures/metadex03/interfaces/IMetadex03V2Gauge.sol";
import { IMetadex03V2Pool } from "../../utils/fixtures/metadex03/interfaces/IMetadex03V2Pool.sol";
import { Metadex03GaugeHandler } from "./Metadex03GaugeHandler.sol";
import { Metadex03LiquidityHandler } from "./Metadex03LiquidityHandler.sol";
import { StakedMetadex03AM } from "../../../src/asset-modules/Metadex03/StakedMetadex03AM.sol";
import { StakedPositionsHandler } from "./StakedPositionsHandler.sol";
import { StakingAM } from "../../../src/asset-modules/abstracts/AbstractStakingAM.sol";
import { stdError } from "../../../lib/forge-std/src/StdError.sol";

/**
 * @notice Stakes liquidity of Metadex03 pools for several owners, changes their positions and claims their rewards.
 */
// forge-lint: disable-next-item(unsafe-typecast)
contract StakedMetadex03Handler is Metadex03LiquidityHandler, StakedPositionsHandler {
    /* //////////////////////////////////////////////////////////////
                                VARIABLES
    ////////////////////////////////////////////////////////////// */

    address[] internal gauges;

    uint256 internal lastPositionId;

    /* //////////////////////////////////////////////////////////////
                               CONSTRUCTOR
    ////////////////////////////////////////////////////////////// */

    constructor(
        IMetadex03V2Pool[] memory pools_,
        address[] memory gauges_,
        address assetModule,
        Metadex03GaugeHandler gaugeHandler,
        address owner,
        address donor,
        address[] memory positionOwners_,
        address[] memory recipients_
    )
        Metadex03LiquidityHandler(pools_)
        StakedPositionsHandler(assetModule, gaugeHandler, owner, donor, positionOwners_, recipients_)
    {
        gauges = gauges_;
    }

    /* //////////////////////////////////////////////////////////////
                            ACTIONS OF OWNERS
    ////////////////////////////////////////////////////////////// */

    function mint(uint256 poolSeed, uint256 ownerSeed, uint256 liquidity)
        external
        override
        countCall(this.mint.selector)
        advanceBlock
    {
        IMetadex03V2Pool pool = _poolAt(poolSeed);
        address owner = _ownerAt(ownerSeed);
        uint128 amount = _isIllegal(liquidity) ? 0 : _liquidityOf(pool, owner, liquidity);
        (,, bool allowed) = ASSET_MODULE.assetState(address(pool));
        bytes4 expected;
        if (amount == 0) expected = StakingAM.ZeroAmount.selector;
        else if (!allowed) expected = StakingAM.AssetNotAllowed.selector;

        bytes memory data = abi.encodeCall(StakingAM.mint, (address(pool), amount));
        (bool success,) = _call(this.mint.selector, owner, address(ASSET_MODULE), data, expected);
        if (success) lastPositionId++;
    }

    function increaseLiquidity(uint256 positionSeed, uint256 callerSeed, uint256 liquidity)
        external
        countCall(this.increaseLiquidity.selector)
        advanceBlock
    {
        (uint256 positionId, address caller, bytes4 expected) = _drawPosition(positionSeed, callerSeed);
        (address pool,,,) = ASSET_MODULE.positionState(positionId);
        uint128 amount;
        if (pool == address(0)) amount = 1;
        else if (!_isIllegal(liquidity)) amount = _liquidityOf(IMetadex03V2Pool(pool), caller, liquidity);
        if (amount == 0) expected = StakingAM.ZeroAmount.selector;
        else if (expected == bytes4(0)) expected = _claimRevert(positionId);

        bool isPenaltyOpen = _isPenaltyOpen(positionId);
        bytes memory data = abi.encodeCall(StakingAM.increaseLiquidity, (positionId, amount));
        (bool success,,) = _settle(this.increaseLiquidity.selector, positionId, caller, data, expected);
        if (success && isPenaltyOpen) ghostClaimsInPenaltyWindow++;
    }

    function decreaseLiquidity(uint256 positionSeed, uint256 callerSeed, uint256 amount)
        external
        countCall(this.decreaseLiquidity.selector)
        advanceBlock
    {
        (uint256 positionId, address caller, bytes4 expected) = _drawPosition(positionSeed, callerSeed);
        (address pool, uint128 amountStaked,,) = ASSET_MODULE.positionState(positionId);
        if (_isIllegal(amount)) {
            amount = amount % 2 == 0 ? 0 : _boundAbove(amount, amountStaked, ASSET_MODULE.totalStaked(pool));
            if (amount == 0) expected = StakingAM.ZeroAmount.selector;
            else if (expected == bytes4(0)) expected = _selectorOf(stdError.arithmeticError);
        } else {
            amount = bound(amount, 1, amountStaked > 0 ? amountStaked : type(uint128).max);
        }
        bytes memory data = abi.encodeCall(StakingAM.decreaseLiquidity, (positionId, uint128(amount)));
        _exit(this.decreaseLiquidity.selector, positionId, caller, data, expected);
    }

    /* //////////////////////////////////////////////////////////////
                            ACTIONS OF OTHERS
    ////////////////////////////////////////////////////////////// */

    function addAsset(uint256 gaugeSeed, uint256 callerSeed) external countCall(this.addAsset.selector) advanceBlock {
        address gauge = gauges[gaugeSeed % gauges.length];
        address pool = IMetadex03V2Gauge(gauge).stakingToken();
        bytes4 expected =
            ASSET_MODULE.assetToGauge(pool) != address(0) ? StakedMetadex03AM.AssetAlreadySet.selector : bytes4(0);
        bytes memory data = abi.encodeCall(StakedMetadex03AM.addAsset, (gauge));
        _call(this.addAsset.selector, _ownerAt(callerSeed), address(ASSET_MODULE), data, expected);
    }

    function claimDeferredRewards(uint256 positionSeed, uint256 gaugeSeed)
        external
        countCall(this.claimDeferredRewards.selector)
        advanceBlock
    {
        uint256 positionId = positionSeed % (lastPositionId + 2);
        address gauge = gauges[gaugeSeed % gauges.length];
        address staker = ASSET_MODULE.getStaker(positionId);
        bytes4 expected;
        if (ASSET_MODULE.assetToGauge(IMetadex03V2Gauge(gauge).stakingToken()) != gauge) {
            expected = StakedMetadex03AM.GaugeNotValid.selector;
        } else if (isLive(positionId)) {
            expected = StakedMetadex03AM.PositionNotBurned.selector;
        } else if (!isMintable() && IMetadex03V2Gauge(gauge).deferredEmissions(staker) > 0) {
            expected = ILeafVoter.ChainNotActiveOrSunset.selector;
        }
        bytes memory data = abi.encodeCall(StakedMetadex03AM.claimDeferredRewards, (gauge, positionId));
        _call(this.claimDeferredRewards.selector, DONOR, address(ASSET_MODULE), data, expected);
    }

    function depositFor(uint256 positionSeed, uint256 poolSeed, uint256 liquidity)
        external
        countCall(this.depositFor.selector)
        advanceBlock
    {
        // Someone stakes for the staker of a position, minted or not, which a gauge with a penalty refuses.
        uint256 positionId = positionSeed % (lastPositionId + 2);
        (address pool,,,) = ASSET_MODULE.positionState(positionId);
        if (pool == address(0)) pool = address(_poolAt(poolSeed));
        address gauge = _gaugeOf(pool);
        if (GAUGE_HANDLER.minStakeBlocksOf(gauge) > 0) return;

        uint256 amount = _liquidityOf(IMetadex03V2Pool(pool), DONOR, liquidity);
        if (amount == 0) return;
        vm.prank(DONOR);
        IMetadex03V2Pool(pool).approve(gauge, amount);
        bytes memory data = abi.encodeCall(IMetadex03V2Gauge.depositFor, (amount, ASSET_MODULE.getStaker(positionId)));
        _call(this.depositFor.selector, DONOR, gauge, data, bytes4(0));
    }

    /* //////////////////////////////////////////////////////////////
                             HELPER FUNCTIONS
    ////////////////////////////////////////////////////////////// */

    function positionsLength() public view override returns (uint256 length) {
        length = lastPositionId;
    }

    function positionAt(uint256 index) public pure override returns (uint256 positionId) {
        positionId = index + 1;
    }

    function isLive(uint256 positionId) public view override returns (bool live) {
        (, uint128 amountStaked,,) = ASSET_MODULE.positionState(positionId);
        live = amountStaked > 0;
    }

    function storedRewardOf(uint256 positionId) public view override returns (uint256 reward) {
        (,,, reward) = ASSET_MODULE.positionState(positionId);
    }

    function getEarned(uint256 positionId) public view override returns (uint256 earned, uint256 deferred) {
        if (!isLive(positionId)) return (0, 0);
        (IMetadex03V2Gauge gauge, address staker) = _stakeOf(positionId);
        (earned, deferred) = (gauge.earned(staker), gauge.deferredEmissions(staker));
    }

    function _gaugeOf(address pool) internal view returns (address gauge) {
        for (uint256 i; i < gauges.length; ++i) {
            if (IMetadex03V2Gauge(gauges[i]).stakingToken() == pool) gauge = gauges[i];
        }
    }

    function _liquidityOf(IMetadex03V2Pool pool, address owner, uint256 seed) internal returns (uint128 liquidity) {
        // A part of any magnitude of the liquidity the owner holds after adding some, approved for the asset module.
        _addLiquidity(pool, owner, _nextSeed(seed));
        liquidity = uint128(bound(seed, 0, pool.balanceOf(owner) >> (_nextSeed(seed) % 112)));
        vm.prank(owner);
        pool.approve(address(ASSET_MODULE), liquidity);
    }

    function _stakeOf(uint256 positionId) internal view returns (IMetadex03V2Gauge gauge, address staker) {
        (address pool,,,) = ASSET_MODULE.positionState(positionId);
        gauge = IMetadex03V2Gauge(ASSET_MODULE.assetToGauge(pool));
        staker = ASSET_MODULE.getStaker(positionId);
    }

    function _isPenaltyOpen(uint256 positionId) internal view override returns (bool isOpen) {
        if (!isLive(positionId)) return false;
        (IMetadex03V2Gauge gauge, address staker) = _stakeOf(positionId);
        isOpen = vm.getBlockNumber() < gauge.depositBlock(staker) + GAUGE_HANDLER.minStakeBlocksOf(address(gauge));
    }

    function _burnRevert() internal pure override returns (bytes4 expected) {
        expected = StakingAM.ZeroAmount.selector;
    }

    function _claimRevert(uint256 positionId) internal override returns (bytes4 expected) {
        if (_isPenaltyOpen(positionId)) return StakedMetadex03AM.PenaltyWindowOpen.selector;
        expected = super._claimRevert(positionId);
    }

    function _emergencyRevert(uint256 positionId) internal view override returns (bytes4 expected) {
        (IMetadex03V2Gauge gauge,) = _stakeOf(positionId);
        if (!GAUGE_HANDLER.isEmergencyWithdrawEnabledOf(address(gauge))) {
            expected = IMetadex03V2Gauge.EmergencyWithdrawDisabled.selector;
        }
    }
}
