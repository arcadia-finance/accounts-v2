/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { ConcentratedLiquidityHandler } from "./ConcentratedLiquidityHandler.sol";
import { ICLPoolExtension } from "../../utils/fixtures/slipstream/extensions/interfaces/ICLPoolExtension.sol";
import { ILeafVoter } from "../../utils/fixtures/metadex03/interfaces/ILeafVoter.sol";
import { IMetadex03CLGauge } from "../../../src/asset-modules/Metadex03/interfaces/IMetadex03CLGauge.sol";
import {
    INonfungiblePositionManagerExtension
} from "../../utils/fixtures/slipstream/extensions/interfaces/INonfungiblePositionManagerExtension.sol";
import { Metadex03GaugeHandler } from "./Metadex03GaugeHandler.sol";
import { StakedMetadex03CLAM } from "../../../src/asset-modules/Metadex03/StakedMetadex03CLAM.sol";
import { StakedPositionsHandler } from "./StakedPositionsHandler.sol";
import { StakedSlipstreamAM } from "../../../src/asset-modules/Slipstream/StakedSlipstreamAM.sol";

/**
 * @notice Stakes concentrated liquidity positions of several owners, burns them, claims their rewards and swaps.
 */
// forge-lint: disable-next-item(unsafe-typecast)
contract StakedMetadex03CLHandler is ConcentratedLiquidityHandler, StakedPositionsHandler {
    /* //////////////////////////////////////////////////////////////
                                VARIABLES
    ////////////////////////////////////////////////////////////// */

    INonfungiblePositionManagerExtension internal immutable POSITION_MANAGER;

    address[] internal gauges;
    address[] internal pools;
    uint256[] internal positionIds;

    // The calls of owners that changed the reward balance by more than the root handler released.
    uint256 public ghostRewardBalanceChanges;

    mapping(uint256 positionId => uint256 blockNumber) internal stakeBlockOf;
    mapping(uint256 positionId => address pool) internal poolOf;

    /* //////////////////////////////////////////////////////////////
                               CONSTRUCTOR
    ////////////////////////////////////////////////////////////// */

    constructor(
        address[] memory pools_,
        address[] memory gauges_,
        address assetModule,
        INonfungiblePositionManagerExtension positionManager,
        Metadex03GaugeHandler gaugeHandler,
        address owner,
        address donor,
        address[] memory positionOwners_,
        address[] memory recipients_
    ) StakedPositionsHandler(assetModule, gaugeHandler, owner, donor, positionOwners_, recipients_) {
        gauges = gauges_;
        pools = pools_;
        POSITION_MANAGER = positionManager;
    }

    /* //////////////////////////////////////////////////////////////
                            ACTIONS OF OWNERS
    ////////////////////////////////////////////////////////////// */

    function mint(uint256 poolSeed, uint256 ownerSeed, uint256 liquiditySeed)
        external
        override
        countCall(this.mint.selector)
        advanceBlock
    {
        // A new position, one that was staked before, one without liquidity, or an id above the maximum.
        address owner = _ownerAt(ownerSeed);
        address pool = pools[poolSeed % pools.length];
        uint256 tokenId;
        if (positionIds.length > 0 && _isIllegal(ownerSeed)) {
            tokenId = positionIds[ownerSeed % positionIds.length];
            if (isLive(tokenId)) return;
            (owner, pool) = (POSITION_MANAGER.ownerOf(tokenId), poolOf[tokenId]);
        } else {
            tokenId = _mintPosition(address(POSITION_MANAGER), false, pool, owner, liquiditySeed);
            if (tokenId == 0) return;
        }
        if (_nextSeed(liquiditySeed) % 8 == 0) _removeLiquidity(tokenId, owner);
        vm.prank(owner);
        POSITION_MANAGER.approve(address(ASSET_MODULE), tokenId);
        if (_nextSeed(_nextSeed(ownerSeed)) % 8 == 0) {
            tokenId = bound(tokenId, uint256(type(uint96).max) + 1, type(uint256).max);
        }

        uint256 balance = REWARD_TOKEN.balanceOf(address(ASSET_MODULE));
        bytes4 expected = _mintRevert(tokenId, pool);
        bytes memory data = abi.encodeWithSignature("mint(uint256)", tokenId);
        (bool success,) = _call(this.mint.selector, owner, address(ASSET_MODULE), data, expected);
        if (!success) return;
        if (REWARD_TOKEN.balanceOf(address(ASSET_MODULE)) != balance) ghostRewardBalanceChanges++;
        stakeBlockOf[tokenId] = vm.getBlockNumber();
        if (poolOf[tokenId] == address(0)) positionIds.push(tokenId);
        poolOf[tokenId] = pool;
    }

    /* //////////////////////////////////////////////////////////////
                            ACTIONS OF OTHERS
    ////////////////////////////////////////////////////////////// */

    function increaseLiquidity(uint256 positionSeed, uint256 amount)
        external
        countCall(this.increaseLiquidity.selector)
        advanceBlock
    {
        // The position manager lets nobody but its gauge change the liquidity of a staked position.
        uint256 positionId = _livePositionAt(positionSeed);
        if (!isLive(positionId)) return;
        amount = bound(amount, 1, type(uint128).max);
        (,, address token0, address token1,,,,,,,,) = POSITION_MANAGER.positions(positionId);
        _fundAndApprove(token0, address(POSITION_MANAGER), amount);
        _fundAndApprove(token1, address(POSITION_MANAGER), amount);
        bytes memory data = abi.encodeCall(
            INonfungiblePositionManagerExtension.increaseLiquidity,
            (INonfungiblePositionManagerExtension.IncreaseLiquidityParams({
                    tokenId: positionId,
                    amount0Desired: amount,
                    amount1Desired: amount,
                    amount0Min: 0,
                    amount1Min: 0,
                    deadline: type(uint256).max
                }))
        );
        _call(this.increaseLiquidity.selector, address(this), address(POSITION_MANAGER), data, _errorOf("NG"));
    }

    function swap(uint256 poolSeed, uint256 tickSeed) external countCall(this.swap.selector) advanceBlock {
        _swapTo(this.swap.selector, pools[poolSeed % pools.length], tickSeed);
    }

    function claimDeferredRewards(uint256 gaugeSeed)
        external
        countCall(this.claimDeferredRewards.selector)
        advanceBlock
    {
        address gauge = _isIllegal(gaugeSeed) ? DONOR : gauges[gaugeSeed % gauges.length];
        bytes4 expected;
        if (gauge == DONOR) {
            expected = StakedSlipstreamAM.GaugeNotValid.selector;
        } else if (!isMintable() && IMetadex03CLGauge(gauge).deferredEmissions(address(ASSET_MODULE)) > 0) {
            expected = ILeafVoter.ChainNotActiveOrSunset.selector;
        }
        bytes memory data = abi.encodeCall(StakedMetadex03CLAM.claimDeferredRewards, (gauge));
        _call(this.claimDeferredRewards.selector, DONOR, address(ASSET_MODULE), data, expected);
    }

    function addGauge(uint256 gaugeSeed, uint256 callerSeed) external countCall(this.addGauge.selector) advanceBlock {
        address caller = _isIllegal(callerSeed) ? _ownerAt(callerSeed) : OWNER;
        bytes4 expected = caller == OWNER ? bytes4(0) : _errorOf("UNAUTHORIZED");
        bytes memory data = abi.encodeCall(StakedSlipstreamAM.addGauge, (gauges[gaugeSeed % gauges.length]));
        _call(this.addGauge.selector, caller, address(ASSET_MODULE), data, expected);
    }

    /* //////////////////////////////////////////////////////////////
                             HELPER FUNCTIONS
    ////////////////////////////////////////////////////////////// */

    function positionsLength() public view override returns (uint256 length) {
        length = positionIds.length;
    }

    function positionAt(uint256 index) public view override returns (uint256 positionId) {
        positionId = positionIds[index];
    }

    function isLive(uint256 positionId) public view override returns (bool live) {
        (,, uint128 liquidity,) = _module().positionState(positionId);
        live = liquidity > 0;
    }

    function storedRewardOf(uint256) public pure override returns (uint256 reward) { }

    function getEarned(uint256 positionId) public view override returns (uint256 earned, uint256 deferred) {
        // The emissions the gauge deferred are one amount for all positions.
        if (!isLive(positionId)) return (0, 0);
        (,,, address gauge) = _module().positionState(positionId);
        uint256[] memory tokenIds = new uint256[](1);
        tokenIds[0] = positionId;
        earned = IMetadex03CLGauge(gauge).earned(address(ASSET_MODULE), tokenIds);
        deferred = IMetadex03CLGauge(gauge).deferredEmissions(address(ASSET_MODULE));
    }

    function _module() internal view returns (StakedMetadex03CLAM module) {
        module = StakedMetadex03CLAM(address(ASSET_MODULE));
    }

    function _mintRevert(uint256 tokenId, address pool) internal view returns (bytes4 expected) {
        if (tokenId > type(uint96).max) return StakedSlipstreamAM.InvalidId.selector;
        (,,,,,,, uint128 liquidity,,,,) = POSITION_MANAGER.positions(tokenId);
        if (liquidity == 0) return StakedSlipstreamAM.ZeroLiquidity.selector;
        if (_module().poolToGauge(pool) == address(0)) expected = StakedSlipstreamAM.GaugeNotValid.selector;
    }

    function _removeLiquidity(uint256 tokenId, address owner) internal {
        (,,,,,,, uint128 liquidity,,,,) = POSITION_MANAGER.positions(tokenId);
        if (liquidity == 0) return;
        vm.prank(owner);
        POSITION_MANAGER.decreaseLiquidity(
            INonfungiblePositionManagerExtension.DecreaseLiquidityParams({
                tokenId: tokenId, liquidity: liquidity, amount0Min: 0, amount1Min: 0, deadline: type(uint256).max
            })
        );
    }

    function _isPenaltyOpen(uint256 positionId) internal view override returns (bool isOpen) {
        if (!isLive(positionId)) return false;
        (,,, address gauge) = _module().positionState(positionId);
        isOpen = vm.getBlockNumber() < stakeBlockOf[positionId] + GAUGE_HANDLER.minStakeBlocksOf(gauge);
    }

    function _burnRevert() internal pure override returns (bytes4 expected) {
        expected = StakedSlipstreamAM.NotOwner.selector;
    }

    function _emergencyRevert(uint256 positionId) internal view override returns (bytes4 expected) {
        (,,, address gauge) = _module().positionState(positionId);
        if (!GAUGE_HANDLER.isEmergencyWithdrawEnabledOf(gauge)) expected = _errorOf("NE");
    }

    function _earningsOf(uint256 positionId)
        internal
        override
        returns (uint256 reward, uint256 earned, uint256 deferred)
    {
        // A pool that was settled in this block pays no more emissions in it, as a pool without staked liquidity.
        if (isLive(positionId)) {
            (,,, address gauge) = _module().positionState(positionId);
            address pool = IMetadex03CLGauge(gauge).pool();
            (, bytes memory lastUpdated) = pool.staticcall(abi.encodeWithSignature("lastUpdated()"));
            if (abi.decode(lastUpdated, (uint256)) == vm.getBlockTimestamp()) {
                vm.mockCall(pool, abi.encodeCall(ICLPoolExtension.stakedLiquidity, ()), abi.encode(0));
            }
        }
        (reward, earned, deferred) = super._earningsOf(positionId);
        vm.clearMockedCalls();
    }

    function _settle(bytes4 selector, uint256 positionId, address caller, bytes memory data, bytes4 expected)
        internal
        override
        returns (bool success, uint256 paid, bytes memory result)
    {
        uint256 balance = REWARD_TOKEN.balanceOf(address(ASSET_MODULE));
        uint256 heldEmissions = getHeldEmissions();
        (success, paid, result) = super._settle(selector, positionId, caller, data, expected);
        if (getHeldEmissions() < heldEmissions) balance += heldEmissions;
        if (REWARD_TOKEN.balanceOf(address(ASSET_MODULE)) != balance) ghostRewardBalanceChanges++;
    }
}
