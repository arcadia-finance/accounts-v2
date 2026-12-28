/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { Answers } from "./summaries/Answers.sol";
import { AssetModule } from "../../../../src/asset-modules/abstracts/AbstractAM.sol";
import { AssetValueAndRiskFactors } from "../../../../src/libraries/AssetValuationLib.sol";
import { Currency } from "../../../../lib/v4-periphery/lib/v4-core/src/types/Currency.sol";
import { DefaultUniswapV4AMExtension } from "../../../utils/extensions/DefaultUniswapV4AMExtension.sol";
import { DefaultUniswapV4AMHarness } from "./DefaultUniswapV4AMHarness.sol";
import { FixedPointMathLib } from "../../../../lib/solmate/src/utils/FixedPointMathLib.sol";
import { FullMath } from "../../../../lib/v4-periphery/lib/v4-core/src/libraries/FullMath.sol";
import { IHooks } from "../../../../lib/v4-periphery/lib/v4-core/src/interfaces/IHooks.sol";
import { IPoolManager } from "../../../../lib/v4-periphery/lib/v4-core/src/interfaces/IPoolManager.sol";
import { IPositionAM } from "./interfaces/IPositionAM.sol";
import { IPositionManager } from "../../../../src/asset-modules/UniswapV4/interfaces/IPositionManager.sol";
import { LiquidityAmounts } from "../../../../src/asset-modules/UniswapV3/libraries/LiquidityAmounts.sol";
import { PoolId, PoolIdLibrary } from "../../../../lib/v4-periphery/lib/v4-core/src/types/PoolId.sol";
import { PoolKey } from "../../../../lib/v4-periphery/lib/v4-core/src/types/PoolKey.sol";
import { PoolManagerMock } from "./PoolManagerMock.sol";
import { PositionAM_Symbolic_Test } from "./PositionAM.symbolic.t.sol";
import { PositionInfo, PositionInfoLibrary } from "../../../../lib/v4-periphery/src/libraries/PositionInfoLibrary.sol";
import { StateLibrary } from "../../../../lib/v4-periphery/lib/v4-core/src/libraries/StateLibrary.sol";
import { TickMath } from "../../../../lib/v4-periphery/lib/v4-core/src/libraries/TickMath.sol";

/**
 * @notice Symbolic tests for the contract "DefaultUniswapV4AM".
 */
// forge-lint: disable-next-item(unsafe-typecast)
contract DefaultUniswapV4AM_Symbolic_Test is PositionAM_Symbolic_Test {
    using FixedPointMathLib for uint256;
    using PoolIdLibrary for PoolKey;
    using PositionInfoLibrary for PositionInfo;
    using StateLibrary for IPoolManager;

    /* //////////////////////////////////////////////////////////////
                             TEST CONTRACTS
    ////////////////////////////////////////////////////////////// */

    IPoolManager internal poolManager;

    /* //////////////////////////////////////////////////////////////
                                  SETUP
    ////////////////////////////////////////////////////////////// */

    function setUp() public override {
        super.setUp();
        assetToUnderlyingAssetsSlot = 5;
        poolManager = IPoolManager(address(new PoolManagerMock()));
        vm.setArbitraryStorage(address(poolManager));
        vm.setArbitraryStorage(Answers.ANSWERS);
        vm.mockCall(POSITION_MANAGER, abi.encodeCall(IPositionManager.poolManager, ()), abi.encode(poolManager));
        assetModule = AssetModule(address(new DefaultUniswapV4AMExtension(address(this), registry, POSITION_MANAGER)));
        assetModuleWithAnswers =
            new DefaultUniswapV4AMHarness(address(this), registry, POSITION_MANAGER, underlyingAssets);
    }

    /* //////////////////////////////////////////////////////////////
                              HELPER FUNCTIONS
    ////////////////////////////////////////////////////////////// */

    function getPositionCall(uint256 assetId) internal pure override returns (bytes memory call_) {
        call_ = abi.encodeCall(IPositionManager.getPoolAndPositionInfo, (assetId));
    }

    function getPositionAnswer(Position memory position) internal pure override returns (bytes memory answer) {
        PoolKey memory poolKey = PoolKey({
            currency0: Currency.wrap(position.token0),
            currency1: Currency.wrap(position.token1),
            fee: uint24(position.words[0]),
            tickSpacing: int24(uint24(position.words[1])),
            hooks: IHooks(address(uint160(position.words[2])))
        });
        answer = abi.encode(poolKey, position.words[3]);
    }

    function getPoolKey(Position memory position) internal pure returns (PoolKey memory poolKey) {
        (poolKey,) = abi.decode(getPositionAnswer(position), (PoolKey, uint256));
    }

    function getPositionId(Position memory position) internal pure returns (bytes32 positionId) {
        PositionInfo info = PositionInfo.wrap(position.words[3]);
        positionId = keccak256(
            abi.encodePacked(POSITION_MANAGER, info.tickLower(), info.tickUpper(), bytes32(position.assetId))
        );
    }

    function assumePoolSlots(Position memory position) internal pure {
        bytes32 poolId = PoolId.unwrap(getPoolKey(position).toId());
        bytes32 stateSlot = keccak256(abi.encodePacked(poolId, StateLibrary.POOLS_SLOT));
        vm.assume(uint256(stateSlot) <= type(uint256).max - StateLibrary.POSITIONS_OFFSET);
    }

    function getLiquidity(Position memory position) internal view override returns (uint128 liquidity) {
        assumePoolSlots(position);
        liquidity = poolManager.getPositionLiquidity(getPoolKey(position).toId(), getPositionId(position));
    }

    function hasRemoveHook(Position memory position) internal pure override returns (bool) {
        return position.words[2] & (2 ** 8 + 2 ** 9) != 0;
    }

    function setPool(Position memory position) internal pure override {
        assumePoolSlots(position);
    }

    function getPrincipalCall(Position memory position, uint256 price0, uint256 price1)
        internal
        view
        override
        returns (bytes memory call_)
    {
        PositionInfo info = PositionInfo.wrap(position.words[3]);
        call_ = abi.encodeCall(
            DefaultUniswapV4AMExtension.getPrincipalAmounts, (info, getLiquidity(position), price0, price1)
        );
    }

    function getFeesCall(Position memory position) internal view override returns (bytes memory call_) {
        PositionInfo info = PositionInfo.wrap(position.words[3]);
        call_ = abi.encodeCall(
            DefaultUniswapV4AMExtension.getFeeAmounts,
            (position.assetId, getPoolKey(position).toId(), info, getLiquidity(position))
        );
    }

    function getExpectedPrincipal(Position memory position, uint256 price0, uint256 price1)
        external
        view
        override
        returns (uint256 principal0, uint256 principal1)
    {
        PositionInfo info = PositionInfo.wrap(position.words[3]);
        (principal0, principal1) = LiquidityAmounts.getAmountsForLiquidity(
            IPositionAM(address(assetModule)).getSqrtPriceX96(price0, price1),
            TickMath.getSqrtPriceAtTick(info.tickLower()),
            TickMath.getSqrtPriceAtTick(info.tickUpper()),
            getLiquidity(position)
        );
    }

    function getExpectedFees(Position memory position) external view override returns (uint256 fee0, uint256 fee1) {
        PositionInfo info = PositionInfo.wrap(position.words[3]);
        PoolId poolId = getPoolKey(position).toId();
        uint128 liquidity = getLiquidity(position);
        (uint256 growth0, uint256 growth1) = poolManager.getFeeGrowthInside(poolId, info.tickLower(), info.tickUpper());
        (, uint256 last0, uint256 last1) = poolManager.getPositionInfo(poolId, getPositionId(position));
        unchecked {
            fee0 = FullMath.mulDiv(growth0 - last0, liquidity, 2 ** 128);
            fee1 = FullMath.mulDiv(growth1 - last1, liquidity, 2 ** 128);
        }
    }

    function getExpectedAmounts(
        uint256[2] memory principal,
        uint256[2] memory fees,
        AssetValueAndRiskFactors[2] memory rates
    ) internal pure override returns (uint256 amount0, uint256 amount1) {
        (uint256 price0, uint256 price1) = (rates[0].assetValue, rates[1].assetValue);
        unchecked {
            amount0 = principal[0] + min(fees[0], principal[0] + principal[1].mulDivDown(price1, price0));
            amount1 = principal[1] + min(fees[1], principal[0].mulDivDown(price0, price1) + principal[1]);
        }
    }

    /* //////////////////////////////////////////////////////////////
                                  TESTS
    ////////////////////////////////////////////////////////////// */

    function prove_constructor_SetsTheOwnerTheRegistryAndBothManagers(
        address owner,
        address registry_,
        address poolManager_,
        bytes32 reason,
        bool reverts
    ) public {
        // Given: Any answer of the position manager for its pool manager.
        bytes memory call_ = abi.encodeCall(IPositionManager.poolManager, ());
        if (reverts) vm.mockCallRevert(POSITION_MANAGER, call_, abi.encode(reason));
        else vm.mockCall(POSITION_MANAGER, call_, abi.encode(poolManager_));

        // When: Deploying the asset module.
        try new DefaultUniswapV4AMExtension(owner, registry_, POSITION_MANAGER) returns (
            DefaultUniswapV4AMExtension assetModule_
        ) {
            // Then: It deploys only with an answer, as an asset module of ERC721 assets.
            assertFalse(reverts);
            assertEq(assetModule_.owner(), owner);
            assertEq(assetModule_.REGISTRY(), registry_);
            assertEq(assetModule_.ASSET_TYPE(), 2);
            assertEq(assetModule_.getPositionManager(), POSITION_MANAGER);
            assertEq(assetModule_.getUniswapV4PoolManager(), poolManager_);
        } catch {
            assertTrue(reverts);
        }
    }

    function prove_getValue_RevertsForARateOfZeroOfEitherToken(
        Position memory position,
        AssetValueAndRiskFactors[2] memory rates,
        address creditor,
        uint256 amount,
        bool isToken1
    ) public {
        // Given: Any position in any pool state, and a rate of zero of either token.
        vm.assume(!position.reverts && amount != 0 && position.assetId <= type(uint96).max);
        if (isToken1) rates[1].assetValue = 0;
        else rates[0].assetValue = 0;
        setPosition(position);
        setUnderlyingAssets(
            address(assetModule),
            getAssetKey(POSITION_MANAGER, position.assetId),
            true,
            getTokenKeys(getTokensOf(position))
        );
        setRates(getTokensOf(position), rates, creditor);

        // When: Getting the value of any amount but zero.
        (bool success,) = address(assetModule)
            .staticcall(abi.encodeCall(AssetModule.getValue, (creditor, POSITION_MANAGER, position.assetId, amount)));

        // Then: It reverts.
        assertFalse(success);
    }
}
