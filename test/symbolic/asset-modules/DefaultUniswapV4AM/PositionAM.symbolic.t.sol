/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { AssetModule } from "../../../../src/asset-modules/abstracts/AbstractAM.sol";
import { AssetValueAndRiskFactors } from "../../../../src/libraries/AssetValuationLib.sol";
import { CallsMock } from "../../registries/CallsMock.sol";
import { DerivedAM } from "../../../../src/asset-modules/abstracts/AbstractDerivedAM.sol";
import { FixedPointMathLib } from "../../../../lib/solmate/src/utils/FixedPointMathLib.sol";
import { IPositionAM } from "./interfaces/IPositionAM.sol";
import { IRegistry } from "../../../../src/asset-modules/interfaces/IRegistry.sol";
import { TickMath } from "../../../../lib/v4-periphery/lib/v4-core/src/libraries/TickMath.sol";
import { TokenPairAM_Symbolic_Test } from "./TokenPairAM.symbolic.t.sol";

/**
 * @notice Common logic and symbolic tests of the asset modules for liquidity positions of two tokens.
 */
// forge-lint: disable-next-item(unsafe-typecast)
abstract contract PositionAM_Symbolic_Test is TokenPairAM_Symbolic_Test {
    using FixedPointMathLib for uint256;

    /* //////////////////////////////////////////////////////////////
                                CONSTANTS
    ////////////////////////////////////////////////////////////// */

    address internal constant POSITION_MANAGER = address(0x9002);

    /* //////////////////////////////////////////////////////////////
                                 STRUCTS
    ////////////////////////////////////////////////////////////// */

    struct Position {
        uint256 assetId;
        address token0;
        address token1;
        uint256[11] words;
        bytes32 reason;
        bool reverts;
    }

    /* //////////////////////////////////////////////////////////////
                          FUNCTIONS TO IMPLEMENT
    ////////////////////////////////////////////////////////////// */

    function getPositionCall(uint256 assetId) internal pure virtual returns (bytes memory call_);

    function getPositionAnswer(Position memory position) internal pure virtual returns (bytes memory answer);

    function getLiquidity(Position memory position) internal view virtual returns (uint128 liquidity);

    function hasRemoveHook(Position memory position) internal pure virtual returns (bool);

    function setPool(Position memory position) internal virtual;

    function getPrincipalCall(Position memory position, uint256 price0, uint256 price1)
        internal
        view
        virtual
        returns (bytes memory call_);

    function getFeesCall(Position memory position) internal view virtual returns (bytes memory call_);

    function getExpectedPrincipal(Position memory position, uint256 price0, uint256 price1)
        external
        view
        virtual
        returns (uint256 principal0, uint256 principal1);

    function getExpectedFees(Position memory position) external view virtual returns (uint256 fee0, uint256 fee1);

    function getExpectedAmounts(
        uint256[2] memory principal,
        uint256[2] memory fees,
        AssetValueAndRiskFactors[2] memory rates
    ) internal pure virtual returns (uint256 amount0, uint256 amount1);

    /* //////////////////////////////////////////////////////////////
                              HELPER FUNCTIONS
    ////////////////////////////////////////////////////////////// */

    function setPosition(Position memory position) internal {
        // Stages any answer of the position manager for the position.
        bytes memory call_ = getPositionCall(position.assetId);
        if (position.reverts) vm.mockCallRevert(POSITION_MANAGER, call_, abi.encode(position.reason));
        else vm.mockCall(POSITION_MANAGER, call_, getPositionAnswer(position));
    }

    function getTokensOf(Position memory position) internal pure returns (address[2] memory tokens) {
        tokens = [position.token0, position.token1];
    }

    function getAnswer(bytes memory call_) internal view returns (uint256[2] memory words) {
        (bool success, bytes memory result) = address(assetModule).staticcall(call_);
        if (success) return abi.decode(result, (uint256[2]));
        assembly ("memory-safe") {
            revert(add(result, 32), mload(result))
        }
    }

    function getExpectedAmountsAndRates(Position memory position, AssetValueAndRiskFactors[2] memory rates)
        external
        view
        returns (uint256[] memory amounts, AssetValueAndRiskFactors[] memory rates_)
    {
        uint256[2] memory principal = getAnswer(getPrincipalCall(position, rates[0].assetValue, rates[1].assetValue));
        uint256[2] memory fees = getAnswer(getFeesCall(position));
        amounts = new uint256[](2);
        (amounts[0], amounts[1]) = getExpectedAmounts(principal, fees, rates);
        rates_ = new AssetValueAndRiskFactors[](2);
        (rates_[0], rates_[1]) = (rates[0], rates[1]);
    }

    function assertUnderlyingAssets(Position memory position, bool added) internal view {
        address target = address(assetModuleWithAnswers);
        bytes32 slot = underlyingAssetsSlot(getAssetKey(POSITION_MANAGER, position.assetId));
        assertEq(uint256(vm.load(target, slot)), added ? 2 : 0);
        bytes32[2] memory keys = getTokenKeys(getTokensOf(position));
        slot = keccak256(abi.encode(slot));
        assertEq(vm.load(target, slot), added ? keys[0] : bytes32(0));
        assertEq(vm.load(target, addToSlot(slot, 1)), added ? keys[1] : bytes32(0));
    }

    function assertProcessDeposit(
        ExposureState memory state,
        Position memory position,
        bool added,
        bool adds,
        bytes memory call_
    ) internal {
        address target = address(assetModuleWithAnswers);
        setExposureState(state, target);
        setPosition(position);
        setUnderlyingAssets(
            target, getAssetKey(POSITION_MANAGER, position.assetId), added, getTokenKeys(getTokensOf(position))
        );
        bytes memory reason;
        uint128 liquidity = getLiquidity(position);
        bool isValid = position.assetId <= type(uint96).max;
        if (!isValid) reason = abi.encodeWithSelector(IPositionAM.InvalidId.selector);
        else if (position.reverts) reason = abi.encode(position.reason);
        else reason = abi.encodeWithSelector(IPositionAM.ZeroLiquidity.selector);

        if (!adds || isValid && !position.reverts && liquidity != 0) {
            bool acts = assertActsAsDerivedAM(state, target, call_);
            assertUnderlyingAssets(position, added || adds && acts);
            return;
        }
        vm.prank(state.caller);
        (bool success, bytes memory result) = target.call(call_);
        assertFalse(success);
        assertEq(keccak256(result), keccak256(reason));
        assertSameExposures(state, target);
        assertUnderlyingAssets(position, added);
    }

    /* //////////////////////////////////////////////////////////////
                                  TESTS
    ////////////////////////////////////////////////////////////// */

    function prove_isAllowed_IsTrueForALivePositionOfTwoAllowedTokensWithoutARemoveHook(
        Position memory position,
        address asset,
        bool[2] memory allowed,
        bool[2] memory reverts
    ) public {
        // Given: Any position, and any answers of the registry for its tokens.
        setPosition(position);
        if (position.token0 == position.token1) (allowed[1], reverts[1]) = (allowed[0], reverts[0]);
        for (uint256 i; i < 2; ++i) {
            bytes memory call_ = abi.encodeCall(IRegistry.isAllowed, (i == 0 ? position.token0 : position.token1, 0));
            if (reverts[i]) vm.mockCallRevert(registry, call_, abi.encode(position.reason));
            else vm.mockCall(registry, call_, abi.encode(allowed[i]));
        }
        uint128 liquidity = getLiquidity(position);

        // When: Asking if the asset is allowed.
        (bool success, bytes memory result) =
            address(assetModule).staticcall(abi.encodeCall(AssetModule.isAllowed, (asset, position.assetId)));

        // Then: It reverts only with the registry.
        bool isPosition = asset == POSITION_MANAGER && !position.reverts && !hasRemoveHook(position);
        assertEq(success, !(isPosition && (reverts[0] || allowed[0] && reverts[1])));
        if (!success) {
            assertEq(keccak256(result), keccak256(abi.encode(position.reason)));
            return;
        }

        // And: Else it allows two allowed tokens with liquidity and no hook on removing liquidity.
        assertEq(abi.decode(result, (bool)), isPosition && allowed[0] && allowed[1] && liquidity > 0);
    }

    function prove_processDirectDeposit_AddsALivePositionAtAmountOneAndActsAsDerivedAM(
        ExposureState memory state,
        Position memory position,
        bool added,
        uint256 amount
    ) public {
        // Given: Any words and any answer of the position manager for a position.
        // When: The caller processes a direct deposit.
        // Then: At amount one it reverts for an invalid id or without liquidity, before the caller is checked.
        // And: Else it acts as DerivedAM, and an amount of one stores both tokens.
        state.assetId = position.assetId;
        assertProcessDeposit(
            state,
            position,
            added,
            amount == 1,
            abi.encodeCall(DerivedAM.processDirectDeposit, (state.creditor, state.asset, position.assetId, amount))
        );
    }

    function prove_processIndirectDeposit_AddsALivePositionAtDeltaOneAndActsAsDerivedAM(
        ExposureState memory state,
        Position memory position,
        bool added,
        uint256 exposureUpperAssetToAsset,
        int256 deltaExposureUpperAssetToAsset
    ) public {
        // Given: Any words and any answer of the position manager for a position.
        // When: The caller processes an indirect deposit with a delta of zero or one.
        // Then: At delta one it reverts for an invalid id or without liquidity, before the caller is checked.
        // And: Else it acts as DerivedAM, and a delta of one stores both tokens.
        vm.assume(deltaExposureUpperAssetToAsset == 0 || deltaExposureUpperAssetToAsset == 1);
        state.assetId = position.assetId;
        assertProcessDeposit(
            state,
            position,
            added,
            deltaExposureUpperAssetToAsset == 1,
            abi.encodeCall(
                DerivedAM.processIndirectDeposit,
                (
                    state.creditor,
                    state.asset,
                    position.assetId,
                    exposureUpperAssetToAsset,
                    deltaExposureUpperAssetToAsset
                )
            )
        );
    }

    function prove_processIndirectDeposit_RevertsForADeltaOtherThanZeroOrOne(
        address caller,
        address creditor,
        address asset,
        uint256 assetId,
        uint256 exposureUpperAssetToAsset,
        int256 deltaExposureUpperAssetToAsset
    ) public {
        // Given: Any delta but zero and one.
        vm.assume(deltaExposureUpperAssetToAsset != 0 && deltaExposureUpperAssetToAsset != 1);

        // When: The caller processes an indirect deposit.
        vm.prank(caller);
        (bool success, bytes memory result) = address(assetModule)
            .call(
                abi.encodeCall(
                    DerivedAM.processIndirectDeposit,
                    (creditor, asset, assetId, exposureUpperAssetToAsset, deltaExposureUpperAssetToAsset)
                )
            );

        // Then: It reverts.
        assertFalse(success);
        assertEq(result, abi.encodeWithSelector(IPositionAM.InvalidAmount.selector));
    }

    function prove_processDirectWithdrawal_ActsAsDerivedAM(ExposureState memory state, uint256 amount) public {
        // Given: Any words of an asset.
        setExposureState(state, address(assetModuleWithAnswers));

        // When: The caller processes a direct withdrawal in the asset module and in DerivedAM.
        // Then: The results and the stored words are the same.
        assertActsAsDerivedAM(
            state,
            address(assetModuleWithAnswers),
            abi.encodeCall(DerivedAM.processDirectWithdrawal, (state.creditor, state.asset, state.assetId, amount))
        );
    }

    function prove_processIndirectWithdrawal_ActsAsDerivedAM(
        ExposureState memory state,
        uint256 exposureUpperAssetToAsset,
        int256 deltaExposureUpperAssetToAsset
    ) public {
        // Given: Any words of an asset.
        setExposureState(state, address(assetModuleWithAnswers));

        // When: The caller processes an indirect withdrawal in the asset module and in DerivedAM.
        // Then: The results and the stored words are the same.
        assertActsAsDerivedAM(
            state,
            address(assetModuleWithAnswers),
            abi.encodeCall(
                DerivedAM.processIndirectWithdrawal,
                (state.creditor, state.asset, state.assetId, exposureUpperAssetToAsset, deltaExposureUpperAssetToAsset)
            )
        );
    }

    function prove_processDirectWithdrawal_OfTheWholeExposureLeavesNoExposure(
        ExposureState memory state,
        Position memory position,
        uint256[2] memory lastAmounts,
        uint256 amount
    ) public {
        // Given: Any exposures of the creditor to a position and its tokens.
        address target = address(assetModule);
        bytes32 assetKey = getAssetKey(POSITION_MANAGER, position.assetId);
        vm.assume(amount >= state.exposuresWord % 2 ** 112 && amount < 2 ** 255);
        vm.assume(lastAmounts[0] < 2 ** 255 && lastAmounts[1] < 2 ** 255);
        vm.store(target, exposuresSlot(state.creditor, assetKey), bytes32(state.exposuresWord));
        vm.store(target, riskParamsSlot(state.creditor), bytes32(state.riskParamsWord));
        vm.store(target, underlyingSlot(state.creditor, assetKey, 0), bytes32(lastAmounts[0]));
        vm.store(target, underlyingSlot(state.creditor, assetKey, 1), bytes32(lastAmounts[1]));
        setUnderlyingAssets(target, assetKey, true, getTokenKeys(getTokensOf(position)));

        // And: A registry without USD exposure for an exposure of zero.
        calls.addAnswer(CallsMock.Answer({ word0: 0, word1: 0, reverts: false }));
        calls.addAnswer(CallsMock.Answer({ word0: 0, word1: 0, reverts: false }));

        // When: The registry processes a direct withdrawal of at least the exposure.
        vm.prank(registry);
        DerivedAM(target).processDirectWithdrawal(state.creditor, POSITION_MANAGER, position.assetId, amount);

        // Then: No exposure to the position and to its tokens is left.
        assertEq(uint256(vm.load(target, exposuresSlot(state.creditor, assetKey))) % 2 ** 224, 0);
        assertEq(uint256(vm.load(target, underlyingSlot(state.creditor, assetKey, 0))), 0);
        assertEq(uint256(vm.load(target, underlyingSlot(state.creditor, assetKey, 1))), 0);

        // And: The registry gets the full decrease of each token.
        assertEq(calls.callsLength(), 2);
        for (uint256 i; i < 2; ++i) {
            (bytes32 dataHash, address callee) = calls.calls(i);
            assertEq(callee, registry);
            assertEq(
                dataHash,
                keccak256(
                    abi.encodeCall(
                        IRegistry.getUsdValueExposureToUnderlyingAssetAfterWithdrawal,
                        (state.creditor, i == 0 ? position.token0 : position.token1, 0, 0, -int256(lastAmounts[i]))
                    )
                )
            );
        }
    }

    function prove_getRiskFactors_AreTheLowestOfBothTokensTimesTheRiskFactorOfTheCreditor(
        Position memory position,
        FactorsAnswer memory answer,
        address creditor,
        address asset,
        uint16 riskFactor,
        bool added
    ) public {
        // Given: A position with or without stored tokens, and any factors of both tokens.
        if (!added) vm.assume(position.assetId <= type(uint96).max);
        setPosition(position);
        setUnderlyingAssets(
            address(assetModule), getAssetKey(asset, position.assetId), added, getTokenKeys(getTokensOf(position))
        );
        setFactors(getTokensOf(position), answer, creditor);
        uint256 storedRiskFactor = setRiskFactor(riskFactor, creditor);

        // When: Getting the risk factors.
        (bool success, bytes memory result) = address(assetModule)
            .staticcall(abi.encodeCall(AssetModule.getRiskFactors, (creditor, asset, position.assetId)));

        // Then: It reverts only with the registry, or with the position manager without stored tokens.
        assertEq(success, (added || !position.reverts) && !answer.reverts);
        if (!success) {
            bytes32 reason = !added && position.reverts ? position.reason : answer.reason;
            assertEq(keccak256(result), keccak256(abi.encode(reason)));
            return;
        }

        // And: Else each factor is the lowest of both tokens times the risk factor, rounded down.
        (uint16 collateralFactor, uint16 liquidationFactor) = abi.decode(result, (uint16, uint16));
        uint256 lowest = min(answer.collateralFactors[0], answer.collateralFactors[1]);
        assertEq(collateralFactor, uint16(storedRiskFactor.mulDivDown(lowest, 10_000)));
        lowest = min(answer.liquidationFactors[0], answer.liquidationFactors[1]);
        assertEq(liquidationFactor, uint16(storedRiskFactor.mulDivDown(lowest, 10_000)));
    }

    function prove_getSqrtPriceX96_IsTheRootOfThePriceRatioAndTheHighestPriceWithoutPriceOfToken1(
        uint256 priceToken0,
        uint256 priceToken1
    ) public view {
        // Given: Any prices of both tokens.
        // When: Getting the square root price.
        (bool success, bytes memory result) =
            address(assetModule).staticcall(abi.encodeCall(IPositionAM.getSqrtPriceX96, (priceToken0, priceToken1)));

        // Then: It reverts only when the price of token0 with 28 decimals does not fit.
        assertEq(success, priceToken1 == 0 || priceToken0 <= type(uint256).max / 1e28);
        if (!success) {
            assertEq(result, bytes(""));
            return;
        }

        // And: Else it is the root of the price ratio, and the highest price for a token1 without price.
        uint160 sqrtPriceX96 = abi.decode(result, (uint160));
        if (priceToken1 == 0) assertEq(sqrtPriceX96, TickMath.MAX_SQRT_PRICE);
        else assertEq(sqrtPriceX96, uint160(priceToken0.mulDivDown(1e28, priceToken1).sqrt() * 2 ** 96 / 1e14));
    }

    function prove_getPrincipalAmounts_AreThoseOfTheLiquidityAtTheTrustedPrice(
        Position memory position,
        uint256 price0,
        uint256 price1
    ) public view {
        // Given: Any position and any prices of both tokens.
        // When: Getting the principal amounts.
        // Then: They are those of the liquidity at the square root price of both prices.
        assertAnswersAs(
            getPrincipalCall(position, price0, price1),
            abi.encodeCall(this.getExpectedPrincipal, (position, price0, price1))
        );
    }

    function prove_getFeeAmounts_AreTheFeeGrowthInsideTheTicksForTheLiquidity(Position memory position) public {
        // Given: Any position in any pool state.
        setPool(position);
        setPosition(position);

        // When: Getting the fee amounts.
        // Then: They are the fee growth since the last collect for the liquidity, and the fees owed.
        vm.assume(!position.reverts);
        assertAnswersAs(getFeesCall(position), abi.encodeCall(this.getExpectedFees, (position)));
    }

    function prove_getUnderlyingAssetsAmounts_AreThePrincipalAndTheCappedFees(
        Position memory position,
        AssetValueAndRiskFactors[2] memory rates,
        address creditor,
        uint256 amount
    ) public {
        // Given: Any position in any pool state, and any rates of both tokens.
        vm.assume(!position.reverts && amount != 0);
        bytes32 assetKey = getAssetKey(POSITION_MANAGER, position.assetId);
        position.assetId = uint256(assetKey) >> 160;
        setPool(position);
        setPosition(position);
        setRates(getTokensOf(position), rates, creditor);

        // When: Getting the underlying amounts of any amount but zero.
        // Then: They are the principal and the capped fees at the rates of the registry.
        assertAnswersAs(
            abi.encodeCall(IPositionAM.getUnderlyingAssetsAmounts, (creditor, assetKey, amount, new bytes32[](2))),
            abi.encodeCall(this.getExpectedAmountsAndRates, (position, rates))
        );
    }

    function prove_getValue_OfAmountZeroIsZero(
        Position memory position,
        AssetValueAndRiskFactors[2] memory rates,
        address creditor,
        uint16 riskFactor
    ) public {
        // Given: Any position with stored tokens, and any rates of both tokens.
        vm.assume(rates[0].collateralFactor < 2 ** 128 && rates[1].collateralFactor < 2 ** 128);
        vm.assume(rates[0].liquidationFactor < 2 ** 128 && rates[1].liquidationFactor < 2 ** 128);
        setUnderlyingAssets(
            address(assetModule),
            getAssetKey(POSITION_MANAGER, position.assetId),
            true,
            getTokenKeys(getTokensOf(position))
        );
        setRates(getTokensOf(position), rates, creditor);
        setRiskFactor(riskFactor, creditor);

        // When: Getting the value of amount zero.
        (bool success, bytes memory result) = address(assetModule)
            .staticcall(abi.encodeCall(AssetModule.getValue, (creditor, POSITION_MANAGER, position.assetId, 0)));

        // Then: It is zero.
        assertTrue(success);
        (uint256 value,,) = abi.decode(result, (uint256, uint256, uint256));
        assertEq(value, 0);
    }
}
