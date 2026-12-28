/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { ERC20Mock } from "../../utils/mocks/tokens/ERC20Mock.sol";
import { FixedPointMathLib } from "../../../lib/solmate/src/utils/FixedPointMathLib.sol";
import { IMetadex03V2Pool } from "../../utils/fixtures/metadex03/interfaces/IMetadex03V2Pool.sol";
import { Metadex03LiquidityHandler } from "./Metadex03LiquidityHandler.sol";
import { stdError } from "../../../lib/forge-std/src/StdError.sol";
import { WrappedAerodromeAM } from "../../../src/asset-modules/Aerodrome-Finance/WrappedAerodromeAM.sol";
import { WrappedMetadex03AM } from "../../../src/asset-modules/Metadex03/WrappedMetadex03AM.sol";

/**
 * @notice Wraps liquidity of Metadex03 pools for several owners, changes their positions and claims their fees.
 */
// forge-lint: disable-next-item(unsafe-typecast)
contract WrappedMetadex03Handler is Metadex03LiquidityHandler {
    using FixedPointMathLib for uint256;

    /* //////////////////////////////////////////////////////////////
                                VARIABLES
    ////////////////////////////////////////////////////////////// */

    address internal immutable OWNER;
    WrappedMetadex03AM internal immutable WRAPPED_METADEX03_AM;

    address[] internal positionOwners;

    uint256 public positionsLength;
    // The payments of fees, those of a position next to donated liquidity, and those that differ from the view.
    uint256 public ghostClaims;
    uint256 public ghostClaimsWithDonatedLiquidity;
    uint256 public ghostClaimsUnequalToView;
    // The payments of a position whose fees per liquidity do not fit a counter.
    uint256 public ghostClaimsPastTheCounters;
    // The positions that got liquidity, and those whose fees changed by it.
    uint256 public ghostLiquidityAdded;
    uint256 public ghostFeesFromBefore;

    /* //////////////////////////////////////////////////////////////
                               CONSTRUCTOR
    ////////////////////////////////////////////////////////////// */

    constructor(
        IMetadex03V2Pool[] memory pools_,
        WrappedMetadex03AM wrappedMetadex03AM,
        address owner,
        address[] memory positionOwners_
    ) Metadex03LiquidityHandler(pools_) {
        OWNER = owner;
        WRAPPED_METADEX03_AM = wrappedMetadex03AM;
        positionOwners = positionOwners_;
    }

    /* //////////////////////////////////////////////////////////////
                                 ACTIONS
    ////////////////////////////////////////////////////////////// */

    function addAsset(uint256 poolSeed, uint256 callerSeed) external countCall(this.addAsset.selector) advanceBlock {
        address pool = _isIllegal(callerSeed) ? address(this) : address(_poolAt(poolSeed));
        bytes4 expected = pool == address(this) ? WrappedAerodromeAM.PoolNotAllowed.selector : bytes4(0);
        bytes memory data = abi.encodeCall(WrappedAerodromeAM.addAsset, (pool));
        _call(this.addAsset.selector, _ownerAt(callerSeed), address(WRAPPED_METADEX03_AM), data, expected);
    }

    function mint(uint256 poolSeed, uint256 ownerSeed, uint256 liquidity)
        external
        countCall(this.mint.selector)
        advanceBlock
    {
        IMetadex03V2Pool pool = _poolAt(poolSeed);
        address owner = _ownerAt(ownerSeed);
        uint128 amount = _isIllegal(liquidity) ? 0 : _liquidityOf(pool, owner, liquidity);
        bytes4 expected;
        if (amount == 0) expected = WrappedAerodromeAM.ZeroAmount.selector;
        else if (!_isAdded(pool)) expected = WrappedAerodromeAM.PoolNotAllowed.selector;

        bytes memory data = abi.encodeCall(WrappedAerodromeAM.mint, (address(pool), amount));
        (bool success, bytes memory result) =
            _call(this.mint.selector, owner, address(WRAPPED_METADEX03_AM), data, expected);
        if (!success) return;

        uint256 positionId = abi.decode(result, (uint256));
        positionsLength++;
        (uint256 fee0, uint256 fee1) = WRAPPED_METADEX03_AM.feesOf(positionId);
        ghostLiquidityAdded++;
        if (positionId != positionsLength || fee0 > 0 || fee1 > 0) ghostFeesFromBefore++;
    }

    function increaseLiquidity(uint256 positionSeed, uint256 callerSeed, uint256 liquidity)
        external
        countCall(this.increaseLiquidity.selector)
        advanceBlock
    {
        (uint256 positionId, address caller, bytes4 expected) = _drawPosition(positionSeed, callerSeed);
        (,,,,, address pool) = WRAPPED_METADEX03_AM.positionState(positionId);
        uint128 amount;
        if (pool == address(0)) amount = 1;
        else if (!_isIllegal(liquidity)) amount = _liquidityOf(IMetadex03V2Pool(pool), caller, liquidity);
        if (amount == 0) expected = WrappedAerodromeAM.ZeroAmount.selector;

        (uint256 fee0, uint256 fee1) = WRAPPED_METADEX03_AM.feesOf(positionId);
        (uint256 maxFee0, uint256 maxFee1) = _maxFeesOf(positionId);
        if (!_fitsCounters(positionId)) (fee0, fee1) = (0, 0);
        bytes memory data = abi.encodeCall(WrappedAerodromeAM.increaseLiquidity, (positionId, amount));
        (bool success,) = _call(this.increaseLiquidity.selector, caller, address(WRAPPED_METADEX03_AM), data, expected);
        if (!success) return;

        (uint256 newFee0, uint256 newFee1) = WRAPPED_METADEX03_AM.feesOf(positionId);
        ghostLiquidityAdded++;
        if (newFee0 < fee0 || newFee1 < fee1 || newFee0 > maxFee0 || newFee1 > maxFee1) ghostFeesFromBefore++;
    }

    function decreaseLiquidity(uint256 positionSeed, uint256 callerSeed, uint256 amount)
        external
        countCall(this.decreaseLiquidity.selector)
        advanceBlock
    {
        (uint256 positionId, address caller, bytes4 expected) = _drawPosition(positionSeed, callerSeed);
        (,,,, uint128 amountWrapped, address pool) = WRAPPED_METADEX03_AM.positionState(positionId);
        if (_isIllegal(amount)) {
            amount = amount % 2 == 0 ? 0 : _boundAbove(amount, amountWrapped, WRAPPED_METADEX03_AM.totalWrapped(pool));
            if (amount == 0) expected = WrappedAerodromeAM.ZeroAmount.selector;
            else if (expected == bytes4(0)) expected = _selectorOf(stdError.arithmeticError);
        } else {
            amount = bound(amount, 1, amountWrapped > 0 ? amountWrapped : type(uint128).max);
        }

        bytes memory data = abi.encodeCall(WrappedAerodromeAM.decreaseLiquidity, (positionId, uint128(amount)));
        _claim(this.decreaseLiquidity.selector, positionId, caller, data, expected);
    }

    function burn(uint256 positionSeed, uint256 callerSeed) external countCall(this.burn.selector) advanceBlock {
        (uint256 positionId, address caller, bytes4 expected) = _drawPosition(positionSeed, callerSeed);
        if (!isLive(positionId)) expected = WrappedAerodromeAM.ZeroAmount.selector;
        bytes memory data = abi.encodeCall(WrappedAerodromeAM.burn, (positionId));
        _claim(this.burn.selector, positionId, caller, data, expected);
    }

    function claimFees(uint256 positionSeed, uint256 callerSeed)
        external
        countCall(this.claimFees.selector)
        advanceBlock
    {
        (uint256 positionId, address caller, bytes4 expected) = _drawPosition(positionSeed, callerSeed);
        bytes memory data = abi.encodeCall(WrappedAerodromeAM.claimFees, (positionId));
        _claim(this.claimFees.selector, positionId, caller, data, expected);
    }

    function skim(uint256 poolSeed, uint256 callerSeed) external countCall(this.skim.selector) advanceBlock {
        IMetadex03V2Pool pool = _poolAt(poolSeed);
        address caller = _isIllegal(callerSeed) ? _ownerAt(callerSeed) : OWNER;
        bytes4 expected;
        if (caller != OWNER) expected = _errorOf("UNAUTHORIZED");
        else if (!_isAdded(pool)) expected = WrappedAerodromeAM.PoolNotAllowed.selector;
        bytes memory data = abi.encodeCall(WrappedAerodromeAM.skim, (address(pool)));
        _call(this.skim.selector, caller, address(WRAPPED_METADEX03_AM), data, expected);
    }

    /* //////////////////////////////////////////////////////////////
                             HELPER FUNCTIONS
    ////////////////////////////////////////////////////////////// */

    function isLive(uint256 positionId) public view returns (bool live) {
        (,,,, uint128 amountWrapped,) = WRAPPED_METADEX03_AM.positionState(positionId);
        live = amountWrapped > 0;
    }

    function _isAdded(IMetadex03V2Pool pool) internal view returns (bool isAdded) {
        isAdded = WRAPPED_METADEX03_AM.token0(address(pool)) != address(0);
    }

    function _ownerAt(uint256 seed) internal view returns (address owner) {
        owner = positionOwners[seed % positionOwners.length];
    }

    function _drawPosition(uint256 positionSeed, uint256 callerSeed)
        internal
        view
        returns (uint256 positionId, address caller, bytes4 expected)
    {
        // A live position and its owner, or any id up to the next one with any caller.
        positionId = positionSeed % (positionsLength + 2);
        if (!_isIllegal(positionSeed)) {
            for (uint256 i; i < positionsLength && !isLive(positionId); ++i) {
                positionId = positionId % positionsLength + 1;
            }
        }
        caller = _ownerAt(callerSeed);
        address owner = isLive(positionId) ? WRAPPED_METADEX03_AM.ownerOf(positionId) : address(0);
        if (owner != address(0) && !_isIllegal(callerSeed)) caller = owner;
        if (caller != owner) expected = WrappedAerodromeAM.NotOwner.selector;
    }

    function _liquidityOf(IMetadex03V2Pool pool, address owner, uint256 seed) internal returns (uint128 liquidity) {
        // A part of the liquidity the owner holds after adding some, approved for the asset module.
        _addLiquidity(pool, owner, _nextSeed(seed));
        liquidity = uint128(bound(seed, 0, pool.balanceOf(owner)));
        vm.prank(owner);
        pool.approve(address(WRAPPED_METADEX03_AM), liquidity);
    }

    function _maxFeesOf(uint256 positionId) internal view returns (uint256 maxFee0, uint256 maxFee1) {
        // The fees of a position with its share in those of donated liquidity.
        (,,,, uint128 amountWrapped, address pool_) = WRAPPED_METADEX03_AM.positionState(positionId);
        if (amountWrapped == 0) return (0, 0);
        (maxFee0, maxFee1) = WRAPPED_METADEX03_AM.feesOf(positionId);
        IMetadex03V2Pool pool = IMetadex03V2Pool(pool_);
        address holder = address(WRAPPED_METADEX03_AM);
        uint256 totalWrapped = WRAPPED_METADEX03_AM.totalWrapped(pool_);
        (uint256 fee0, uint256 fee1) = pool.pendingFees(holder);
        fee0 -= pool.claimable0(holder) + totalWrapped.mulDivDown(pool.index0() - pool.supplyIndex0(holder), 1e18);
        fee1 -= pool.claimable1(holder) + totalWrapped.mulDivDown(pool.index1() - pool.supplyIndex1(holder), 1e18);
        uint256 rounding = uint256(amountWrapped).mulDivUp(1, 1e18);
        if (fee0 > 0) maxFee0 += fee0.mulDivUp(amountWrapped, totalWrapped) + rounding;
        if (fee1 > 0) maxFee1 += fee1.mulDivUp(amountWrapped, totalWrapped) + rounding;
    }

    function _fitsCounters(uint256 positionId) internal view returns (bool fitsCounters) {
        // Whether the fees per liquidity since the last interaction of a position fit a counter.
        (uint128 last0, uint128 last1,,, uint128 amountWrapped, address pool) =
            WRAPPED_METADEX03_AM.positionState(positionId);
        if (amountWrapped == 0) return true;
        (uint128 current0, uint128 current1, uint128 totalWrapped) = WRAPPED_METADEX03_AM.poolState(pool);
        (uint256 fee0, uint256 fee1) = IMetadex03V2Pool(pool).pendingFees(address(WRAPPED_METADEX03_AM));
        unchecked {
            fitsCounters = fee0.mulDivDown(1e18, totalWrapped) <= type(uint128).max - (current0 - last0)
                && fee1.mulDivDown(1e18, totalWrapped) <= type(uint128).max - (current1 - last1);
        }
    }

    function _balancesOf(address pool, address owner) internal view returns (uint256 balance0, uint256 balance1) {
        // The balances of both tokens of a pool, none for a position that has no pool.
        if (pool == address(0)) return (0, 0);
        balance0 = ERC20Mock(WRAPPED_METADEX03_AM.token0(pool)).balanceOf(owner);
        balance1 = ERC20Mock(WRAPPED_METADEX03_AM.token1(pool)).balanceOf(owner);
    }

    function _claim(bytes4 selector, uint256 positionId, address caller, bytes memory data, bytes4 expected) internal {
        (uint256 fee0, uint256 fee1) = WRAPPED_METADEX03_AM.feesOf(positionId);
        (uint256 maxFee0, uint256 maxFee1) = _maxFeesOf(positionId);
        if (expected == bytes4(0) && maxFee0 > fee0) ghostClaimsWithDonatedLiquidity++;
        if (!_fitsCounters(positionId)) {
            if (expected == bytes4(0)) ghostClaimsPastTheCounters++;
            (fee0, fee1) = (0, 0);
        }
        (,,,,, address pool) = WRAPPED_METADEX03_AM.positionState(positionId);
        (uint256 balance0, uint256 balance1) = _balancesOf(pool, caller);

        (bool success, bytes memory result) = _call(selector, caller, address(WRAPPED_METADEX03_AM), data, expected);
        if (!success) return;

        (uint256 newBalance0, uint256 newBalance1) = _balancesOf(pool, caller);
        (uint256 paid0, uint256 paid1) = abi.decode(result, (uint256, uint256));
        ghostClaims++;
        if (paid0 < fee0 || paid1 < fee1 || paid0 > maxFee0 || paid1 > maxFee1) ghostClaimsUnequalToView++;
        if (paid0 != newBalance0 - balance0 || paid1 != newBalance1 - balance1) {
            ghostClaimsUnequalToView++;
        }
    }
}
