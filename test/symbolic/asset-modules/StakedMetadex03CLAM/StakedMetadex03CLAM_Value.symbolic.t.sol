/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { Answers } from "../DefaultUniswapV4AM/summaries/Answers.sol";
import { AssetModule } from "../../../../src/asset-modules/abstracts/AbstractAM.sol";
import { AssetValueAndRiskFactors } from "../../../../src/libraries/AssetValuationLib.sol";
import { DerivedAM } from "../../../../src/asset-modules/abstracts/AbstractDerivedAM.sol";
import { FixedPointMathLib } from "../../../../lib/solmate/src/utils/FixedPointMathLib.sol";
import { IRegistry } from "../../../../src/asset-modules/interfaces/IRegistry.sol";
import { LiquidityAmounts } from "../../../../src/asset-modules/UniswapV3/libraries/LiquidityAmounts.sol";
import { PositionValue_Symbolic_Test } from "../WrappedMetadex03AM/PositionValue.symbolic.t.sol";
import { StakedMetadex03CLAMExtension } from "../../../utils/extensions/StakedMetadex03CLAMExtension.sol";
import { StakedMetadex03CLAMHarness } from "./StakedMetadex03CLAMHarness.sol";
import { StakedSlipstreamAM } from "../../../../src/asset-modules/Slipstream/StakedSlipstreamAM.sol";
import { StakingContracts_Symbolic_Test } from "./StakingContracts.symbolic.t.sol";
import { TickMath } from "../../../../src/asset-modules/UniswapV3/libraries/TickMath.sol";

/**
 * @notice Symbolic tests for the value and the exposures of the contract "StakedMetadex03CLAM".
 */
// forge-lint: disable-next-item(unsafe-typecast)
contract StakedMetadex03CLAM_Value_Symbolic_Test is PositionValue_Symbolic_Test, StakingContracts_Symbolic_Test {
    using FixedPointMathLib for uint256;

    /* //////////////////////////////////////////////////////////////
                                CONSTANTS
    ////////////////////////////////////////////////////////////// */

    uint256 internal constant ASSET_TO_UNDERLYING_ASSETS_SLOT = 14;
    uint256 internal constant OWNER_OF_SLOT = 7;
    uint256 internal constant POOL_TO_GAUGE_SLOT = 15;
    uint256 internal constant POSITION_STATE_SLOT = 16;
    bytes32 internal constant SURPLUS_RECIPIENT_SLOT = bytes32(uint256(12));
    address internal constant TOKEN0 = address(0x7000);
    address internal constant TOKEN1 = address(0x7001);

    /* //////////////////////////////////////////////////////////////
                             TEST CONTRACTS
    ////////////////////////////////////////////////////////////// */

    StakedMetadex03CLAMExtension internal stakedAM;

    /* //////////////////////////////////////////////////////////////
                                  SETUP
    ////////////////////////////////////////////////////////////// */

    function setUp() public override {
        super.setUp();
        vm.setArbitraryStorage(Answers.ANSWERS);
        StakingContracts memory contracts = getStakingContracts();
        setStakingContracts(contracts, false, 0);
        stakedAM = new StakedMetadex03CLAMExtension(
            address(this), registry, contracts.gaugeFactory, contracts.rewardToken, address(this)
        );
        assetModule = AssetModule(address(stakedAM));
        assetModuleWithAnswers = new StakedMetadex03CLAMHarness(
            address(this), registry, contracts.gaugeFactory, contracts.rewardToken, address(this), underlyingAssets
        );
        vm.mockCall(registry, abi.encodeCall(IRegistry.isAllowed, (contracts.rewardToken, 0)), abi.encode(true));
    }

    /* //////////////////////////////////////////////////////////////
                              HELPER FUNCTIONS
    ////////////////////////////////////////////////////////////// */

    function setUnderlyingAssets(uint256 positionId, address[3] memory assets) internal override {
        // Stages the stored keys of any three underlying assets.
        bytes32 slot =
            keccak256(abi.encode(getAssetKey(address(stakedAM), positionId), ASSET_TO_UNDERLYING_ASSETS_SLOT));
        vm.store(address(stakedAM), slot, bytes32(uint256(3)));
        slot = keccak256(abi.encode(slot));
        for (uint256 i; i < 3; ++i) {
            vm.store(address(stakedAM), slot, getAssetKey(assets[i], 0));
            slot = addToSlot(slot, 1);
        }
    }

    function setPosition(uint256 positionId, uint256 word) internal {
        // Stages a position of any ticks and liquidity.
        setUnderlyingAssets(positionId, [TOKEN0, TOKEN1, getStakingContracts().rewardToken]);
        vm.store(address(stakedAM), keccak256(abi.encode(positionId, POSITION_STATE_SLOT)), bytes32(word));
    }

    function getExpectedSqrtPriceX96(uint256 price0, uint256 price1) external pure returns (uint160 sqrtPriceX96) {
        if (price1 == 0) return TickMath.MAX_SQRT_RATIO;
        sqrtPriceX96 = uint160(price0.mulDivDown(1e28, price1).sqrt() * 2 ** 96 / 1e14);
    }

    function getExpectedPrincipal(int24 tickLower, int24 tickUpper, uint128 liquidity, uint256 price0, uint256 price1)
        external
        view
        returns (uint256 principal0, uint256 principal1)
    {
        (principal0, principal1) = LiquidityAmounts.getAmountsForLiquidity(
            stakedAM.getSqrtPriceX96(price0, price1),
            TickMath.getSqrtRatioAtTick(tickLower),
            TickMath.getSqrtRatioAtTick(tickUpper),
            liquidity
        );
    }

    function getExpectedAmounts(uint256 positionId, uint256 amount, Rates memory rates)
        external
        view
        returns (uint256[] memory amounts, AssetValueAndRiskFactors[] memory rates_)
    {
        amounts = new uint256[](3);
        if (amount == 0) return (amounts, rates_);
        if (rates.reverts) {
            bytes32 reason = rates.reason;
            assembly ("memory-safe") {
                mstore(0, reason)
                revert(0, 32)
            }
        }
        (int24 tickLower, int24 tickUpper, uint128 liquidity,) = stakedAM.positionState(positionId);
        (amounts[0], amounts[1]) = stakedAM.getPrincipalAmounts(
            tickLower, tickUpper, liquidity, rates.assets[0].assetValue, rates.assets[1].assetValue
        );
        rates_ = toArray(rates.assets);
    }

    function getExpectedValueOfPosition(address creditor, address asset, uint256 positionId, uint256 amount)
        external
        view
        returns (uint256, uint256, uint256)
    {
        bytes32[] memory keys = stakedAM.getUnderlyingAssets(getAssetKey(asset, positionId));
        (uint256[] memory amounts,) =
            stakedAM.getUnderlyingAssetsAmounts(creditor, getAssetKey(asset, positionId), amount, keys);
        return stakedAM.calculateValueAndRiskFactors(creditor, amounts, getRates(creditor, keys));
    }

    function getRates(address creditor, bytes32[] memory keys)
        internal
        view
        returns (AssetValueAndRiskFactors[] memory rates)
    {
        address[] memory assets = new address[](3);
        uint256[] memory amounts = new uint256[](3);
        for (uint256 i; i < 3; ++i) {
            assets[i] = address(uint160(uint256(keys[i])));
            amounts[i] = 1e18;
        }
        rates = IRegistry(registry).getValuesInUsdRecursive(creditor, assets, new uint256[](3), amounts);
    }

    function getExpectedValue(uint256[3] memory amounts, AssetValueAndRiskFactors[3] memory assets, uint256 riskFactor)
        external
        pure
        returns (uint256 value, uint256 collateralFactor, uint256 liquidationFactor)
    {
        uint256 principal =
            amounts[0].mulDivDown(assets[0].assetValue, 1e18) + amounts[1].mulDivDown(assets[1].assetValue, 1e18);
        uint256 rewards = amounts[2].mulDivDown(assets[2].assetValue, 1e18);
        value = principal + rewards;
        if (value == 0) return (0, 0, 0);
        collateralFactor = min(assets[0].collateralFactor, assets[1].collateralFactor);
        liquidationFactor = min(assets[0].liquidationFactor, assets[1].liquidationFactor);
        unchecked {
            collateralFactor = (principal * collateralFactor + rewards * assets[2].collateralFactor) / value;
            liquidationFactor = (principal * liquidationFactor + rewards * assets[2].liquidationFactor) / value;
        }
        (collateralFactor, liquidationFactor) =
        (lower(riskFactor, collateralFactor), lower(riskFactor, liquidationFactor));
    }

    function min(uint256 a, uint256 b) internal pure returns (uint256 lowest) {
        lowest = a < b ? a : b;
    }

    /* //////////////////////////////////////////////////////////////
                                  TESTS
    ////////////////////////////////////////////////////////////// */

    function prove_initialize_RevertsForARewardTokenThatIsNotAllowed(address caller, address owner) public {
        // Given: Any owner, and a reward token the registry does not allow.
        vm.store(address(stakedAM), OWNER_SLOT, toWord(owner));
        address rewardToken = getStakingContracts().rewardToken;
        vm.mockCall(registry, abi.encodeCall(IRegistry.isAllowed, (rewardToken, 0)), abi.encode(false));

        // When: Any caller initializes the asset module.
        vm.prank(caller);
        (bool success, bytes memory result) = address(stakedAM).call(abi.encodeCall(StakedSlipstreamAM.initialize, ()));

        // Then: It reverts.
        assertFalse(success);
        if (caller != owner) assertEq(result, toError("UNAUTHORIZED"));
        else assertEq(result, abi.encodeWithSelector(StakedSlipstreamAM.RewardTokenNotAllowed.selector));
    }

    function prove_isAllowed_IsTrueForItsOwnIdsWithAnOwner(address asset, uint256 id, address owner) public {
        // Given: Any owner of an id.
        vm.store(address(stakedAM), keccak256(abi.encode(id, OWNER_OF_SLOT)), toWord(owner));

        // When: Checking any asset and id.
        // Then: Only the asset module itself with an id that has an owner is allowed.
        assertEq(stakedAM.isAllowed(asset, id), asset == address(stakedAM) && owner != address(0));
    }

    function prove_positionState_poolToGauge_surplusRecipient_ReadTheirWords(
        address pool,
        uint256 positionId,
        uint256[4] memory words
    ) public {
        // Given: Any words of a position, a pool and the surplus recipient.
        bytes32 slot = keccak256(abi.encode(positionId, POSITION_STATE_SLOT));
        vm.store(address(stakedAM), slot, bytes32(words[0]));
        vm.store(address(stakedAM), addToSlot(slot, 1), bytes32(words[1]));
        vm.store(address(stakedAM), keccak256(abi.encode(pool, POOL_TO_GAUGE_SLOT)), bytes32(words[2]));
        vm.store(address(stakedAM), SURPLUS_RECIPIENT_SLOT, bytes32(words[3]));

        // When: Reading them.
        (int24 tickLower, int24 tickUpper, uint128 liquidity, address gauge) = stakedAM.positionState(positionId);

        // Then: Every field is its own part of its own word.
        assertEq(tickLower, int24(uint24(words[0])));
        assertEq(tickUpper, int24(uint24(words[0] >> 24)));
        assertEq(liquidity, uint128(words[0] >> 48));
        assertEq(gauge, address(uint160(words[1])));
        assertEq(stakedAM.poolToGauge(pool), address(uint160(words[2])));
        assertEq(stakedAM.surplusRecipient(), address(uint160(words[3])));
    }

    function prove_assetToUnderlyingAssets_ReadsTheStoredKeysAndRevertsForALaterIndex(
        uint96 positionId,
        address[3] memory assets,
        uint256 index
    ) public {
        // Given: Any position with three underlying assets.
        setUnderlyingAssets(positionId, assets);
        bytes32 assetKey = getAssetKey(address(stakedAM), positionId);

        // When: Reading the key of any index.
        (bool success, bytes memory result) =
            address(stakedAM).staticcall(abi.encodeCall(stakedAM.assetToUnderlyingAssets, (assetKey, index)));

        // Then: It reverts for an index above two, and else is the key of that underlying asset.
        assertEq(success, index < 3);
        if (!success) {
            assertEq(result.length, 0);
            return;
        }
        for (uint256 i; i < 3; ++i) {
            if (index == i) assertEq(abi.decode(result, (bytes32)), getAssetKey(assets[i], 0));
        }

        // And: The underlying assets of the position are the three keys.
        bytes32[] memory keys = stakedAM.getUnderlyingAssets(assetKey);
        assertEq(keys.length, 3);
        for (uint256 i; i < 3; ++i) {
            assertEq(keys[i], getAssetKey(assets[i], 0));
        }
    }

    function prove_getSqrtPriceX96_IsTheRootOfThePriceRatioAndTheHighestPriceWithoutPriceOfToken1(
        uint256 price0,
        uint256 price1
    ) public view {
        // Given: Any prices of both tokens.
        // When: Getting the square root price.
        // Then: It is the root of the price ratio, or the highest price for a token1 of price 0.
        assertAnswersAs(
            abi.encodeCall(StakedMetadex03CLAMExtension.getSqrtPriceX96, (price0, price1)),
            abi.encodeCall(this.getExpectedSqrtPriceX96, (price0, price1))
        );
    }

    function prove_getPrincipalAmounts_AreThoseOfTheLiquidityAtTheTrustedPrice(
        int24 tickLower,
        int24 tickUpper,
        uint128 liquidity,
        uint256 price0,
        uint256 price1
    ) public view {
        // Given: Any ticks, liquidity and prices of both tokens.
        // When: Getting the principal amounts.
        // Then: They are those of the liquidity at the square root price of both prices.
        assertAnswersAs(
            abi.encodeCall(
                StakedMetadex03CLAMExtension.getPrincipalAmounts, (tickLower, tickUpper, liquidity, price0, price1)
            ),
            abi.encodeCall(this.getExpectedPrincipal, (tickLower, tickUpper, liquidity, price0, price1))
        );
    }

    function prove_getUnderlyingAssetsAmounts_AreThePrincipalOfTheStoredLiquidityWithoutRewards(
        address creditor,
        uint96 positionId,
        uint256 amount,
        uint256 word,
        Rates memory rates
    ) public {
        // Given: Any ticks and liquidity of a position, and any answer of the registry.
        setPosition(positionId, word);
        setRates(creditor, [TOKEN0, TOKEN1, getStakingContracts().rewardToken], rates);
        bytes32 assetKey = getAssetKey(address(stakedAM), positionId);

        // When: Getting its underlying amounts.
        // Then: They are the principal at the rates of the registry, and no rewards.
        assertAnswersAs(
            abi.encodeCall(
                StakedMetadex03CLAMExtension.getUnderlyingAssetsAmounts,
                (creditor, assetKey, amount, stakedAM.getUnderlyingAssets(assetKey))
            ),
            abi.encodeCall(this.getExpectedAmounts, (positionId, amount, rates))
        );
    }

    function prove_calculateValueAndRiskFactors_AreTheValueOfTheAmountsAndTheLowestFactorsWeightedWithTheReward(
        address creditor,
        uint256[3] memory amounts,
        Rates memory rates
    ) public {
        // Given: Any amounts and rates of the assets, and any risk factor of the creditor.
        vm.store(address(stakedAM), riskParamsSlot(creditor), bytes32(uint256(rates.riskFactor) << 224));

        // When: Calculating the value and the risk factors.
        // Then: They are the value of the amounts, and the weighted factors times that factor.
        assertAnswersAs(
            abi.encodeCall(
                StakedMetadex03CLAMExtension.calculateValueAndRiskFactors,
                (creditor, toArray(amounts), toArray(rates.assets))
            ),
            abi.encodeCall(this.getExpectedValue, (amounts, rates.assets, rates.riskFactor))
        );
    }

    /// forge-config: default.symbolic.max_depth = 100000
    function prove_getValue_IsTheValueOfTheUnderlyingAmountsAtTheRatesOfTheRegistry(
        address creditor,
        uint96 positionId,
        uint256 amount,
        uint256 word,
        Rates memory rates
    ) public {
        // Given: Any ticks and liquidity of a position, and any answer of the registry.
        setPosition(positionId, word);
        setRates(creditor, [TOKEN0, TOKEN1, getStakingContracts().rewardToken], rates);

        // When: Getting the value of the position.
        // Then: It is the value of its underlying amounts at the rates of the registry.
        address asset = address(stakedAM);
        assertAnswersAs(
            abi.encodeCall(DerivedAM.getValue, (creditor, asset, positionId, amount)),
            abi.encodeCall(this.getExpectedValueOfPosition, (creditor, asset, positionId, amount))
        );
    }

    /// forge-config: default.symbolic.max_depth = 100000
    function prove_getRiskFactors_AreThoseOfOnePosition(
        address creditor,
        uint96 positionId,
        uint256 word,
        Rates memory rates
    ) public {
        // Given: Any ticks and liquidity of a position, and any answer of the registry.
        setPosition(positionId, word);
        setRates(creditor, [TOKEN0, TOKEN1, getStakingContracts().rewardToken], rates);

        // When: Getting its value and its risk factors.
        address asset = address(stakedAM);
        (bool passes, bytes memory expected) =
            asset.staticcall(abi.encodeCall(DerivedAM.getValue, (creditor, asset, positionId, 1)));
        (bool success, bytes memory result) =
            asset.staticcall(abi.encodeCall(AssetModule.getRiskFactors, (creditor, asset, positionId)));

        // Then: The risk factors revert exactly as the value of one position.
        assertEq(success, passes);
        if (!success) {
            assertEq(keccak256(result), keccak256(expected));
            return;
        }

        // And: Else they are those of that value.
        (, uint256 collateralFactor, uint256 liquidationFactor) = abi.decode(expected, (uint256, uint256, uint256));
        (uint256 collateralFactor_, uint256 liquidationFactor_) = abi.decode(result, (uint256, uint256));
        assertEq(collateralFactor_, uint16(collateralFactor));
        assertEq(liquidationFactor_, uint16(liquidationFactor));
    }
}
