/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { Answers } from "../DefaultUniswapV4AM/summaries/Answers.sol";
import { AssetModule } from "../../../../src/asset-modules/abstracts/AbstractAM.sol";
import { AssetValueAndRiskFactors } from "../../../../src/libraries/AssetValuationLib.sol";
import { CallsMock } from "../../registries/CallsMock.sol";
import { DerivedAM } from "../../../../src/asset-modules/abstracts/AbstractDerivedAM.sol";
import { FixedPointMathLib } from "../../../../lib/solmate/src/utils/FixedPointMathLib.sol";
import { IEmissionsHandler } from "../../../../src/asset-modules/Metadex03/interfaces/IEmissionsHandler.sol";
import { IGaugeFactory } from "../../../../src/asset-modules/Metadex03/interfaces/IGaugeFactory.sol";
import { ILeafVoter } from "../../../../src/asset-modules/Metadex03/interfaces/ILeafVoter.sol";
import { IRegistry } from "../../../../src/asset-modules/interfaces/IRegistry.sol";
import { ProcessAsDerivedAM_Symbolic_Test } from "../DefaultUniswapV4AM/ProcessAsDerivedAM.symbolic.t.sol";
import { StakedMetadex03AMExtension } from "../../../utils/extensions/StakedMetadex03AMExtension.sol";
import { StakedMetadex03AMHarness } from "./StakedMetadex03AMHarness.sol";

/**
 * @notice Symbolic tests for the value and the exposures of the contract "StakedMetadex03AM".
 */
// forge-lint: disable-next-item(unsafe-typecast)
contract StakedMetadex03AMValue_Symbolic_Test is ProcessAsDerivedAM_Symbolic_Test {
    using FixedPointMathLib for uint256;

    /* //////////////////////////////////////////////////////////////
                                CONSTANTS
    ////////////////////////////////////////////////////////////// */

    address internal constant CHAIN = address(0x9001);
    address internal constant POOL = address(0x9002);
    uint256 internal constant POSITION_STATE_SLOT = 18;
    address internal constant REWARD_TOKEN = address(0x9003);

    /* //////////////////////////////////////////////////////////////
                                 STRUCTS
    ////////////////////////////////////////////////////////////// */

    struct Rates {
        AssetValueAndRiskFactors[2] assets;
        bool reverts;
        bytes32 reason;
        uint256 riskParamsWord;
    }

    /* //////////////////////////////////////////////////////////////
                             TEST CONTRACTS
    ////////////////////////////////////////////////////////////// */

    StakedMetadex03AMExtension internal stakedAM;

    /* //////////////////////////////////////////////////////////////
                                  SETUP
    ////////////////////////////////////////////////////////////// */

    function setUp() public override {
        super.setUp();
        vm.setArbitraryStorage(Answers.ANSWERS);
        address stableGaugeFactory = address(0x9004);
        vm.mockCall(stableGaugeFactory, abi.encodeCall(IGaugeFactory.IS_STABLE, ()), abi.encode(true));
        vm.mockCall(stableGaugeFactory, abi.encodeCall(IGaugeFactory.LEAF_VOTER, ()), abi.encode(CHAIN));
        vm.mockCall(CHAIN, abi.encodeCall(IGaugeFactory.IS_STABLE, ()), abi.encode(false));
        vm.mockCall(CHAIN, abi.encodeCall(IGaugeFactory.LEAF_VOTER, ()), abi.encode(CHAIN));
        vm.mockCall(CHAIN, abi.encodeCall(ILeafVoter.FACTORY_REGISTRY, ()), abi.encode(CHAIN));
        vm.mockCall(CHAIN, abi.encodeCall(ILeafVoter.EMISSIONS_HANDLER, ()), abi.encode(CHAIN));
        vm.mockCall(CHAIN, abi.encodeCall(IEmissionsHandler.RECEIPT_TOKEN, ()), abi.encode(REWARD_TOKEN));
        stakedAM = new StakedMetadex03AMExtension(address(this), registry, stableGaugeFactory, CHAIN, address(this));
        assetModule = AssetModule(address(stakedAM));
        assetModuleWithAnswers = new StakedMetadex03AMHarness(
            address(this), registry, stableGaugeFactory, CHAIN, address(this), underlyingAssets
        );
    }

    /* //////////////////////////////////////////////////////////////
                              HELPER FUNCTIONS
    ////////////////////////////////////////////////////////////// */

    function setPosition(uint256 positionId, address asset, uint256 amountWord) internal {
        // Stages the staked asset of a position, and the packed amount staked.
        bytes32 slot = keccak256(abi.encode(positionId, POSITION_STATE_SLOT));
        vm.store(address(stakedAM), slot, toWord(asset));
        vm.store(address(stakedAM), addToSlot(slot, 1), bytes32(amountWord));
    }

    function setFactors(AssetValueAndRiskFactors[2] memory assets) internal pure {
        // Stages risk factors of at most 10,000.
        for (uint256 i; i < 2; ++i) {
            vm.assume(assets[i].collateralFactor <= 10_000 && assets[i].liquidationFactor <= 10_000);
        }
    }

    function setRates(address creditor, Rates memory rates) internal {
        // Stages any answer of the registry for one ether of both assets, and any risk factor.
        setFactors(rates.assets);
        vm.store(address(stakedAM), riskParamsSlot(creditor), bytes32(rates.riskParamsWord));
        address[] memory assets = new address[](2);
        (assets[0], assets[1]) = (POOL, REWARD_TOKEN);
        bytes memory call_ = abi.encodeCall(
            IRegistry.getValuesInUsdRecursive, (creditor, assets, new uint256[](2), toArray([uint256(1e18), 1e18]))
        );
        if (rates.reverts) vm.mockCallRevert(registry, call_, abi.encode(rates.reason));
        else vm.mockCall(registry, call_, abi.encode(toArray(rates.assets)));
    }

    function toArray(AssetValueAndRiskFactors[2] memory assets)
        internal
        pure
        returns (AssetValueAndRiskFactors[] memory assets_)
    {
        assets_ = new AssetValueAndRiskFactors[](2);
        (assets_[0], assets_[1]) = (assets[0], assets[1]);
    }

    function toArray(uint256[2] memory amounts) internal pure returns (uint256[] memory amounts_) {
        amounts_ = new uint256[](2);
        (amounts_[0], amounts_[1]) = (amounts[0], amounts[1]);
    }

    function getExpectedValue(address creditor, uint256[2] memory amounts, AssetValueAndRiskFactors[2] memory assets)
        external
        view
        returns (uint256 value, uint256 collateralFactor, uint256 liquidationFactor)
    {
        uint256 value0 = amounts[0].mulDivDown(assets[0].assetValue, 1e18);
        uint256 value1 = amounts[1].mulDivDown(assets[1].assetValue, 1e18);
        value = value0 + value1;
        if (value > 0) {
            unchecked {
                collateralFactor = (value0 * assets[0].collateralFactor + value1 * assets[1].collateralFactor) / value;
                liquidationFactor =
                    (value0 * assets[0].liquidationFactor + value1 * assets[1].liquidationFactor) / value;
            }
        }
        (,, uint256 riskFactor) = stakedAM.riskParams(creditor);
        collateralFactor = riskFactor.mulDivDown(collateralFactor, 10_000);
        liquidationFactor = riskFactor.mulDivDown(liquidationFactor, 10_000);
    }

    function getExpectedValueOfPosition(address creditor, address module, uint256 positionId, uint256 amount)
        public
        view
        returns (uint256, uint256, uint256)
    {
        bytes32 assetKey = getAssetKey(module, positionId);
        (uint256[] memory amounts,) = stakedAM.getUnderlyingAssetsAmounts(creditor, assetKey, amount, new bytes32[](0));
        address[] memory assets = new address[](2);
        (assets[0], assets[1]) = (POOL, REWARD_TOKEN);
        AssetValueAndRiskFactors[] memory rates = IRegistry(registry)
            .getValuesInUsdRecursive(creditor, assets, new uint256[](2), toArray([uint256(1e18), 1e18]));
        return stakedAM.calculateValueAndRiskFactors(creditor, amounts, rates);
    }

    function getExpectedRiskFactors(address creditor, address module, uint256 positionId)
        external
        view
        returns (uint16, uint16)
    {
        (, uint256 collateralFactor, uint256 liquidationFactor) =
            getExpectedValueOfPosition(creditor, module, positionId, 1);
        return (uint16(collateralFactor), uint16(liquidationFactor));
    }

    /* //////////////////////////////////////////////////////////////
                                  TESTS
    ////////////////////////////////////////////////////////////// */

    function prove_getUnderlyingAssets_AreTheStakedAssetAndTheRewardToken(
        address module,
        uint96 positionId,
        address asset
    ) public {
        // Given: Any position.
        setPosition(positionId, asset, 0);

        // When: Getting its underlying assets.
        bytes32[] memory keys = stakedAM.getUnderlyingAssets(getAssetKey(module, positionId));

        // Then: They are the staked asset and the reward token.
        assertEq(keys.length, 2);
        assertEq(keys[0], getAssetKey(asset, 0));
        assertEq(keys[1], getAssetKey(REWARD_TOKEN, 0));
    }

    function prove_getUnderlyingAssetsAmounts_AreTheAmountStakedWithoutTheRewards(
        address creditor,
        address module,
        uint96 positionId,
        address asset,
        uint256 amountWord,
        uint256 amount,
        uint256 rewardWord
    ) public {
        // Given: Any position with any rewards.
        setPosition(positionId, asset, amountWord);
        bytes32 slot = addToSlot(keccak256(abi.encode(uint256(positionId), POSITION_STATE_SLOT)), 2);
        vm.store(address(stakedAM), slot, bytes32(rewardWord));

        // When: Getting its underlying amounts.
        (uint256[] memory amounts, AssetValueAndRiskFactors[] memory rates) =
            stakedAM.getUnderlyingAssetsAmounts(creditor, getAssetKey(module, positionId), amount, new bytes32[](0));

        // Then: They are the amount staked and zero rewards, and zero for an amount of zero.
        assertEq(amounts.length, 2);
        assertEq(amounts[0], amount == 0 ? 0 : uint128(amountWord));
        assertEq(amounts[1], 0);
        assertEq(rates.length, 0);
    }

    function prove_calculateValueAndRiskFactors_AreTheValueOfBothAmountsAndTheFactorsWeightedByValue(
        address creditor,
        uint256[2] memory amounts,
        AssetValueAndRiskFactors[2] memory assets,
        uint256 riskParamsWord
    ) public {
        // Given: Any amounts, rates and risk factor, and asset factors of at most 10,000.
        setFactors(assets);
        vm.store(address(stakedAM), riskParamsSlot(creditor), bytes32(riskParamsWord));

        // When: Calculating the value and the risk factors.
        // Then: They are the value of both amounts, and the weighted and lowered factors.
        assertAnswersAs(
            abi.encodeCall(
                StakedMetadex03AMExtension.calculateValueAndRiskFactors, (creditor, toArray(amounts), toArray(assets))
            ),
            abi.encodeCall(this.getExpectedValue, (creditor, amounts, assets))
        );
    }

    function prove_getValue_IsTheValueOfTheUnderlyingAmountsAtTheRatesOfTheRegistry(
        address creditor,
        address module,
        uint96 positionId,
        uint256 amount,
        uint256 amountWord,
        Rates memory rates
    ) public {
        // Given: Any position, and any answer of the registry.
        setPosition(positionId, POOL, amountWord);
        setRates(creditor, rates);

        // When: Getting the value of the position.
        // Then: It is that of its underlying amounts at the rates of the registry, or its revert.
        assertAnswersAs(
            abi.encodeCall(DerivedAM.getValue, (creditor, module, positionId, amount)),
            abi.encodeCall(this.getExpectedValueOfPosition, (creditor, module, positionId, amount))
        );
    }

    function prove_getValue_OfAmountZeroIsZero(
        address creditor,
        address module,
        uint96 positionId,
        uint256 amountWord,
        Rates memory rates
    ) public {
        // Given: Any position, and any rates of the registry.
        rates.reverts = false;
        setPosition(positionId, POOL, amountWord);
        setRates(creditor, rates);

        // When: Getting the value of an amount of zero.
        (uint256 value, uint256 collateralFactor, uint256 liquidationFactor) =
            stakedAM.getValue(creditor, module, positionId, 0);

        // Then: It is zero, and so are the risk factors.
        assertEq(value, 0);
        assertEq(collateralFactor, 0);
        assertEq(liquidationFactor, 0);
    }

    function prove_getRiskFactors_AreThoseOfOnePosition(
        address creditor,
        address module,
        uint96 positionId,
        uint256 amountWord,
        Rates memory rates
    ) public {
        // Given: Any position, and any answer of the registry.
        setPosition(positionId, POOL, amountWord);
        setRates(creditor, rates);

        // When: Getting its risk factors.
        // Then: They are those of the value of one position.
        assertAnswersAs(
            abi.encodeCall(AssetModule.getRiskFactors, (creditor, module, positionId)),
            abi.encodeCall(this.getExpectedRiskFactors, (creditor, module, positionId))
        );
    }

    function prove_processDirectWithdrawal_OfTheWholeExposureLeavesNoExposure(
        ExposureState memory state,
        uint256[2] memory lastAmounts,
        uint256 amount
    ) public {
        // Given: Any exposures of the creditor to a position and its underlying assets.
        address target = address(stakedAM);
        uint256 positionId = uint96(state.assetId);
        bytes32 assetKey = getAssetKey(target, positionId);
        vm.assume(amount >= state.exposuresWord % 2 ** 112 && amount < 2 ** 255);
        setPosition(positionId, POOL, 0);
        vm.store(target, exposuresSlot(state.creditor, assetKey), bytes32(state.exposuresWord));
        vm.store(target, riskParamsSlot(state.creditor), bytes32(state.riskParamsWord));
        for (uint256 i; i < 2; ++i) {
            vm.assume(lastAmounts[i] < 2 ** 255);
            vm.store(target, underlyingSlot(state.creditor, assetKey, i), bytes32(lastAmounts[i]));
            calls.addAnswer(CallsMock.Answer({ word0: 0, word1: 0, reverts: false }));
        }

        // When: The registry processes a direct withdrawal of at least the exposure.
        vm.prank(registry);
        stakedAM.processDirectWithdrawal(state.creditor, target, positionId, amount);

        // Then: No exposure to the position and to its underlying assets is left.
        assertEq(uint256(vm.load(target, exposuresSlot(state.creditor, assetKey))) % 2 ** 224, 0);
        for (uint256 i; i < 2; ++i) {
            assertEq(uint256(vm.load(target, underlyingSlot(state.creditor, assetKey, i))), 0);
        }

        // And: The registry gets the full decrease of both underlying assets.
        assertEq(calls.callsLength(), 2);
        for (uint256 i; i < 2; ++i) {
            (bytes32 dataHash, address callee) = calls.calls(i);
            assertEq(callee, registry);
            assertEq(
                dataHash,
                keccak256(
                    abi.encodeCall(
                        IRegistry.getUsdValueExposureToUnderlyingAssetAfterWithdrawal,
                        (state.creditor, i == 0 ? POOL : REWARD_TOKEN, 0, 0, -int256(lastAmounts[i]))
                    )
                )
            );
        }
    }
}
