/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { AccountsGuardExtension } from "../../utils/extensions/AccountsGuardExtension.sol";
import { AssetModule } from "../../../src/asset-modules/abstracts/AbstractAM.sol";
import { AssetValueAndRiskFactors } from "../../../src/libraries/AssetValuationLib.sol";
import { DerivedAM } from "../../../src/asset-modules/abstracts/AbstractDerivedAM.sol";
import { Factory } from "../../../src/Factory.sol";
import {
    INonfungiblePositionManagerExtension
} from "../../utils/fixtures/slipstream/extensions/interfaces/INonfungiblePositionManagerExtension.sol";
import { IPositionManagerExtension } from "../../utils/fixtures/uniswap-v4/interfaces/IPositionManagerExtension.sol";
import { Ledger } from "./Ledger.sol";
import { PoolKey } from "../../../lib/v4-periphery/lib/v4-core/src/types/PoolKey.sol";
import { PrimaryAM } from "../../../src/asset-modules/abstracts/AbstractPrimaryAM.sol";
import { RegistryL2 } from "../../../src/registries/RegistryL2.sol";
import { UniswapV3AMExtension } from "../../utils/extensions/UniswapV3AMExtension.sol";

enum Protocol {
    Metadex03,
    Metadex03CL,
    PrimaryAsset,
    StakedMetadex03,
    StakedMetadex03CL,
    UniswapV3,
    UniswapV4,
    WrappedMetadex03
}

struct Pool {
    Protocol protocol;
    address assetModule;
    address asset;
    address pool;
    PoolKey poolKey;
    address[] underlyingAssets;
}

struct Position {
    uint256 poolIndex;
    uint256 id;
}

/**
 * @notice Keeps the record of the pools and of the positions in them, next to that of the primary assets.
 */
contract PositionLedger is Ledger {
    /* //////////////////////////////////////////////////////////////
                                VARIABLES
    ////////////////////////////////////////////////////////////// */

    Pool[] internal pools;
    mapping(uint256 poolIndex => address[] assets) internal primaryAssets;
    mapping(uint256 poolIndex => uint256 calls) public recursiveCallsOf;

    Position[] internal positions;
    mapping(address asset => mapping(uint256 id => uint256 place)) internal placeOf;
    mapping(uint256 index => uint256 liquidity) public liquidityOf;
    mapping(address hooks => bool added) public areHooksAdded;

    /* //////////////////////////////////////////////////////////////
                               CONSTRUCTOR
    ////////////////////////////////////////////////////////////// */

    constructor(
        AccountsGuardExtension accountsGuard,
        Factory factory,
        RegistryL2 registry,
        address sequencerUptimeOracle_,
        address[] memory owners_,
        address[] memory creditors_
    ) Ledger(accountsGuard, factory, registry, sequencerUptimeOracle_, owners_, creditors_, new address[](0)) { }

    /* //////////////////////////////////////////////////////////////
                                 RECORDS
    ////////////////////////////////////////////////////////////// */

    function addPool(Pool memory pool) external returns (uint256 poolIndex) {
        poolIndex = pools.length;
        pools.push(pool);
        recursiveCallsOf[poolIndex] = 1;
        for (uint256 i; i < pool.underlyingAssets.length; ++i) {
            uint256 place = placeOf[pool.underlyingAssets[i]][0];
            uint256 underlyingPool = place == 0 ? 0 : positions[place - 1].poolIndex;
            if (place == 0 || pools[underlyingPool].underlyingAssets.length == 0) {
                recursiveCallsOf[poolIndex]++;
                primaryAssets[poolIndex].push(pool.underlyingAssets[i]);
                continue;
            }
            recursiveCallsOf[poolIndex] += recursiveCallsOf[underlyingPool];
            for (uint256 j; j < primaryAssets[underlyingPool].length; ++j) {
                primaryAssets[poolIndex].push(primaryAssets[underlyingPool][j]);
            }
        }
    }

    function addPosition(uint256 poolIndex, uint256 id) external returns (uint256 index) {
        index = positions.length;
        positions.push(Position({ poolIndex: poolIndex, id: id }));
        placeOf[pools[poolIndex].asset][id] = positions.length;
    }

    function setLiquidity(uint256 index, uint256 liquidity) external {
        liquidityOf[index] = liquidity;
    }

    function addHooks(address hooks) external {
        areHooksAdded[hooks] = true;
    }

    /* //////////////////////////////////////////////////////////////
                             VIEW FUNCTIONS
    ////////////////////////////////////////////////////////////// */

    function poolsLength() external view returns (uint256 length) {
        length = pools.length;
    }

    function positionsLength() external view returns (uint256 length) {
        length = positions.length;
    }

    function getPool(uint256 poolIndex) external view returns (Pool memory pool) {
        pool = pools[poolIndex];
    }

    function getPosition(uint256 index) external view returns (Position memory position, Pool memory pool) {
        position = positions[index];
        pool = pools[position.poolIndex];
    }

    function getPrimaryAssets(uint256 poolIndex) external view returns (address[] memory assets_) {
        assets_ = primaryAssets[poolIndex];
    }

    function indexOf(address asset, uint256 id) public view returns (uint256 index) {
        index = placeOf[asset][id] - 1;
    }

    function getLiquidity(uint256 index) public view returns (uint256 liquidity) {
        // The liquidity the position manager has for a position, other assets always have some.
        Position storage position = positions[index];
        Pool storage pool = pools[position.poolIndex];
        if (pool.protocol == Protocol.UniswapV4) {
            liquidity = IPositionManagerExtension(pool.asset).getPositionLiquidity(position.id);
        } else if (pool.protocol == Protocol.UniswapV3 || pool.protocol == Protocol.Metadex03CL) {
            (,,,,,,, liquidity,,,,) = INonfungiblePositionManagerExtension(pool.asset).positions(position.id);
        } else {
            liquidity = 1;
        }
    }

    function assetKeyOf(uint256 index) public view returns (bytes32 assetKey) {
        Position memory position = positions[index];
        assetKey = bytes32(position.id << 160 | uint160(pools[position.poolIndex].asset));
    }

    /* //////////////////////////////////////////////////////////////
                                EXPOSURES
    ////////////////////////////////////////////////////////////// */

    function getCap(address creditor, uint256 poolIndex) public view returns (uint256 exposure, uint256 maxExposure) {
        // The exposure that has a limit: that to a primary asset, or the one in USD to a protocol.
        Pool storage pool = pools[poolIndex];
        if (pool.protocol == Protocol.PrimaryAsset) return this.getExposure(creditor, pool.asset, 0);
        (exposure, maxExposure,) = DerivedAM(pool.assetModule).riskParams(creditor);
    }

    function getAssetExposure(address creditor, uint256 index)
        public
        view
        returns (uint256 exposure, uint256 usdExposure)
    {
        Pool storage pool = pools[positions[index].poolIndex];
        if (pool.protocol == Protocol.PrimaryAsset) {
            (exposure,,,) = PrimaryAM(pool.assetModule).riskParams(creditor, assetKeyOf(index));
        } else {
            (exposure, usdExposure) = DerivedAM(pool.assetModule).lastExposuresAsset(creditor, assetKeyOf(index));
        }
    }

    function isAtCap(address creditor, uint256 index) public view returns (bool atCap) {
        // If the exposure to the asset, to its protocol or to an asset below it is at or above the limit.
        uint256 poolIndex = positions[index].poolIndex;
        (uint256 exposure, uint256 maxExposure) = getCap(creditor, poolIndex);
        if (exposure >= maxExposure) return true;
        address[] storage underlyingAssets = pools[poolIndex].underlyingAssets;
        for (uint256 i; i < underlyingAssets.length; ++i) {
            if (isAtCap(creditor, indexOf(underlyingAssets[i], 0))) return true;
        }
    }

    function tryGetUnderlyingAssetsAmounts(address creditor, uint256 index, uint256 amount)
        public
        view
        returns (bool success, uint256[] memory amounts)
    {
        Pool storage pool = pools[positions[index].poolIndex];
        bytes32[] memory underlyingAssetKeys = new bytes32[](pool.underlyingAssets.length);
        for (uint256 i; i < underlyingAssetKeys.length; ++i) {
            underlyingAssetKeys[i] = bytes32(uint256(uint160(pool.underlyingAssets[i])));
        }
        bytes memory result;
        (success, result) = pool.assetModule
            .staticcall(
                abi.encodeCall(
                    UniswapV3AMExtension.getUnderlyingAssetsAmounts,
                    (creditor, assetKeyOf(index), amount, underlyingAssetKeys)
                )
            );
        if (success) (amounts,) = abi.decode(result, (uint256[], AssetValueAndRiskFactors[]));
    }

    function canReach(address creditor, uint256 index, uint256 exposure, uint256 limit)
        public
        view
        returns (bool reached)
    {
        // If an exposure to an asset can bring any of the exposures below it, in tokens or in USD, to a limit.
        Pool storage pool = pools[positions[index].poolIndex];
        if (exposure >= limit) return true;
        if (pool.protocol == Protocol.PrimaryAsset) return false;
        (bool success, uint256[] memory amounts) = tryGetUnderlyingAssetsAmounts(creditor, index, exposure);
        if (!success) return true;

        (uint256 usdExposure,,) = DerivedAM(pool.assetModule).riskParams(creditor);
        for (uint256 i; i < amounts.length; ++i) {
            if (amounts[i] >= limit) return true;
            uint256 underlyingIndex = indexOf(pool.underlyingAssets[i], 0);
            (uint256 underlyingExposure,) = getAssetExposure(creditor, underlyingIndex);
            if (canReach(creditor, underlyingIndex, underlyingExposure + amounts[i], limit)) return true;
            address assetModule = pools[positions[underlyingIndex].poolIndex].assetModule;
            try AssetModule(assetModule).getValue(creditor, pool.underlyingAssets[i], 0, amounts[i]) returns (
                uint256 usdValue, uint256, uint256
            ) {
                usdExposure += usdValue;
            } catch {
                return true;
            }
        }
        reached = usdExposure >= limit;
    }
}
