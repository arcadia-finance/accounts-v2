/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { AssetModule } from "../../../../src/asset-modules/abstracts/AbstractAM.sol";
import { AssetValueAndRiskFactors } from "../../../../src/libraries/AssetValuationLib.sol";
import { DerivedAM } from "../../../../src/asset-modules/abstracts/AbstractDerivedAM.sol";
import { FixedPointMathLib } from "../../../../lib/solmate/src/utils/FixedPointMathLib.sol";
import { IAeroPool } from "../../../../src/asset-modules/Aerodrome-Finance/interfaces/IAeroPool.sol";
import { IRegistry } from "../../../../src/asset-modules/interfaces/IRegistry.sol";
import { PositionValue_Symbolic_Test } from "./PositionValue.symbolic.t.sol";
import { WrappedAerodromeAM } from "../../../../src/asset-modules/Aerodrome-Finance/WrappedAerodromeAM.sol";
import { WrappedMetadex03AMExtension } from "../../../utils/extensions/WrappedMetadex03AMExtension.sol";
import { WrappedMetadex03AMHarness } from "./WrappedMetadex03AMHarness.sol";

/**
 * @notice Symbolic tests for the value and the exposures of the contract "WrappedMetadex03AM".
 */
// forge-lint: disable-next-item(unsafe-typecast)
contract WrappedMetadex03AM_Value_Symbolic_Test is PositionValue_Symbolic_Test {
    using FixedPointMathLib for uint256;

    /* //////////////////////////////////////////////////////////////
                                CONSTANTS
    ////////////////////////////////////////////////////////////// */

    address internal constant POOL = address(0x9001);
    address internal constant TOKEN0 = address(0x7000);
    address internal constant TOKEN1 = address(0x7001);

    bytes32 internal constant LAST_POSITION_ID_SLOT = bytes32(uint256(12));
    uint256 internal constant POOL_STATE_SLOT = 16;
    uint256 internal constant POSITION_STATE_SLOT = 17;
    uint256 internal constant TOKEN0_SLOT = 14;
    uint256 internal constant TOKEN1_SLOT = 15;

    /* //////////////////////////////////////////////////////////////
                             TEST CONTRACTS
    ////////////////////////////////////////////////////////////// */

    WrappedMetadex03AMExtension internal wrappedAM;

    /* //////////////////////////////////////////////////////////////
                                  SETUP
    ////////////////////////////////////////////////////////////// */

    function setUp() public override {
        super.setUp();
        wrappedAM = new WrappedMetadex03AMExtension(address(this), registry);
        assetModule = AssetModule(address(wrappedAM));
        assetModuleWithAnswers = new WrappedMetadex03AMHarness(address(this), registry, underlyingAssets);
    }

    /* //////////////////////////////////////////////////////////////
                              HELPER FUNCTIONS
    ////////////////////////////////////////////////////////////// */

    function setUnderlyingAssets(uint256 positionId, address[3] memory assets) internal override {
        // Stages a position in a pool of any two tokens.
        bytes32 slot = addToSlot(toSlot(positionId, POSITION_STATE_SLOT), 3);
        vm.store(address(wrappedAM), slot, toWord(assets[0]));
        vm.store(address(wrappedAM), keccak256(abi.encode(assets[0], TOKEN0_SLOT)), toWord(assets[1]));
        vm.store(address(wrappedAM), keccak256(abi.encode(assets[0], TOKEN1_SLOT)), toWord(assets[2]));
    }

    function setPosition(uint256 positionId, uint256[2] memory poolWords, uint256[3] memory positionWords) internal {
        // Stages any state of a position and its pool.
        setUnderlyingAssets(positionId, [POOL, TOKEN0, TOKEN1]);
        bytes32 slot = keccak256(abi.encode(POOL, POOL_STATE_SLOT));
        vm.store(address(wrappedAM), slot, bytes32(poolWords[0]));
        vm.store(address(wrappedAM), addToSlot(slot, 1), bytes32(poolWords[1]));
        slot = keccak256(abi.encode(positionId, POSITION_STATE_SLOT));
        for (uint256 i; i < 3; ++i) {
            vm.store(address(wrappedAM), slot, bytes32(positionWords[i]));
            slot = addToSlot(slot, 1);
        }
    }

    function setPoolAnswers(uint256[6] memory answers) internal {
        // Stages any fees of the pool.
        vm.mockCall(POOL, abi.encodeCall(IAeroPool.claimable0, (address(wrappedAM))), abi.encode(answers[0]));
        vm.mockCall(POOL, abi.encodeCall(IAeroPool.index0, ()), abi.encode(answers[1]));
        vm.mockCall(POOL, abi.encodeCall(IAeroPool.supplyIndex0, (address(wrappedAM))), abi.encode(answers[2]));
        vm.mockCall(POOL, abi.encodeCall(IAeroPool.claimable1, (address(wrappedAM))), abi.encode(answers[3]));
        vm.mockCall(POOL, abi.encodeCall(IAeroPool.index1, ()), abi.encode(answers[4]));
        vm.mockCall(POOL, abi.encodeCall(IAeroPool.supplyIndex1, (address(wrappedAM))), abi.encode(answers[5]));
    }

    function getExpectedAmounts(uint256 positionId, uint256 amount)
        external
        view
        returns (uint256[] memory amounts, AssetValueAndRiskFactors[] memory rates)
    {
        amounts = new uint256[](3);
        if (amount == 0) return (amounts, rates);
        (,,,, uint128 amountWrapped,) = wrappedAM.positionState(positionId);
        amounts[0] = amountWrapped;
        (amounts[1], amounts[2]) = wrappedAM.feesOf(positionId);
    }

    function getExpectedValueOfPosition(address creditor, address asset, uint256 positionId, uint256 amount)
        public
        view
        returns (uint256, uint256, uint256)
    {
        bytes32[] memory keys = wrappedAM.getUnderlyingAssets(getAssetKey(asset, positionId));
        (uint256[] memory amounts,) =
            wrappedAM.getUnderlyingAssetsAmounts(creditor, getAssetKey(asset, positionId), amount, keys);
        return wrappedAM.calculateValueAndRiskFactors(
            creditor, amounts, wrappedAM.getRateUnderlyingAssetsToUsd(creditor, keys)
        );
    }

    function getExpectedRiskFactors(address creditor, address asset, uint256 positionId)
        external
        view
        returns (uint16, uint16)
    {
        (, uint256 collateralFactor, uint256 liquidationFactor) =
            getExpectedValueOfPosition(creditor, asset, positionId, 1);
        return (uint16(collateralFactor), uint16(liquidationFactor));
    }

    function getExpectedValue(uint256[3] memory amounts, AssetValueAndRiskFactors[3] memory assets, uint256 riskFactor)
        external
        pure
        returns (uint256 value, uint256 collateralFactor, uint256 liquidationFactor)
    {
        uint256[3] memory values;
        for (uint256 i; i < 3; ++i) {
            values[i] = amounts[i].mulDivDown(assets[i].assetValue, 1e18);
        }
        value = values[0] + values[1] + values[2];
        if (value > 0) {
            unchecked {
                collateralFactor =
                    (values[0]
                            * assets[0].collateralFactor
                            + values[1]
                            * assets[1].collateralFactor
                            + values[2]
                            * assets[2].collateralFactor) / value;
                liquidationFactor =
                    (values[0]
                            * assets[0].liquidationFactor
                            + values[1]
                            * assets[1].liquidationFactor
                            + values[2]
                            * assets[2].liquidationFactor) / value;
            }
        }
        (collateralFactor, liquidationFactor) =
        (lower(riskFactor, collateralFactor), lower(riskFactor, liquidationFactor));
    }

    /* //////////////////////////////////////////////////////////////
                                  TESTS
    ////////////////////////////////////////////////////////////// */

    function prove_constructor_SetsTheOwnerTheRegistryAndTheNames(address owner, address registry_) public {
        // Given: Any owner and registry.
        // When: Deploying the asset module.
        WrappedMetadex03AMExtension deployed = new WrappedMetadex03AMExtension(owner, registry_);

        // Then: It has them, as an asset module of ERC721 assets.
        assertEq(deployed.owner(), owner);
        assertEq(deployed.REGISTRY(), registry_);
        assertEq(deployed.ASSET_TYPE(), 2);
        assertEq(deployed.name(), "Arcadia Wrapped Metadex03 Positions");
        assertEq(deployed.symbol(), "aWMDEXP");
    }

    function prove_addAsset_StoresTheTokensOfAnAllowedPoolForAnyCaller(
        address caller,
        address[2] memory tokens,
        bool[3] memory flags,
        bytes32[2] memory reasons,
        bytes32 otherSlot,
        bytes32 otherWord
    ) public {
        // Given: Any answer of the registry and of the pool, and any word in any other slot.
        bytes32 token0Slot = keccak256(abi.encode(POOL, TOKEN0_SLOT));
        bytes32 token1Slot = keccak256(abi.encode(POOL, TOKEN1_SLOT));
        vm.assume(otherSlot != token0Slot && otherSlot != token1Slot);
        vm.store(address(wrappedAM), otherSlot, otherWord);
        bytes memory call_ = abi.encodeCall(IRegistry.isAllowed, (POOL, 0));
        if (flags[0]) vm.mockCallRevert(registry, call_, abi.encode(reasons[0]));
        else vm.mockCall(registry, call_, abi.encode(flags[1]));
        call_ = abi.encodeCall(IAeroPool.tokens, ());
        if (flags[2]) vm.mockCallRevert(POOL, call_, abi.encode(reasons[1]));
        else vm.mockCall(POOL, call_, abi.encode(tokens[0], tokens[1]));

        // When: Any caller adds the pool.
        vm.prank(caller);
        (bool success, bytes memory result) =
            address(wrappedAM).call(abi.encodeCall(WrappedAerodromeAM.addAsset, (POOL)));

        // Then: It reverts with the registry, for a pool that is not allowed and with the pool.
        assertEq(success, !flags[0] && flags[1] && !flags[2]);
        assertEq(vm.load(address(wrappedAM), otherSlot), otherWord);
        if (!success) {
            if (flags[0]) assertEq(keccak256(result), keccak256(abi.encode(reasons[0])));
            else if (!flags[1]) assertEq(result, abi.encodeWithSelector(WrappedAerodromeAM.PoolNotAllowed.selector));
            else assertEq(keccak256(result), keccak256(abi.encode(reasons[1])));
            return;
        }

        // And: Else it stores both tokens of the pool.
        assertEq(wrappedAM.token0(POOL), tokens[0]);
        assertEq(wrappedAM.token1(POOL), tokens[1]);
    }

    function prove_isAllowed_IsTrueForItsOwnIdsUpToTheLastPosition(address asset, uint256 id, uint256 lastPositionId)
        public
    {
        // Given: Any id of the last position.
        vm.store(address(wrappedAM), LAST_POSITION_ID_SLOT, bytes32(lastPositionId));

        // When: Checking any asset and id.
        // Then: Only the asset module itself with an id up to the last one is allowed.
        assertEq(wrappedAM.isAllowed(asset, id), asset == address(wrappedAM) && id <= lastPositionId);
    }

    function prove_poolState_positionState_totalWrapped_token0_token1_ReadTheirWords(
        address pool,
        uint256 positionId,
        uint256[8] memory words
    ) public {
        // Given: Any words of a pool and of a position.
        bytes32 slot = keccak256(abi.encode(pool, POOL_STATE_SLOT));
        vm.store(address(wrappedAM), slot, bytes32(words[0]));
        vm.store(address(wrappedAM), addToSlot(slot, 1), bytes32(words[1]));
        slot = keccak256(abi.encode(positionId, POSITION_STATE_SLOT));
        for (uint256 i = 2; i < 6; ++i) {
            vm.store(address(wrappedAM), slot, bytes32(words[i]));
            slot = addToSlot(slot, 1);
        }
        vm.store(address(wrappedAM), keccak256(abi.encode(pool, TOKEN0_SLOT)), bytes32(words[6]));
        vm.store(address(wrappedAM), keccak256(abi.encode(pool, TOKEN1_SLOT)), bytes32(words[7]));

        // When: Reading them.
        (bool success, bytes memory result) =
            address(wrappedAM).staticcall(abi.encodeWithSignature("positionState(uint256)", positionId));

        // Then: Every field is its own part of its own word.
        assertTrue(success);
        assertEq(
            keccak256(result),
            keccak256(
                abi.encode(
                    uint128(words[2]),
                    uint128(words[2] >> 128),
                    uint128(words[3]),
                    uint128(words[3] >> 128),
                    uint128(words[4]),
                    address(uint160(words[5]))
                )
            )
        );
        (success, result) = address(wrappedAM).staticcall(abi.encodeWithSignature("poolState(address)", pool));
        assertTrue(success);
        assertEq(
            keccak256(result), keccak256(abi.encode(uint128(words[0]), uint128(words[0] >> 128), uint128(words[1])))
        );
        assertEq(wrappedAM.totalWrapped(pool), uint128(words[1]));
        assertEq(wrappedAM.token0(pool), address(uint160(words[6])));
        assertEq(wrappedAM.token1(pool), address(uint160(words[7])));
    }

    function prove_getUnderlyingAssets_AreThePoolAndItsTokens(
        address asset,
        uint96 positionId,
        address[3] memory assets
    ) public {
        // Given: Any position in a pool of any two tokens.
        setUnderlyingAssets(positionId, assets);

        // When: Getting its underlying assets.
        bytes32[] memory keys = wrappedAM.getUnderlyingAssets(getAssetKey(asset, positionId));

        // Then: They are the pool and both tokens.
        assertEq(keys.length, 3);
        for (uint256 i; i < 3; ++i) {
            assertEq(keys[i], getAssetKey(assets[i], 0));
        }
    }

    function prove_getUnderlyingAssetsAmounts_AreTheWrappedAmountAndTheFees(
        address creditor,
        address asset,
        uint96 positionId,
        uint256 amount,
        uint256[2] memory poolWords,
        uint256[3] memory positionWords,
        uint256[6] memory poolAnswers
    ) public {
        // Given: Any state of a position and its pool, and any fees of the pool.
        setPosition(positionId, poolWords, positionWords);
        setPoolAnswers(poolAnswers);

        // When: Getting its underlying amounts.
        // Then: They are the wrapped amount and the fees, and zero for an amount of zero.
        assertAnswersAs(
            abi.encodeCall(
                WrappedMetadex03AMExtension.getUnderlyingAssetsAmounts,
                (creditor, getAssetKey(asset, positionId), amount, new bytes32[](0))
            ),
            abi.encodeCall(this.getExpectedAmounts, (positionId, amount))
        );
    }

    function prove_calculateValueAndRiskFactors_AreTheValueOfTheAmountsAndTheFactorsWeightedByValue(
        address creditor,
        uint256[3] memory amounts,
        Rates memory rates
    ) public {
        // Given: Any amounts and rates of the assets, and any risk factor of the creditor.
        vm.store(address(wrappedAM), riskParamsSlot(creditor), bytes32(uint256(rates.riskFactor) << 224));

        // When: Calculating the value and the risk factors.
        // Then: They are the value of the amounts, and the weighted factors times that factor.
        assertAnswersAs(
            abi.encodeCall(
                WrappedMetadex03AMExtension.calculateValueAndRiskFactors,
                (creditor, toArray(amounts), toArray(rates.assets))
            ),
            abi.encodeCall(this.getExpectedValue, (amounts, rates.assets, rates.riskFactor))
        );
    }

    /// forge-config: default.symbolic.max_depth = 100000
    function prove_getValue_IsTheValueOfTheUnderlyingAmountsAtTheRatesOfTheRegistry(
        address creditor,
        address asset,
        uint96 positionId,
        uint256 amount,
        uint256[2] memory poolWords,
        uint256[3] memory positionWords,
        Rates memory rates
    ) public {
        // Given: Any position in a pool without new fees, and any answer of the registry.
        uint256[6] memory poolAnswers;
        setPosition(positionId, poolWords, positionWords);
        setPoolAnswers(poolAnswers);
        setRates(creditor, [POOL, TOKEN0, TOKEN1], rates);

        // When: Getting the value of the position.
        // Then: It is the value of its underlying amounts at the rates of the registry.
        assertAnswersAs(
            abi.encodeCall(DerivedAM.getValue, (creditor, asset, positionId, amount)),
            abi.encodeCall(this.getExpectedValueOfPosition, (creditor, asset, positionId, amount))
        );
    }

    /// forge-config: default.symbolic.max_depth = 100000
    function prove_getRiskFactors_AreThoseOfOnePosition(
        address creditor,
        address asset,
        uint96 positionId,
        uint256[2] memory poolWords,
        uint256[3] memory positionWords,
        Rates memory rates
    ) public {
        // Given: Any position in a pool without new fees, and any answer of the registry.
        uint256[6] memory poolAnswers;
        setPosition(positionId, poolWords, positionWords);
        setPoolAnswers(poolAnswers);
        setRates(creditor, [POOL, TOKEN0, TOKEN1], rates);

        // When: Getting its risk factors.
        // Then: They are those of the value of one position.
        assertAnswersAs(
            abi.encodeCall(AssetModule.getRiskFactors, (creditor, asset, positionId)),
            abi.encodeCall(this.getExpectedRiskFactors, (creditor, asset, positionId))
        );
    }
}
