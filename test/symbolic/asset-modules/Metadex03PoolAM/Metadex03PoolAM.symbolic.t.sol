/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { AerodromePoolAM } from "../../../../src/asset-modules/Aerodrome-Finance/AerodromePoolAM.sol";
import { Answers } from "../DefaultUniswapV4AM/summaries/Answers.sol";
import { AnswersMock } from "../../registries/AnswersMock.sol";
import { AssetModule } from "../../../../src/asset-modules/abstracts/AbstractAM.sol";
import { AssetValueAndRiskFactors } from "../../../../src/libraries/AssetValuationLib.sol";
import { CallsMock } from "../../registries/CallsMock.sol";
import { DerivedAM } from "../../../../src/asset-modules/abstracts/AbstractDerivedAM.sol";
import { FixedPointMathLib } from "../../../../lib/solmate/src/utils/FixedPointMathLib.sol";
import { FixedPointMathLib as SoladyFixedPointMathLib } from "../../../../lib/solady/src/utils/FixedPointMathLib.sol";
import { FullMath } from "../../../../src/asset-modules/UniswapV3/libraries/FullMath.sol";
import { IERC20 } from "../../../../src/interfaces/IERC20.sol";
import { IMetadex03Pool } from "../../../../src/asset-modules/Metadex03/interfaces/IMetadex03Pool.sol";
import { IMetadex03PoolFactory } from "../../../../src/asset-modules/Metadex03/interfaces/IMetadex03PoolFactory.sol";
import { IPositionAM } from "../DefaultUniswapV4AM/interfaces/IPositionAM.sol";
import { IRegistry } from "../../../../src/asset-modules/interfaces/IRegistry.sol";
import { Metadex03PoolAM } from "../../../../src/asset-modules/Metadex03/Metadex03PoolAM.sol";
import { Metadex03PoolAMExtension } from "../../../utils/extensions/Metadex03PoolAMExtension.sol";
import { Metadex03PoolAMHarness } from "./Metadex03PoolAMHarness.sol";
import { TokenPairAM_Symbolic_Test } from "../DefaultUniswapV4AM/TokenPairAM.symbolic.t.sol";
import { Unused } from "../../../../src/libraries/Unused.sol";

/**
 * @notice Symbolic tests for the contract "Metadex03PoolAM".
 */
contract Metadex03PoolAM_Symbolic_Test is TokenPairAM_Symbolic_Test {
    using FixedPointMathLib for uint256;

    /* //////////////////////////////////////////////////////////////
                                CONSTANTS
    ////////////////////////////////////////////////////////////// */

    bytes32 internal constant STABLE = "V2_STABLE";
    bytes32 internal constant VOLATILE = "V2_VOLATILE";
    uint256 internal constant ASSET_TO_INFORMATION_SLOT = 6;
    address internal constant POOL = address(0x9004);
    address internal constant STABLE_FACTORY = address(0x9005);
    address internal constant VOLATILE_FACTORY = address(0x9006);
    address internal constant TOKEN0 = address(0x7001);
    address internal constant TOKEN1 = address(0x7002);

    /* //////////////////////////////////////////////////////////////
                                 STRUCTS
    ////////////////////////////////////////////////////////////// */

    struct AddState {
        address caller;
        address owner;
        AnswersMock.Answer[2] isPool;
        AnswersMock.Answer tokens;
        AnswersMock.Answer poolType;
        bool[2] allowed;
        bool[2] allowedReverts;
        bytes32 reason;
        CallsMock.Answer answer;
    }

    struct PoolState {
        uint256 informationWord;
        uint256 reserve0;
        uint256 reserve1;
        uint256 totalSupply;
    }

    /* //////////////////////////////////////////////////////////////
                                  SETUP
    ////////////////////////////////////////////////////////////// */

    function setUp() public override {
        super.setUp();
        assetToUnderlyingAssetsSlot = 5;
        vm.setArbitraryStorage(Answers.ANSWERS);
        assetModule = AssetModule(
            address(new Metadex03PoolAMExtension(address(this), registry, STABLE_FACTORY, VOLATILE_FACTORY))
        );
        vm.etch(POOL, address(new AnswersMock()).code);
        vm.etch(STABLE_FACTORY, POOL.code);
        vm.etch(VOLATILE_FACTORY, POOL.code);
        assetModuleWithAnswers =
            new Metadex03PoolAMHarness(address(this), registry, STABLE_FACTORY, VOLATILE_FACTORY, underlyingAssets);
    }

    /* //////////////////////////////////////////////////////////////
                              HELPER FUNCTIONS
    ////////////////////////////////////////////////////////////// */

    function informationSlot(address asset) internal pure returns (bytes32 slot) {
        slot = keccak256(abi.encode(asset, ASSET_TO_INFORMATION_SLOT));
    }

    function getPoolTokens() internal pure returns (address[2] memory tokens) {
        tokens = [TOKEN0, TOKEN1];
    }

    function setAddState(AddState memory state) internal {
        // Stages the owner and any answers of the factories, the pool and the registry.
        vm.store(address(assetModule), OWNER_SLOT, toWord(state.owner));
        vm.assume(state.isPool[0].word0 < 2 && state.isPool[1].word0 < 2);
        AnswersMock(STABLE_FACTORY).setAnswer(abi.encodeCall(IMetadex03PoolFactory.isPool, (POOL)), state.isPool[0]);
        AnswersMock(VOLATILE_FACTORY).setAnswer(abi.encodeCall(IMetadex03PoolFactory.isPool, (POOL)), state.isPool[1]);
        (state.tokens.word0, state.tokens.word1) = (uint160(TOKEN0), uint160(TOKEN1));
        AnswersMock(POOL).setAnswer(abi.encodeCall(IMetadex03Pool.tokens, ()), state.tokens);
        AnswersMock(POOL).setAnswer(abi.encodeCall(IMetadex03Pool.POOL_TYPE, ()), state.poolType);
        address[2] memory tokens = getPoolTokens();
        for (uint256 i; i < 2; ++i) {
            bytes memory call_ = abi.encodeCall(IRegistry.isAllowed, (tokens[i], 0));
            if (state.allowedReverts[i]) vm.mockCallRevert(registry, call_, abi.encode(state.reason));
            else vm.mockCall(registry, call_, abi.encode(state.allowed[i]));
        }
        calls.addAnswer(state.answer);
    }

    function setPool(bool isStable, uint256 decimals0, uint256 decimals1) internal {
        // Stages a pool of two allowed tokens with fixed decimals.
        AddState memory state;
        state.owner = address(this);
        state.isPool[isStable ? 0 : 1].word0 = 1;
        (state.allowed[0], state.allowed[1]) = (true, true);
        state.poolType.word0 = uint256(isStable ? STABLE : VOLATILE);
        setAddState(state);
        vm.mockCall(TOKEN0, abi.encodeCall(IERC20.decimals, ()), abi.encode(decimals0));
        vm.mockCall(TOKEN1, abi.encodeCall(IERC20.decimals, ()), abi.encode(decimals1));
    }

    function setPoolState(PoolState memory state) internal {
        // Stages any reserves, any total supply and any information of the pool.
        vm.store(address(assetModule), informationSlot(POOL), bytes32(state.informationWord));
        vm.mockCall(
            POOL, abi.encodeCall(IMetadex03Pool.getReserves, ()), abi.encode(state.reserve0, state.reserve1, uint256(0))
        );
        vm.mockCall(POOL, abi.encodeCall(IMetadex03Pool.totalSupply, ()), abi.encode(state.totalSupply));
    }

    function getReason(AnswersMock.Answer memory answer) internal pure returns (bytes memory reason) {
        reason = abi.encode(answer.word0, answer.word1, answer.word2);
    }

    function getExpectedReason(AddState memory state) internal pure returns (bool passes, bytes memory reason) {
        if (state.caller != state.owner) return (false, toError("UNAUTHORIZED"));
        if (state.isPool[0].reverts) return (false, getReason(state.isPool[0]));
        if (state.isPool[0].word0 == 0) {
            if (state.isPool[1].reverts) return (false, getReason(state.isPool[1]));
            if (state.isPool[1].word0 == 0) {
                return (false, abi.encodeWithSelector(AerodromePoolAM.InvalidPool.selector));
            }
        }
        if (state.tokens.reverts) return (false, getReason(state.tokens));
        for (uint256 i; i < 2; ++i) {
            if (state.allowedReverts[i]) return (false, abi.encode(state.reason));
            if (!state.allowed[i]) return (false, abi.encodeWithSelector(AerodromePoolAM.AssetNotAllowed.selector));
        }
        if (state.poolType.reverts) return (false, getReason(state.poolType));
        bytes32 poolType = bytes32(state.poolType.word0);
        if (poolType != STABLE && poolType != VOLATILE) {
            return (false, abi.encodeWithSelector(Metadex03PoolAM.InvalidPoolType.selector));
        }
        if (state.answer.reverts) return (false, abi.encode(state.answer.word0, state.answer.word1));
        return (true, reason);
    }

    function getExpectedAmounts(PoolState memory state, AssetValueAndRiskFactors[2] memory rates, uint256 amount)
        external
        view
        returns (uint256[] memory amounts, AssetValueAndRiskFactors[] memory rates_)
    {
        amounts = new uint256[](2);
        rates_ = new AssetValueAndRiskFactors[](2);
        (rates_[0], rates_[1]) = (rates[0], rates[1]);
        if (rates[0].assetValue == 0 || rates[1].assetValue == 0) return (amounts, rates_);
        (bool isStable, uint256 unitCorrection0, uint256 unitCorrection1) =
            AerodromePoolAM(address(assetModule)).assetToInformation(POOL);
        (uint256 trustedReserve0, uint256 trustedReserve1) = isStable
            ? getTrustedReservesStable(state, rates, unitCorrection0, unitCorrection1)
            : getTrustedReservesVolatile(state, rates);
        amounts[0] = trustedReserve0.mulDivDown(amount, state.totalSupply);
        amounts[1] = trustedReserve1.mulDivDown(amount, state.totalSupply);
    }

    function getTrustedReservesVolatile(PoolState memory state, AssetValueAndRiskFactors[2] memory rates)
        internal
        pure
        returns (uint256 trustedReserve0, uint256 trustedReserve1)
    {
        uint256 k = state.reserve0 * state.reserve1;
        trustedReserve0 = FixedPointMathLib.sqrt(FullMath.mulDiv(rates[1].assetValue, k, rates[0].assetValue));
        trustedReserve1 = FullMath.mulDiv(trustedReserve0, rates[0].assetValue, rates[1].assetValue);
    }

    function getTrustedReservesStable(
        PoolState memory state,
        AssetValueAndRiskFactors[2] memory rates,
        uint256 unitCorrection0,
        uint256 unitCorrection1
    ) internal pure returns (uint256 trustedReserve0, uint256 trustedReserve1) {
        uint256 sqrtK = FixedPointMathLib.sqrt(
            getStableK(state.reserve0 * unitCorrection0, state.reserve1 * unitCorrection1)
        );
        (uint256 price0, uint256 price1) =
            (rates[0].assetValue / unitCorrection0, rates[1].assetValue / unitCorrection1);
        uint256 ratio = price0 > price1 ? getReserveRatio(price1, price0) : getReserveRatio(price0, price1);
        if (ratio == 0) return (0, 0);
        uint256 high = getHighestReserve(sqrtK, ratio);
        uint256 low = high.mulDivDown(ratio, 1e18);
        (trustedReserve0, trustedReserve1) = price0 > price1 ? (low, high) : (high, low);
        (trustedReserve0, trustedReserve1) = (trustedReserve0 / unitCorrection0, trustedReserve1 / unitCorrection1);
    }

    function getInformation(uint256 unitCorrection0, uint256 unitCorrection1) internal pure returns (uint256 word) {
        word = 1 | unitCorrection0 << 8 | unitCorrection1 << 72;
    }

    function getStableK(uint256 x, uint256 y) internal pure returns (uint256 k) {
        k = x.mulDivDown(y, 1e18) * ((x * x + y * y) / 1e18);
    }

    function getReserveRatio(uint256 lowestPrice, uint256 highestPrice) internal pure returns (uint256 ratio) {
        if (lowestPrice == highestPrice) return 1e18;
        uint256 root = SoladyFixedPointMathLib.cbrtWad(
            FullMath.mulDiv(highestPrice + lowestPrice, 1e18, highestPrice - lowestPrice)
        );
        ratio = FullMath.mulDiv(root - 1e18, 1e18, root + 1e18);
    }

    function getHighestReserve(uint256 sqrtK, uint256 ratio) internal pure returns (uint256 reserve) {
        uint256 divisor = ratio.mulDivUp(1e36 + ratio * ratio, 1e36) * 1e18;
        uint256 root = FixedPointMathLib.sqrt(divisor);
        if (root * root < divisor) ++root;
        reserve = FixedPointMathLib.sqrt(FullMath.mulDiv(sqrtK, 1e36, root));
    }

    function assertAmounts(
        PoolState memory state,
        AssetValueAndRiskFactors[2] memory rates,
        address creditor,
        uint256 amount
    ) internal {
        setPoolState(state);
        setRates(getPoolTokens(), rates, creditor);
        bytes32[2] memory keys = getTokenKeys(getPoolTokens());
        bytes32[] memory keys_ = new bytes32[](2);
        (keys_[0], keys_[1]) = (keys[0], keys[1]);
        bytes32 assetKey = toWord(POOL);
        assertAnswersAs(
            abi.encodeCall(IPositionAM.getUnderlyingAssetsAmounts, (creditor, assetKey, amount, keys_)),
            abi.encodeCall(this.getExpectedAmounts, (state, rates, amount))
        );
    }

    function assertAmountsAtAnyReserves(
        uint256 unitCorrection0,
        uint256 unitCorrection1,
        PoolState memory state,
        AssetValueAndRiskFactors[2] memory rates,
        address creditor,
        uint256 amount
    ) internal {
        state.informationWord = getInformation(unitCorrection0, unitCorrection1);
        vm.assume(state.reserve0 < (unitCorrection0 == 1 ? 2 ** 100 : 2 ** 60));
        vm.assume(state.reserve1 < (unitCorrection1 == 1 ? 2 ** 100 : 2 ** 60));
        (rates[0].assetValue, rates[1].assetValue) = (1e18 * unitCorrection0, 2e18 * unitCorrection1);
        assertAmounts(state, rates, creditor, amount);
    }

    function assertAmountsAtAnyRates(
        uint256 unitCorrection0,
        uint256 unitCorrection1,
        PoolState memory state,
        AssetValueAndRiskFactors[2] memory rates,
        address creditor,
        uint256 amount
    ) internal {
        state.informationWord = getInformation(unitCorrection0, unitCorrection1);
        (state.reserve0, state.reserve1) = (1e18 / unitCorrection0, 1e18 / unitCorrection1);
        vm.assume(rates[0].assetValue < 2 ** 128 && rates[1].assetValue < 2 ** 128);
        assertAmounts(state, rates, creditor, amount);
    }

    function assertPool(bool added, uint256 information) internal view {
        address target = address(assetModule);
        bytes32 slot = underlyingAssetsSlot(toWord(POOL));
        bytes32[2] memory keys = getTokenKeys(getPoolTokens());
        assertEq(assetModule.inAssetModule(POOL), added);
        assertEq(uint256(vm.load(target, slot)), added ? 2 : 0);
        slot = keccak256(abi.encode(slot));
        assertEq(vm.load(target, slot), added ? keys[0] : bytes32(0));
        assertEq(vm.load(target, addToSlot(slot, 1)), added ? keys[1] : bytes32(0));
        assertEq(uint256(vm.load(target, informationSlot(POOL))), information);
    }

    /* //////////////////////////////////////////////////////////////
                                  TESTS
    ////////////////////////////////////////////////////////////// */

    function prove_constructor_SetsTheOwnerTheRegistryAndBothFactories(
        address owner,
        address registry_,
        address stablePoolFactory,
        address volatilePoolFactory
    ) public {
        // Given: Any owner, registry and factories.
        // When: Deploying the asset module.
        Metadex03PoolAM deployed;
        try new Metadex03PoolAM(owner, registry_, stablePoolFactory, volatilePoolFactory) returns (
            Metadex03PoolAM assetModule_
        ) {
            deployed = assetModule_;
        } catch { }

        // Then: It has them, as an asset module of ERC20 assets without an Aerodrome factory.
        assertTrue(address(deployed) != address(0));
        assertEq(deployed.owner(), owner);
        assertEq(deployed.REGISTRY(), registry_);
        assertEq(deployed.ASSET_TYPE(), 1);
        assertEq(address(deployed.STABLE_POOL_FACTORY()), stablePoolFactory);
        assertEq(address(deployed.VOLATILE_POOL_FACTORY()), volatilePoolFactory);
        assertEq(address(deployed.AERO_FACTORY()), Unused.IMMUTABLE);
    }

    function prove_addAsset_RevertsAtItsFirstFailingCheck(AddState memory state) public {
        // Given: Any caller and owner, and any answers of the factories, the registry and the pool.
        setAddState(state);
        vm.mockCall(TOKEN0, abi.encodeCall(IERC20.decimals, ()), abi.encode(18));
        vm.mockCall(TOKEN1, abi.encodeCall(IERC20.decimals, ()), abi.encode(6));

        // When: The caller adds the pool.
        vm.prank(state.caller);
        (bool success, bytes memory result) =
            address(assetModule).call(abi.encodeCall(AerodromePoolAM.addAsset, (POOL)));

        // Then: It reverts at its first failing check.
        (bool passes, bytes memory reason) = getExpectedReason(state);
        assertEq(success, passes);
        if (!success) assertEq(keccak256(result), keccak256(reason));
    }

    function prove_addAsset_StoresThePool(bool isStable, bool inBothFactories, bytes32 otherSlot, bytes32 otherWord)
        public
    {
        // Given: A pool of 18 and 6 decimals and any type, in one or both factories, and any other word.
        address target = address(assetModule);
        bytes32 slot = underlyingAssetsSlot(toWord(POOL));
        bytes32 keysSlot = keccak256(abi.encode(slot));
        vm.assume(otherSlot != OWNER_SLOT && otherSlot != inAssetModuleSlot(POOL) && otherSlot != informationSlot(POOL));
        vm.assume(otherSlot != slot && otherSlot != keysSlot && otherSlot != addToSlot(keysSlot, 1));
        vm.store(target, otherSlot, otherWord);
        vm.store(target, inAssetModuleSlot(POOL), bytes32(0));
        vm.store(target, informationSlot(POOL), bytes32(0));
        setKeys(target, slot, 0, bytes32(0), bytes32(0));
        if (isStable) setPool(true, 18, 6);
        else setPool(false, 18, 6);
        if (inBothFactories) {
            bytes memory call_ = abi.encodeCall(IMetadex03PoolFactory.isPool, (POOL));
            AnswersMock.Answer memory answer;
            answer.word0 = 1;
            AnswersMock(STABLE_FACTORY).setAnswer(call_, answer);
            AnswersMock(VOLATILE_FACTORY).setAnswer(call_, answer);
        }

        // When: The owner adds the pool.
        (bool success,) = target.call(abi.encodeCall(AerodromePoolAM.addAsset, (POOL)));

        // Then: It stores the flag and the tokens of the pool, and the information of a stable pool only.
        assertTrue(success);
        assertPool(true, isStable ? getInformation(1, 1e12) : 0);
        assertEq(vm.load(target, otherSlot), otherWord);

        // And: The registry gets the pool with asset type 1.
        assertEq(calls.callsLength(), 1);
        (bytes32 dataHash, address callee) = calls.calls(0);
        assertEq(dataHash, keccak256(abi.encodeCall(IRegistry.addAsset, (uint96(1), POOL))));
        assertEq(callee, registry);
    }

    function prove_addAsset_StoresTheUnitCorrectionsOfUpToEighteenDecimals(uint256 decimalsWord, bool isToken1) public {
        // Given: A stable pool of a token with up to 18 decimals and a token with 18 decimals.
        vm.assume(decimalsWord <= 18);
        uint256 decimals;
        while (decimals < decimalsWord) ++decimals;
        if (isToken1) setPool(true, 18, decimals);
        else setPool(true, decimals, 18);

        // When: The owner adds the pool.
        AerodromePoolAM(address(assetModule)).addAsset(POOL);

        // Then: The unit correction of each token is ten to the power of its missing decimals.
        uint256 correction = 10 ** (18 - decimals);
        assertPool(true, isToken1 ? getInformation(1, correction) : getInformation(correction, 1));
    }

    function prove_addAsset_RevertsForAStablePoolWithMoreThanEighteenDecimals(uint8 decimals, bool isToken1) public {
        // Given: A stable pool of a token with more than 18 decimals.
        vm.assume(decimals > 18);
        if (isToken1) setPool(true, 18, decimals);
        else setPool(true, decimals, 18);

        // When: The owner adds the pool.
        (bool success, bytes memory result) =
            address(assetModule).call(abi.encodeCall(AerodromePoolAM.addAsset, (POOL)));

        // Then: It reverts with an arithmetic panic and stores nothing.
        assertFalse(success);
        assertEq(result, abi.encodeWithSignature("Panic(uint256)", 0x11));
        assertPool(false, 0);
    }

    function prove_isAllowed_IsTheFlagOfThePool(address asset, uint256 assetId, uint256 word) public {
        // Given: Any word of the asset.
        vm.store(address(assetModule), inAssetModuleSlot(asset), bytes32(word));

        // When: Asking if the asset is allowed for any id.
        // Then: It is the flag of the asset.
        assertEq(assetModule.isAllowed(asset, assetId), uint8(word) != 0);
    }

    function prove_assetToInformation_ReadsThePackedWord(address asset, uint256 word) public {
        // Given: Any word of the asset.
        vm.store(address(assetModule), informationSlot(asset), bytes32(word));

        // When: Reading the information of the asset.
        (bool stable, uint64 unitCorrection0, uint64 unitCorrection1) =
            AerodromePoolAM(address(assetModule)).assetToInformation(asset);

        // Then: Each field is its own part of the word.
        assertEq(stable, uint8(word) != 0);
        assertEq(unitCorrection0, uint64(word >> 8));
        assertEq(unitCorrection1, uint64(word >> 72));
    }

    function prove_getRiskFactors_AreTheLowestOfBothTokensTimesTheRiskFactorOfTheCreditor(
        address[2] memory tokens,
        FactorsAnswer memory answer,
        address creditor,
        address asset,
        uint256 assetId,
        uint16 riskFactor
    ) public {
        // Given: Any two stored tokens, and any factors of both tokens.
        setUnderlyingAssets(address(assetModule), toWord(asset), true, getTokenKeys(tokens));
        setFactors(tokens, answer, creditor);
        uint256 storedRiskFactor = setRiskFactor(riskFactor, creditor);

        // When: Getting the risk factors for any id.
        (bool success, bytes memory result) =
            address(assetModule).staticcall(abi.encodeCall(AssetModule.getRiskFactors, (creditor, asset, assetId)));

        // Then: It reverts only with the registry.
        assertEq(success, !answer.reverts);
        if (!success) {
            assertEq(keccak256(result), keccak256(abi.encode(answer.reason)));
            return;
        }

        // And: Else each factor is the lowest of both tokens times the risk factor, rounded down.
        (uint16 collateralFactor, uint16 liquidationFactor) = abi.decode(result, (uint16, uint16));
        uint256 lowest = min(answer.collateralFactors[0], answer.collateralFactors[1]);
        assertEq(collateralFactor, uint16(storedRiskFactor.mulDivDown(lowest, 10_000)));
        lowest = min(answer.liquidationFactors[0], answer.liquidationFactors[1]);
        assertEq(liquidationFactor, uint16(storedRiskFactor.mulDivDown(lowest, 10_000)));
    }

    function prove_getUnderlyingAssetsAmounts_AreTheShareInTheTrustedReservesOfAVolatilePool(
        PoolState memory state,
        AssetValueAndRiskFactors[2] memory rates,
        address creditor,
        uint256 amount
    ) public {
        // Given: A volatile pool with any reserves and any total supply, and any rates of both tokens.
        state.informationWord = 0;
        assertAmounts(state, rates, creditor, amount);
    }

    /// forge-config: default.symbolic.timeout = 300
    function prove_getUnderlyingAssetsAmounts_AreTheShareInTheTrustedReservesOfAStablePoolOfALowerToken0(
        PoolState memory state,
        AssetValueAndRiskFactors[2] memory rates,
        address creditor,
        uint256 amount
    ) public {
        // Given: A stable pool of 18 decimals, with a rate of token0 up to that of token1.
        state.informationWord = getInformation(1, 1);
        vm.assume(state.reserve0 < 2 ** 100 && state.reserve1 < 2 ** 100);
        vm.assume(rates[0].assetValue < 2 ** 128 && rates[1].assetValue < 2 ** 128);
        vm.assume(rates[0].assetValue <= rates[1].assetValue);

        // When: Getting the underlying amounts of any amount.
        // Then: They are the share of the amount in the total supply of the trusted reserves.
        assertAmounts(state, rates, creditor, amount);
    }

    /// forge-config: default.symbolic.timeout = 300
    function prove_getUnderlyingAssetsAmounts_AreTheShareInTheTrustedReservesOfAStablePoolOfALowerToken1(
        PoolState memory state,
        AssetValueAndRiskFactors[2] memory rates,
        address creditor,
        uint256 amount
    ) public {
        // Given: A stable pool of 18 decimals, with a rate of token0 above that of token1.
        state.informationWord = getInformation(1, 1);
        vm.assume(state.reserve0 < 2 ** 100 && state.reserve1 < 2 ** 100);
        vm.assume(rates[0].assetValue < 2 ** 128 && rates[1].assetValue < 2 ** 128);
        vm.assume(rates[0].assetValue > rates[1].assetValue);

        // When: Getting the underlying amounts of any amount.
        // Then: They are the share of the amount in the total supply of the trusted reserves.
        assertAmounts(state, rates, creditor, amount);
    }

    /// forge-config: default.symbolic.timeout = 300
    function prove_getUnderlyingAssetsAmounts_AreTheShareInTheTrustedReservesOfAStablePoolOfEighteenAndSixDecimalsAtAnyReserves(
        PoolState memory state,
        AssetValueAndRiskFactors[2] memory rates,
        address creditor,
        uint256 amount
    ) public {
        // Given: A stable pool of 18 and 6 decimals, with any reserves and fixed rates.
        // When: Getting the underlying amounts of any amount.
        // Then: They are the share of the amount in the total supply of the trusted reserves.
        assertAmountsAtAnyReserves(1, 1e12, state, rates, creditor, amount);
    }

    /// forge-config: default.symbolic.timeout = 300
    function prove_getUnderlyingAssetsAmounts_AreTheShareInTheTrustedReservesOfAStablePoolOfSixAndEighteenDecimalsAtAnyReserves(
        PoolState memory state,
        AssetValueAndRiskFactors[2] memory rates,
        address creditor,
        uint256 amount
    ) public {
        // Given: A stable pool of 6 and 18 decimals, with any reserves and fixed rates.
        // When: Getting the underlying amounts of any amount.
        // Then: They are the share of the amount in the total supply of the trusted reserves.
        assertAmountsAtAnyReserves(1e12, 1, state, rates, creditor, amount);
    }

    /// forge-config: default.symbolic.timeout = 300
    function prove_getUnderlyingAssetsAmounts_AreTheShareInTheTrustedReservesOfAStablePoolOfSixDecimalsAtAnyReserves(
        PoolState memory state,
        AssetValueAndRiskFactors[2] memory rates,
        address creditor,
        uint256 amount
    ) public {
        // Given: A stable pool of 6 decimals, with any reserves and fixed rates.
        // When: Getting the underlying amounts of any amount.
        // Then: They are the share of the amount in the total supply of the trusted reserves.
        assertAmountsAtAnyReserves(1e12, 1e12, state, rates, creditor, amount);
    }

    /// forge-config: default.symbolic.timeout = 300
    function prove_getUnderlyingAssetsAmounts_AreTheShareInTheTrustedReservesOfAStablePoolOfEighteenAndSixDecimalsAtAnyRates(
        PoolState memory state,
        AssetValueAndRiskFactors[2] memory rates,
        address creditor,
        uint256 amount
    ) public {
        // Given: A stable pool of 18 and 6 decimals, with fixed reserves and any rates.
        // When: Getting the underlying amounts of any amount.
        // Then: They are the share of the amount in the total supply of the trusted reserves.
        assertAmountsAtAnyRates(1, 1e12, state, rates, creditor, amount);
    }

    /// forge-config: default.symbolic.timeout = 300
    function prove_getUnderlyingAssetsAmounts_AreTheShareInTheTrustedReservesOfAStablePoolOfSixAndEighteenDecimalsAtAnyRates(
        PoolState memory state,
        AssetValueAndRiskFactors[2] memory rates,
        address creditor,
        uint256 amount
    ) public {
        // Given: A stable pool of 6 and 18 decimals, with fixed reserves and any rates.
        // When: Getting the underlying amounts of any amount.
        // Then: They are the share of the amount in the total supply of the trusted reserves.
        assertAmountsAtAnyRates(1e12, 1, state, rates, creditor, amount);
    }

    /// forge-config: default.symbolic.timeout = 300
    function prove_getUnderlyingAssetsAmounts_AreTheShareInTheTrustedReservesOfAStablePoolOfSixDecimalsAtAnyRates(
        PoolState memory state,
        AssetValueAndRiskFactors[2] memory rates,
        address creditor,
        uint256 amount
    ) public {
        // Given: A stable pool of 6 decimals, with fixed reserves and any rates.
        // When: Getting the underlying amounts of any amount.
        // Then: They are the share of the amount in the total supply of the trusted reserves.
        assertAmountsAtAnyRates(1e12, 1e12, state, rates, creditor, amount);
    }

    function prove_processDirectDeposit_ActsAsDerivedAMOnIdZero(
        ExposureState memory state,
        uint256 assetId,
        uint256 amount
    ) public {
        // Given: Any words of an asset.
        state.assetId = 0;
        setExposureState(state, address(assetModuleWithAnswers));

        // When: The caller processes a direct deposit for any id, and in DerivedAM for id zero.
        // Then: The results and the stored words are the same.
        assertActsAsDerivedAM(
            state,
            address(assetModuleWithAnswers),
            abi.encodeCall(DerivedAM.processDirectDeposit, (state.creditor, state.asset, assetId, amount)),
            abi.encodeCall(DerivedAM.processDirectDeposit, (state.creditor, state.asset, 0, amount))
        );
    }

    function prove_processIndirectDeposit_ActsAsDerivedAMOnIdZero(
        ExposureState memory state,
        uint256 assetId,
        uint256 exposure,
        int256 delta
    ) public {
        // Given: Any words of an asset.
        state.assetId = 0;
        setExposureState(state, address(assetModuleWithAnswers));

        // When: The caller processes an indirect deposit for any id, and in DerivedAM for id zero.
        // Then: The results and the stored words are the same.
        assertActsAsDerivedAM(
            state,
            address(assetModuleWithAnswers),
            abi.encodeCall(DerivedAM.processIndirectDeposit, (state.creditor, state.asset, assetId, exposure, delta)),
            abi.encodeCall(DerivedAM.processIndirectDeposit, (state.creditor, state.asset, 0, exposure, delta))
        );
    }

    function prove_processDirectWithdrawal_ActsAsDerivedAMOnIdZero(
        ExposureState memory state,
        uint256 assetId,
        uint256 amount
    ) public {
        // Given: Any words of an asset.
        state.assetId = 0;
        setExposureState(state, address(assetModuleWithAnswers));

        // When: The caller processes a direct withdrawal for any id, and in DerivedAM for id zero.
        // Then: The results and the stored words are the same.
        assertActsAsDerivedAM(
            state,
            address(assetModuleWithAnswers),
            abi.encodeCall(DerivedAM.processDirectWithdrawal, (state.creditor, state.asset, assetId, amount)),
            abi.encodeCall(DerivedAM.processDirectWithdrawal, (state.creditor, state.asset, 0, amount))
        );
    }

    function prove_processIndirectWithdrawal_ActsAsDerivedAMOnIdZero(
        ExposureState memory state,
        uint256 assetId,
        uint256 exposure,
        int256 delta
    ) public {
        // Given: Any words of an asset.
        state.assetId = 0;
        setExposureState(state, address(assetModuleWithAnswers));

        // When: The caller processes an indirect withdrawal for any id, and in DerivedAM for id zero.
        // Then: The results and the stored words are the same.
        assertActsAsDerivedAM(
            state,
            address(assetModuleWithAnswers),
            abi.encodeCall(
                DerivedAM.processIndirectWithdrawal, (state.creditor, state.asset, assetId, exposure, delta)
            ),
            abi.encodeCall(DerivedAM.processIndirectWithdrawal, (state.creditor, state.asset, 0, exposure, delta))
        );
    }
}
