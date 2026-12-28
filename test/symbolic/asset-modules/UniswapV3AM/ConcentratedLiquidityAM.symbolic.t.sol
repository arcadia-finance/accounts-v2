/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { Answers } from "../DefaultUniswapV4AM/summaries/Answers.sol";
import { AssetValueAndRiskFactors } from "../../../../src/libraries/AssetValuationLib.sol";
import { CallsMock } from "../../registries/CallsMock.sol";
import { DerivedAM } from "../../../../src/asset-modules/abstracts/AbstractDerivedAM.sol";
import { FullMath } from "../../../../src/asset-modules/UniswapV3/libraries/FullMath.sol";
import {
    INonfungiblePositionManager
} from "../../../../src/asset-modules/UniswapV3/interfaces/INonfungiblePositionManager.sol";
import { IPositionAM } from "../DefaultUniswapV4AM/interfaces/IPositionAM.sol";
import { IRegistry } from "../../../../src/asset-modules/interfaces/IRegistry.sol";
import { IUniswapV3Pool } from "../../../../src/asset-modules/UniswapV3/interfaces/IUniswapV3Pool.sol";
import { LiquidityAmounts } from "../../../../src/asset-modules/UniswapV3/libraries/LiquidityAmounts.sol";
import { PositionAM_Symbolic_Test } from "../DefaultUniswapV4AM/PositionAM.symbolic.t.sol";
import { TickMath } from "../../../../src/asset-modules/UniswapV3/libraries/TickMath.sol";
import { UniswapV3AM } from "../../../../src/asset-modules/UniswapV3/UniswapV3AM.sol";
import { UniswapV3AMExtension } from "../../../utils/extensions/UniswapV3AMExtension.sol";

/**
 * @notice Common logic and symbolic tests of the asset modules for ERC721 positions of concentrated liquidity.
 */
// forge-lint: disable-next-item(unsafe-typecast)
abstract contract ConcentratedLiquidityAM_Symbolic_Test is PositionAM_Symbolic_Test {
    /* //////////////////////////////////////////////////////////////
                                CONSTANTS
    ////////////////////////////////////////////////////////////// */

    uint256 internal constant ASSET_TO_LIQUIDITY_SLOT = 5;
    address internal constant FACTORY = address(0x9003);
    address internal constant TOKEN0 = address(0x7001);
    address internal constant TOKEN1 = address(0x7002);

    /* //////////////////////////////////////////////////////////////
                             TEST CONTRACTS
    ////////////////////////////////////////////////////////////// */

    IUniswapV3Pool internal pool;

    /* //////////////////////////////////////////////////////////////
                                  SETUP
    ////////////////////////////////////////////////////////////// */

    function setUp() public virtual override {
        super.setUp();
        assetToUnderlyingAssetsSlot = 6;
        vm.setArbitraryStorage(Answers.ANSWERS);
        vm.mockCall(POSITION_MANAGER, abi.encodeCall(INonfungiblePositionManager.factory, ()), abi.encode(FACTORY));
    }

    /* //////////////////////////////////////////////////////////////
                          FUNCTIONS TO IMPLEMENT
    ////////////////////////////////////////////////////////////// */

    function getPoolState(int24 tickLower, int24 tickUpper)
        internal
        view
        virtual
        returns (int24 tick, uint256[2] memory outsideLower, uint256[2] memory outsideUpper);

    /* //////////////////////////////////////////////////////////////
                              HELPER FUNCTIONS
    ////////////////////////////////////////////////////////////// */

    function liquiditySlot(uint256 assetId) internal pure returns (bytes32 slot) {
        slot = keccak256(abi.encode(assetId, ASSET_TO_LIQUIDITY_SLOT));
    }

    function getPositionCall(uint256 assetId) internal pure override returns (bytes memory call_) {
        call_ = abi.encodeCall(INonfungiblePositionManager.positions, (assetId));
    }

    function getPositionAnswer(Position memory position) internal pure virtual override returns (bytes memory answer) {
        uint256[12] memory words;
        words[0] = uint96(position.words[0]);
        words[1] = uint160(position.words[1]);
        words[2] = uint160(position.token0);
        words[3] = uint160(position.token1);
        words[4] = uint24(position.words[2]);
        words[5] = uint256(int256(int24(uint24(position.words[3]))));
        words[6] = uint256(int256(int24(uint24(position.words[4]))));
        words[7] = uint128(position.words[5]);
        words[8] = position.words[6];
        words[9] = position.words[7];
        words[10] = uint128(position.words[8]);
        words[11] = uint128(position.words[9]);
        answer = abi.encode(words);
    }

    function getTicks(Position memory position) internal pure returns (int24 tickLower, int24 tickUpper) {
        (, tickLower, tickUpper,) = abi.decode(getPositionAnswer(position), (uint256[5], int24, int24, uint256[5]));
    }

    function getLiquidity(Position memory position) internal pure override returns (uint128 liquidity) {
        liquidity = uint128(position.words[5]);
    }

    function hasRemoveHook(Position memory) internal pure override returns (bool) {
        return false;
    }

    function getPrincipalCall(Position memory position, uint256 price0, uint256 price1)
        internal
        pure
        override
        returns (bytes memory call_)
    {
        (int24 tickLower, int24 tickUpper) = getTicks(position);
        call_ = abi.encodeCall(
            UniswapV3AMExtension.getPrincipalAmounts,
            (tickLower, tickUpper, getPrincipalLiquidity(position), price0, price1)
        );
    }

    function getFeesCall(Position memory position) internal pure override returns (bytes memory call_) {
        call_ = abi.encodeCall(UniswapV3AMExtension.getFeeAmounts, (position.assetId));
    }

    function getPrincipalLiquidity(Position memory position) internal pure returns (uint128 liquidity) {
        liquidity = uint128(position.words[10]);
        if (liquidity == 0) liquidity = getLiquidity(position);
    }

    function getExpectedPrincipal(Position memory position, uint256 price0, uint256 price1)
        external
        view
        override
        returns (uint256 principal0, uint256 principal1)
    {
        (int24 tickLower, int24 tickUpper) = getTicks(position);
        (principal0, principal1) = LiquidityAmounts.getAmountsForLiquidity(
            IPositionAM(address(assetModule)).getSqrtPriceX96(price0, price1),
            TickMath.getSqrtRatioAtTick(tickLower),
            TickMath.getSqrtRatioAtTick(tickUpper),
            getPrincipalLiquidity(position)
        );
    }

    function getExpectedAmounts(uint256[2] memory principal, uint256[2] memory fees, AssetValueAndRiskFactors[2] memory)
        internal
        pure
        override
        returns (uint256 amount0, uint256 amount1)
    {
        unchecked {
            amount0 = principal[0] + min(fees[0], principal[0]);
            amount1 = principal[1] + min(fees[1], principal[1]);
        }
    }

    function getExpectedFees(Position memory position) external view override returns (uint256 fee0, uint256 fee1) {
        (int24 tickLower, int24 tickUpper) = getTicks(position);
        (int24 tick, uint256[2] memory outsideLower, uint256[2] memory outsideUpper) =
            getPoolState(tickLower, tickUpper);
        uint256[2] memory inside;
        unchecked {
            for (uint256 i; i < 2; ++i) {
                if (tick < tickLower) inside[i] = outsideLower[i] - outsideUpper[i];
                else if (tick >= tickUpper) inside[i] = outsideUpper[i] - outsideLower[i];
                else inside[i] = getGlobalGrowth(i) - outsideLower[i] - outsideUpper[i];
            }
        }
        fee0 = getExpectedFee(position, 0, inside[0]);
        fee1 = getExpectedFee(position, 1, inside[1]);
    }

    function getGlobalGrowth(uint256 index) internal view returns (uint256 growth) {
        growth = index == 0 ? pool.feeGrowthGlobal0X128() : pool.feeGrowthGlobal1X128();
    }

    function getExpectedFee(Position memory position, uint256 index, uint256 inside)
        internal
        pure
        returns (uint256 fee)
    {
        unchecked {
            fee = FullMath.mulDiv(inside - position.words[6 + index], getLiquidity(position), 2 ** 128)
                + uint128(position.words[8 + index]);
        }
    }

    function assertStoredLiquidity(
        ExposureState memory state,
        Position memory position,
        bytes memory call_,
        bool changes,
        uint256 newLiquidity
    ) internal {
        address target = address(assetModuleWithAnswers);
        setExposureState(state, target);
        setPosition(position);
        setUnderlyingAssets(
            target, getAssetKey(POSITION_MANAGER, position.assetId), true, getTokenKeys(getTokensOf(position))
        );
        vm.store(target, liquiditySlot(position.assetId), bytes32(position.words[10]));
        vm.prank(state.caller);
        (bool success,) = target.call(call_);
        assertEq(
            uint256(vm.load(target, liquiditySlot(position.assetId))),
            success && changes ? newLiquidity : position.words[10]
        );
    }

    /* //////////////////////////////////////////////////////////////
                                  TESTS
    ////////////////////////////////////////////////////////////// */

    function prove_setProtocol_RevertsAtItsFirstFailingCheckAndElseAddsThePositionManager(
        address caller,
        address owner,
        CallsMock.Answer memory answer,
        bytes32 otherSlot,
        bytes32 otherWord
    ) public {
        // Given: Any owner, and any answer of the registry.
        address target = address(assetModule);
        vm.assume(otherSlot != inAssetModuleSlot(POSITION_MANAGER) && otherSlot != OWNER_SLOT);
        vm.store(target, otherSlot, otherWord);
        vm.store(target, OWNER_SLOT, toWord(owner));
        calls.addAnswer(answer);

        // When: The caller sets the protocol.
        vm.prank(caller);
        (bool success, bytes memory result) = target.call(abi.encodeCall(UniswapV3AM.setProtocol, ()));

        // Then: It reverts unless the owner calls, and with the reason of the registry.
        assertEq(success, caller == owner && !answer.reverts);
        if (caller != owner) {
            assertEq(keccak256(result), keccak256(toError("UNAUTHORIZED")));
        } else if (answer.reverts) {
            assertEq(keccak256(result), keccak256(abi.encode(answer.word0, answer.word1)));
        }

        // And: Else the registry gets the position manager with asset type 2. Nothing else is written.
        assertEq(assetModule.inAssetModule(POSITION_MANAGER), success);
        assertEq(vm.load(target, otherSlot), otherWord);
        assertEq(calls.callsLength(), success ? 1 : 0);
        if (!success) return;
        (bytes32 dataHash, address callee) = calls.calls(0);
        assertEq(dataHash, keccak256(abi.encodeCall(IRegistry.addAsset, (uint96(2), POSITION_MANAGER))));
        assertEq(callee, registry);
    }

    function prove_processDirectDeposit_StoresTheLiquidityOnlyAtAmountOne(
        ExposureState memory state,
        Position memory position,
        uint256 amount
    ) public {
        // Given: Any stored liquidity, and any answer of the position manager.
        // When: The caller processes a direct deposit.
        // Then: An amount of one stores the liquidity of the position, and nothing else changes it.
        assertStoredLiquidity(
            state,
            position,
            abi.encodeCall(DerivedAM.processDirectDeposit, (state.creditor, state.asset, position.assetId, amount)),
            amount == 1,
            uint128(position.words[5])
        );
    }

    function prove_processIndirectDeposit_StoresTheLiquidityOnlyAtDeltaOne(
        ExposureState memory state,
        Position memory position,
        uint256 exposureUpperAssetToAsset,
        int256 deltaExposureUpperAssetToAsset
    ) public {
        // Given: Any stored liquidity, and any answer of the position manager.
        // When: The caller processes an indirect deposit.
        // Then: A delta of one stores the liquidity of the position, and nothing else changes it.
        assertStoredLiquidity(
            state,
            position,
            abi.encodeCall(
                DerivedAM.processIndirectDeposit,
                (
                    state.creditor,
                    state.asset,
                    position.assetId,
                    exposureUpperAssetToAsset,
                    deltaExposureUpperAssetToAsset
                )
            ),
            deltaExposureUpperAssetToAsset == 1,
            uint128(position.words[5])
        );
    }

    function prove_processDirectWithdrawal_DeletesTheLiquidityOnlyAtAmountOne(
        ExposureState memory state,
        Position memory position,
        uint256 amount
    ) public {
        // Given: Any stored liquidity.
        // When: The caller processes a direct withdrawal.
        // Then: An amount of one deletes the liquidity, and nothing else changes it.
        assertStoredLiquidity(
            state,
            position,
            abi.encodeCall(DerivedAM.processDirectWithdrawal, (state.creditor, state.asset, position.assetId, amount)),
            amount == 1,
            0
        );
    }

    function prove_processIndirectWithdrawal_DeletesTheLiquidityOnlyAtDeltaMinusOne(
        ExposureState memory state,
        Position memory position,
        uint256 exposureUpperAssetToAsset,
        int256 deltaExposureUpperAssetToAsset
    ) public {
        // Given: Any stored liquidity.
        // When: The caller processes an indirect withdrawal.
        // Then: A delta of minus one deletes the liquidity, and nothing else changes it.
        assertStoredLiquidity(
            state,
            position,
            abi.encodeCall(
                DerivedAM.processIndirectWithdrawal,
                (
                    state.creditor,
                    state.asset,
                    position.assetId,
                    exposureUpperAssetToAsset,
                    deltaExposureUpperAssetToAsset
                )
            ),
            deltaExposureUpperAssetToAsset == -1,
            0
        );
    }
}
