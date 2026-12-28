/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { AccountErrors, RegistryErrors } from "../../../src/libraries/Errors.sol";
import { AccountV5 } from "../../../src/accounts/AccountV5.sol";
import { Actions } from "../../../lib/v4-periphery/src/libraries/Actions.sol";
import { AssetModule } from "../../../src/asset-modules/abstracts/AbstractAM.sol";
import { ConcentratedLiquidityHandler } from "./ConcentratedLiquidityHandler.sol";
import { Currency } from "../../../lib/v4-periphery/lib/v4-core/src/types/Currency.sol";
import { DefaultUniswapV4AM } from "../../../src/asset-modules/UniswapV4/DefaultUniswapV4AM.sol";
import { DerivedAM } from "../../../src/asset-modules/abstracts/AbstractDerivedAM.sol";
import { ERC20 } from "../../../lib/solmate/src/tokens/ERC20.sol";
import { ERC721 } from "../../../lib/solmate/src/tokens/ERC721.sol";
import { Hooks } from "../../../src/asset-modules/UniswapV4/libraries/Hooks.sol";
import { IAllowanceTransfer } from "../../../lib/v4-periphery/lib/permit2/src/interfaces/IAllowanceTransfer.sol";
import { IMetadex03V2Pool } from "../../utils/fixtures/metadex03/interfaces/IMetadex03V2Pool.sol";
import {
    INonfungiblePositionManagerExtension
} from "../../utils/fixtures/slipstream/extensions/interfaces/INonfungiblePositionManagerExtension.sol";
import { IPoolManagerExtension } from "../../utils/fixtures/uniswap-v4/interfaces/IPoolManagerExtension.sol";
import { IPositionManagerExtension } from "../../utils/fixtures/uniswap-v4/interfaces/IPositionManagerExtension.sol";
import { LiquidityAmounts } from "../../../src/asset-modules/UniswapV3/libraries/LiquidityAmounts.sol";
import { Metadex03LiquidityHandler } from "./Metadex03LiquidityHandler.sol";
import { OracleModule } from "../../../src/oracle-modules/abstracts/AbstractOM.sol";
import { Pool, Position, PositionLedger, Protocol } from "./PositionLedger.sol";
import { PoolKey } from "../../../lib/v4-periphery/lib/v4-core/src/types/PoolKey.sol";
import { PrimaryAM } from "../../../src/asset-modules/abstracts/AbstractPrimaryAM.sol";
import { RegistryL2 } from "../../../src/registries/RegistryL2.sol";
import { StakedMetadex03CLAM } from "../../../src/asset-modules/Metadex03/StakedMetadex03CLAM.sol";
import { StateLibrary } from "../../../lib/v4-periphery/lib/v4-core/src/libraries/StateLibrary.sol";
import { TickMath } from "../../../src/asset-modules/UniswapV3/libraries/TickMath.sol";
import { UniswapV4HooksRegistry } from "../../../src/asset-modules/UniswapV4/UniswapV4HooksRegistry.sol";
import { WrappedMetadex03AM } from "../../../src/asset-modules/Metadex03/WrappedMetadex03AM.sol";

struct Movement {
    address account;
    address from;
    address to;
    bool isDeposit;
    uint256[] indexes;
    uint256[] amounts;
}

/**
 * @notice Mints positions for the owners of accounts and moves them between owners, accounts and creditors.
 */
// forge-lint: disable-next-item(unsafe-typecast)
contract PositionOwnerHandler is ConcentratedLiquidityHandler, Metadex03LiquidityHandler {
    using StateLibrary for IPoolManagerExtension;

    /* //////////////////////////////////////////////////////////////
                                CONSTANTS
    ////////////////////////////////////////////////////////////// */

    uint256 internal constant POOL_ROUNDING_WEI = 1;

    /* //////////////////////////////////////////////////////////////
                                VARIABLES
    ////////////////////////////////////////////////////////////// */

    UniswapV4HooksRegistry internal immutable HOOKS_REGISTRY;
    PositionLedger internal immutable LEDGER;
    INonfungiblePositionManagerExtension internal immutable METADEX03_POSITION_MANAGER;
    IAllowanceTransfer internal immutable PERMIT2;
    IPoolManagerExtension internal immutable POOL_MANAGER;
    IPositionManagerExtension internal immutable POSITION_MANAGER_V4;
    RegistryL2 internal immutable REGISTRY;
    address internal immutable RISK_MANAGER;

    // The deposits that left an exposure at or above its limit, and those with more calls than the maximum.
    uint256 public ghostDepositsAtCap;
    uint256 public ghostDepositsPastMaxCalls;
    // The withdrawals of assets with an exposure at or above its limit.
    uint256 public ghostWithdrawalsAtCap;

    /* //////////////////////////////////////////////////////////////
                               CONSTRUCTOR
    ////////////////////////////////////////////////////////////// */

    constructor(
        PositionLedger ledger,
        UniswapV4HooksRegistry hooksRegistry,
        INonfungiblePositionManagerExtension metadex03PositionManager,
        IPositionManagerExtension positionManagerV4,
        IPoolManagerExtension poolManager,
        IAllowanceTransfer permit2,
        address riskManager
    ) Metadex03LiquidityHandler(new IMetadex03V2Pool[](0)) {
        LEDGER = ledger;
        REGISTRY = ledger.REGISTRY();
        HOOKS_REGISTRY = hooksRegistry;
        METADEX03_POSITION_MANAGER = metadex03PositionManager;
        POSITION_MANAGER_V4 = positionManagerV4;
        POOL_MANAGER = poolManager;
        PERMIT2 = permit2;
        RISK_MANAGER = riskManager;
    }

    /* //////////////////////////////////////////////////////////////
                                 ACTIONS
    ////////////////////////////////////////////////////////////// */

    function deposit(uint256 accountSeed, uint256 poolSeed, uint256 positionSeed)
        external
        countCall(this.deposit.selector)
        advanceBlock
    {
        address account = LEDGER.accountAt(accountSeed);
        address owner = LEDGER.ownerOf(account);
        (bool isFound, uint256 index) = _drawPosition(owner, poolSeed % LEDGER.poolsLength(), positionSeed);
        if (!isFound) return;

        (Position memory position, Pool memory pool) = LEDGER.getPosition(index);
        uint256 amount = 1;
        if (_isToken(pool.protocol)) {
            amount = (ERC20(pool.asset).balanceOf(owner) - 1) >> (_nextSeed(~positionSeed) % 112);
            amount = 1 + bound(_nextSeed(positionSeed), 0, amount);
            vm.prank(owner);
            ERC20(pool.asset).approve(account, amount);
        } else {
            vm.prank(owner);
            ERC721(pool.asset).approve(account, position.id);
        }
        Movement memory movement = _movementOf(account, index, amount);
        (movement.to, movement.isDeposit) = (LEDGER.creditorOf(account), true);
        (address[] memory assets, uint256[] memory ids) = _assetsOf(movement);
        _move(this.deposit.selector, abi.encodeCall(AccountV5.deposit, (assets, ids, movement.amounts)), movement);
    }

    function withdraw(uint256 accountSeed, uint256 assetSeed, uint256 amount)
        external
        countCall(this.withdraw.selector)
        advanceBlock
    {
        address account = LEDGER.accountAt(accountSeed);
        (address[] memory assets, uint256[] memory ids, uint256[] memory held) = AccountV5(account).generateAssetData();
        if (assets.length == 0) return;
        uint256 i = assetSeed % assets.length;
        amount = _nextSeed(amount) % 2 == 0 ? held[i] : bound(amount, 1, held[i]);

        Movement memory movement = _movementOf(account, LEDGER.indexOf(assets[i], ids[i]), amount);
        movement.from = LEDGER.creditorOf(account);
        (assets, ids) = _assetsOf(movement);
        _move(this.withdraw.selector, abi.encodeCall(AccountV5.withdraw, (assets, ids, movement.amounts)), movement);
    }

    function openMarginAccount(uint256 accountSeed, uint256 creditorSeed)
        external
        countCall(this.openMarginAccount.selector)
        advanceBlock
    {
        address account = LEDGER.accountAt(accountSeed);
        address creditor = LEDGER.creditorAt(creditorSeed);
        if (creditor == LEDGER.creditorOf(account)) return;
        bytes memory data = abi.encodeCall(AccountV5.openMarginAccount, (creditor));
        _changeCreditor(this.openMarginAccount.selector, account, creditor, data);
    }

    function closeMarginAccount(uint256 accountSeed) external countCall(this.closeMarginAccount.selector) advanceBlock {
        address account = LEDGER.accountAt(accountSeed);
        if (LEDGER.creditorOf(account) == address(0)) return;
        bytes memory data = abi.encodeCall(AccountV5.closeMarginAccount, ());
        _changeCreditor(this.closeMarginAccount.selector, account, address(0), data);
    }

    function decreaseLiquidity(uint256 positionSeed, uint256 liquidity)
        external
        countCall(this.decreaseLiquidity.selector)
        advanceBlock
    {
        // The owner of a position that is in no account takes out a part of its liquidity, or all of it.
        if (LEDGER.positionsLength() == 0) return;
        (Position memory position, Pool memory pool) = LEDGER.getPosition(positionSeed % LEDGER.positionsLength());
        if (pool.protocol != Protocol.UniswapV3 && pool.protocol != Protocol.Metadex03CL) return;
        address owner = ERC721(pool.asset).ownerOf(position.id);
        uint256 maxLiquidity = LEDGER.getLiquidity(LEDGER.indexOf(pool.asset, position.id));
        if (owner.code.length > 0 || maxLiquidity == 0) return;
        liquidity = _nextSeed(liquidity) % 2 == 0 ? maxLiquidity : bound(liquidity, 1, maxLiquidity);

        INonfungiblePositionManagerExtension.DecreaseLiquidityParams memory params;
        (params.tokenId, params.liquidity, params.deadline) = (position.id, uint128(liquidity), type(uint256).max);
        bytes memory data = abi.encodeCall(INonfungiblePositionManagerExtension.decreaseLiquidity, (params));
        _call(this.decreaseLiquidity.selector, owner, pool.asset, data, bytes4(0));
    }

    /* //////////////////////////////////////////////////////////////
                                POSITIONS
    ////////////////////////////////////////////////////////////// */

    function _drawPosition(address owner, uint256 poolIndex, uint256 seed)
        internal
        returns (bool isFound, uint256 index)
    {
        // A position the owner took out of an account, or a new one.
        Pool memory pool = LEDGER.getPool(poolIndex);
        if (pool.asset == address(0)) return (false, 0);
        if (_isToken(pool.protocol)) {
            index = LEDGER.indexOf(pool.asset, 0);
            if (pool.protocol == Protocol.Metadex03) _addLiquidity(IMetadex03V2Pool(pool.asset), owner, seed);
            else _fund(pool.asset, owner, bound(seed, 1, type(uint112).max >> (_nextSeed(seed) % 112)));
            return (ERC20(pool.asset).balanceOf(owner) > 0, index);
        }

        uint256 length = _isIllegal(seed) ? LEDGER.positionsLength() : 0;
        for (uint256 i; i < length; ++i) {
            index = addmod(seed, i, length);
            (Position memory position,) = LEDGER.getPosition(index);
            if (position.poolIndex == poolIndex && ERC721(pool.asset).ownerOf(position.id) == owner) {
                return (true, index);
            }
        }
        uint256 id = _mint(pool, owner, seed);
        if (id == 0) return (false, 0);
        return (true, LEDGER.addPosition(poolIndex, id));
    }

    function _mint(Pool memory pool, address owner, uint256 seed) internal returns (uint256 id) {
        if (pool.protocol == Protocol.UniswapV4) return _mintUniswapV4(pool.poolKey, owner, seed);
        if (pool.protocol == Protocol.UniswapV3) return _mintPosition(pool.asset, true, pool.pool, owner, seed);
        if (pool.protocol == Protocol.Metadex03CL || pool.protocol == Protocol.StakedMetadex03CL) {
            id = _mintPosition(address(METADEX03_POSITION_MANAGER), false, pool.pool, owner, seed);
            if (pool.protocol == Protocol.Metadex03CL || id == 0) return id;
            vm.startPrank(owner);
            ERC721(address(METADEX03_POSITION_MANAGER)).approve(pool.asset, id);
            StakedMetadex03CLAM(pool.asset).mint(id);
            vm.stopPrank();
            return id;
        }

        uint256 liquidity = _addLiquidity(IMetadex03V2Pool(pool.pool), owner, seed);
        if (liquidity == 0) return 0;
        vm.startPrank(owner);
        ERC20(pool.pool).approve(pool.asset, liquidity);
        id = WrappedMetadex03AM(pool.asset).mint(pool.pool, uint128(liquidity));
        vm.stopPrank();
    }

    function _mintUniswapV4(PoolKey memory poolKey, address owner, uint256 seed) internal returns (uint256 id) {
        // A new position, one without liquidity, or one without liquidity and with an id above the maximum.
        (uint160 sqrtPriceX96, int24 tickLower,,) = POOL_MANAGER.getSlot0(poolKey.toId());
        int24 tickUpper;
        (tickLower, tickUpper) = _drawRange(tickLower, poolKey.tickSpacing, seed);
        if (_nextSeed(~seed) % 8 == 0) {
            id = type(uint96).max - bound(seed, 0, type(uint64).max);
            if (_nextSeed(~seed) % 16 == 0) id += type(uint96).max;
            try POSITION_MANAGER_V4.setPosition(owner, poolKey, tickLower, tickUpper, id) {
                return id;
            } catch {
                return 0;
            }
        }

        uint256 liquidity = _liquidityGross(poolKey, tickLower);
        {
            uint256 grossUpper = _liquidityGross(poolKey, tickUpper);
            if (grossUpper > liquidity) liquidity = grossUpper;
        }
        liquidity = POOL_MANAGER.getTickSpacingToMaxLiquidityPerTick(poolKey.tickSpacing) - liquidity;
        liquidity = bound(seed, 0, liquidity >> (_nextSeed(seed) % 112));
        if (liquidity == 0) return 0;

        bytes[] memory params = new bytes[](3);
        params[0] = abi.encode(
            poolKey, tickLower, tickUpper, liquidity, type(uint128).max, type(uint128).max, owner, bytes("")
        );
        (uint256 amount0, uint256 amount1) = LiquidityAmounts.getAmountsForLiquidity(
            sqrtPriceX96,
            TickMath.getSqrtRatioAtTick(tickLower),
            TickMath.getSqrtRatioAtTick(tickUpper),
            uint128(liquidity)
        );
        params[1] = abi.encode(poolKey.currency0);
        params[2] = abi.encode(poolKey.currency1);
        _fundAndApprovePermit2(Currency.unwrap(poolKey.currency0), amount0 + POOL_ROUNDING_WEI);
        _fundAndApprovePermit2(Currency.unwrap(poolKey.currency1), amount1 + POOL_ROUNDING_WEI);

        id = POSITION_MANAGER_V4.nextTokenId();
        bytes memory actions = abi.encodePacked(
            uint8(Actions.MINT_POSITION), uint8(Actions.CLOSE_CURRENCY), uint8(Actions.CLOSE_CURRENCY)
        );
        bytes memory data = abi.encodeWithSignature(
            "modifyLiquidities(bytes,uint256)", abi.encode(actions, params), type(uint256).max
        );
        (bool success,) = address(POSITION_MANAGER_V4)
        .call{ value: Currency.unwrap(poolKey.currency0) == address(0) ? amount0 + POOL_ROUNDING_WEI : 0 }(
            data
        );
        if (!success) id = 0;
    }

    function _liquidityGross(PoolKey memory poolKey, int24 tick) internal view returns (uint256 liquidityGross) {
        (liquidityGross,) = POOL_MANAGER.getTickLiquidity(poolKey.toId(), tick);
    }

    function _fundAndApprovePermit2(address token, uint256 amount) internal {
        _fund(token, address(this), amount);
        if (token == address(0)) return;
        ERC20(token).approve(address(PERMIT2), type(uint256).max);
        PERMIT2.approve(token, address(POSITION_MANAGER_V4), type(uint160).max, type(uint48).max);
    }

    /* //////////////////////////////////////////////////////////////
                                MOVEMENTS
    ////////////////////////////////////////////////////////////// */

    function _movementOf(address account, uint256 index, uint256 amount)
        internal
        pure
        returns (Movement memory movement)
    {
        movement.account = account;
        (movement.indexes, movement.amounts) = (new uint256[](1), new uint256[](1));
        (movement.indexes[0], movement.amounts[0]) = (index, amount);
    }

    function _changeCreditor(bytes4 selector, address account, address creditor, bytes memory data) internal {
        // All assets of the account leave its creditor, for another creditor or for none.
        Movement memory movement;
        (movement.account, movement.from, movement.to) = (account, LEDGER.creditorOf(account), creditor);
        movement.isDeposit = creditor != address(0);
        (address[] memory assets, uint256[] memory ids, uint256[] memory amounts) =
            AccountV5(account).generateAssetData();
        (movement.indexes, movement.amounts) = (new uint256[](assets.length), amounts);
        for (uint256 i; i < assets.length; ++i) {
            movement.indexes[i] = LEDGER.indexOf(assets[i], ids[i]);
        }
        if (_move(selector, data, movement)) LEDGER.setCreditor(account, creditor);
    }

    function _assetsOf(Movement memory movement) internal view returns (address[] memory assets, uint256[] memory ids) {
        (assets, ids) = (new address[](movement.indexes.length), new uint256[](movement.indexes.length));
        for (uint256 i; i < assets.length; ++i) {
            (Position memory position, Pool memory pool) = LEDGER.getPosition(movement.indexes[i]);
            (assets[i], ids[i]) = (pool.asset, position.id);
        }
    }

    function _move(bytes4 selector, bytes memory data, Movement memory movement) internal returns (bool success) {
        // Every revert must be due to the state of the assets, their exposures, or the limits of a new creditor.
        bytes4 expected = _expectedRevert(movement);
        bool atCap = _isAtCap(movement.from, movement);
        address owner = LEDGER.ownerOf(movement.account);
        bytes memory result;
        vm.prank(owner, owner);
        (success, result) = movement.account.call(data);
        if (!success) {
            _recordRevert(selector, result);
            bytes4 reason = _selectorOf(result);
            if (reason != expected && !_isRevertDue(reason, expected, movement)) ghostUnexpectedReverts++;
            return false;
        }

        successes[selector]++;
        if (expected != bytes4(0)) ghostUnexpectedSuccesses++;
        if (atCap) ghostWithdrawalsAtCap++;
        if (_isAtCap(movement.to, movement)) ghostDepositsAtCap++;
        if (_isPastMaxCalls(movement)) ghostDepositsPastMaxCalls++;
        for (uint256 i; i < movement.indexes.length; ++i) {
            bool isAtCreditor = movement.to != address(0);
            LEDGER.setLiquidity(movement.indexes[i], isAtCreditor ? LEDGER.getLiquidity(movement.indexes[i]) : 0);
        }
    }

    function _expectedRevert(Movement memory movement) internal view returns (bytes4 expected) {
        // The revert that is due whatever the exposures and their limits are.
        for (uint256 i; i < movement.indexes.length; ++i) {
            if (movement.from != address(0)) expected = _withdrawalRevert(movement.indexes[i]);
            if (expected != bytes4(0)) return expected;
        }
        for (uint256 i; i < movement.indexes.length; ++i) {
            if (movement.isDeposit) expected = _depositRevert(movement.to, movement.indexes[i]);
            if (expected != bytes4(0)) return expected;
        }
    }

    function _withdrawalRevert(uint256 index) internal view returns (bytes4 expected) {
        (Position memory position,) = LEDGER.getPosition(index);
        address[] memory primaryAssets = LEDGER.getPrimaryAssets(position.poolIndex);
        for (uint256 i; i < primaryAssets.length; ++i) {
            if (!LEDGER.isActive(primaryAssets[i], 0)) return OracleModule.InactiveOracle.selector;
        }
    }

    function _depositRevert(address creditor, uint256 index) internal view returns (bytes4 expected) {
        (Position memory position, Pool memory pool) = LEDGER.getPosition(index);
        address[] memory primaryAssets = LEDGER.getPrimaryAssets(position.poolIndex);
        address hooks = address(pool.poolKey.hooks);
        bool hasRemoveFlag = Hooks.hasPermission(uint160(hooks), Hooks.BEFORE_REMOVE_LIQUIDITY_FLAG)
            || Hooks.hasPermission(uint160(hooks), Hooks.AFTER_REMOVE_LIQUIDITY_FLAG);
        if (creditor == address(0)) {
            bool isAllowed = !hasRemoveFlag && LEDGER.getLiquidity(index) > 0;
            for (uint256 i; i < primaryAssets.length; ++i) {
                if (LEDGER.moduleOf(primaryAssets[i]) == address(0)) isAllowed = false;
            }
            return isAllowed ? bytes4(0) : RegistryErrors.AssetNotAllowed.selector;
        }

        if (hasRemoveFlag && !LEDGER.areHooksAdded(hooks)) return EMPTY_REVERT;
        if (pool.protocol == Protocol.UniswapV4 && position.id > type(uint96).max) {
            return DefaultUniswapV4AM.InvalidId.selector;
        }
        if (LEDGER.getLiquidity(index) == 0) return DefaultUniswapV4AM.ZeroLiquidity.selector;
        for (uint256 i; i < primaryAssets.length; ++i) {
            if (LEDGER.moduleOf(primaryAssets[i]) == address(0)) return EMPTY_REVERT;
            if (!LEDGER.isActive(primaryAssets[i], 0)) return OracleModule.InactiveOracle.selector;
        }
        if (pool.protocol != Protocol.UniswapV4) return bytes4(0);
        for (uint256 i; i < primaryAssets.length; ++i) {
            if (LEDGER.getRate(primaryAssets[i], 0) == 0) return EMPTY_REVERT;
        }
    }

    function _isRevertDue(bytes4 reason, bytes4 expected, Movement memory movement) internal returns (bool isDue) {
        // An exposure that does not fit, a deposit with too many calls, or a limit that is reached.
        bool isTooLarge = reason == EMPTY_REVERT || reason == AssetModule.Overflow.selector;
        if (isTooLarge && _isPastMaximum(movement)) return true;
        if (reason == AccountErrors.TooManyAssets.selector) return _isPastAssetLimit(movement);
        if (movement.to == address(0)) return false;
        if (reason == RegistryErrors.MaxRecursiveCallsReached.selector) return _isPastMaxCalls(movement);
        if (reason != AssetModule.ExposureNotInLimits.selector) return false;
        isDue = _isPastMaximum(movement) || _isCapReached(expected, movement);
    }

    function _isPastMaximum(Movement memory movement) internal returns (bool isPast) {
        // Every asset can take its share of what an exposure can count.
        if (movement.from != address(0) && _canReachMaximum(movement.from, movement, false)) return true;
        if (movement.to == address(0)) return false;

        uint256 snapshot = vm.snapshotState();
        isPast = _leaveCreditor(movement) && _canReachMaximum(movement.to, movement, true);
        vm.revertToState(snapshot);
    }

    function _leaveCreditor(Movement memory movement) internal returns (bool success) {
        // The account has no creditor, its assets are no exposure of any.
        if (movement.from == address(0)) return true;
        address owner = LEDGER.ownerOf(movement.account);
        vm.prank(owner, owner);
        (success,) = movement.account.call(abi.encodeCall(AccountV5.closeMarginAccount, ()));
    }

    function _canReachMaximum(address creditor, Movement memory movement, bool isDeposit)
        internal
        view
        returns (bool canReach)
    {
        uint256 length = movement.indexes.length;
        for (uint256 i; i < length; ++i) {
            (uint256 exposure,) = LEDGER.getAssetExposure(creditor, movement.indexes[i]);
            exposure = isDeposit ? exposure + movement.amounts[i] : exposure - movement.amounts[i];
            if (LEDGER.canReach(creditor, movement.indexes[i], exposure, type(uint112).max / length)) return true;
        }
    }

    function _isPastAssetLimit(Movement memory movement) internal view returns (bool isPast) {
        // A deposit of an asset that a full account does not hold.
        (address[] memory held, uint256[] memory ids,) = AccountV5(movement.account).generateAssetData();
        if (!movement.isDeposit || held.length < LEDGER.ASSET_LIMIT()) return false;
        for (uint256 i; i < held.length; ++i) {
            if (LEDGER.indexOf(held[i], ids[i]) == movement.indexes[0]) return false;
        }
        isPast = true;
    }

    function _isPastMaxCalls(Movement memory movement) internal view returns (bool isPast) {
        if (movement.to == address(0)) return false;
        (,, uint64 maxRecursiveCalls) = REGISTRY.riskParams(movement.to);
        for (uint256 i; i < movement.indexes.length; ++i) {
            (Position memory position,) = LEDGER.getPosition(movement.indexes[i]);
            if (LEDGER.recursiveCallsOf(position.poolIndex) > maxRecursiveCalls) return true;
        }
    }

    function _isAtCap(address creditor, Movement memory movement) internal view returns (bool atCap) {
        if (creditor == address(0)) return false;
        for (uint256 i; i < movement.indexes.length; ++i) {
            if (LEDGER.isAtCap(creditor, movement.indexes[i])) return true;
        }
    }

    function _isCapReached(bytes4 expected, Movement memory movement) internal returns (bool isReached) {
        // The new creditor counts one asset after the other, without limits each shows the exposures it leads to.
        uint256 snapshot = vm.snapshotState();
        uint256[] memory caps = new uint256[](LEDGER.poolsLength());
        for (uint256 i; i < caps.length; ++i) {
            (, caps[i]) = LEDGER.getCap(movement.to, i);
        }
        (uint128 minUsdValue, uint64 gracePeriod,) = REGISTRY.riskParams(movement.to);
        vm.prank(RISK_MANAGER);
        REGISTRY.setRiskParameters(movement.to, minUsdValue, gracePeriod, type(uint64).max);

        bool success = _leaveCreditor(movement);
        for (uint256 i; success && !isReached && i < movement.indexes.length; ++i) {
            for (uint256 j; j < caps.length; ++j) {
                _setCap(movement.to, j, type(uint112).max);
            }
            Movement memory counted = _movementOf(movement.account, movement.indexes[i], movement.amounts[i]);
            (address[] memory assets, uint256[] memory ids) = _assetsOf(counted);
            bytes memory data =
                abi.encodeCall(RegistryL2.batchProcessDeposit, (movement.to, assets, ids, counted.amounts));
            bytes memory result;
            vm.prank(movement.account);
            (success, result) = address(REGISTRY).call(data);
            for (uint256 j; j < caps.length; ++j) {
                _setCap(movement.to, j, caps[j]);
            }
            isReached = success ? LEDGER.isAtCap(movement.to, movement.indexes[i]) : _selectorOf(result) == expected;
        }
        vm.revertToState(snapshot);
    }

    function _setCap(address creditor, uint256 poolIndex, uint256 cap) internal {
        Pool memory pool = LEDGER.getPool(poolIndex);
        if (pool.protocol == Protocol.PrimaryAsset) {
            (,, uint16 collateralFactor, uint16 liquidationFactor) =
                PrimaryAM(pool.assetModule).riskParams(creditor, bytes32(uint256(uint160(pool.asset))));
            vm.prank(RISK_MANAGER);
            REGISTRY.setRiskParametersOfPrimaryAsset(
                creditor, pool.asset, 0, uint112(cap), collateralFactor, liquidationFactor
            );
            return;
        }
        (,, uint16 riskFactor) = DerivedAM(pool.assetModule).riskParams(creditor);
        address registry = pool.protocol == Protocol.UniswapV4 ? address(HOOKS_REGISTRY) : address(REGISTRY);
        vm.prank(RISK_MANAGER);
        RegistryL2(registry).setRiskParametersOfDerivedAM(creditor, pool.assetModule, uint112(cap), riskFactor);
    }

    function _isToken(Protocol protocol) internal pure returns (bool isToken) {
        isToken = protocol == Protocol.PrimaryAsset || protocol == Protocol.Metadex03;
    }
}
