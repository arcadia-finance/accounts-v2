/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { IEmissionsHandler } from "../../../../src/asset-modules/Metadex03/interfaces/IEmissionsHandler.sol";
import { IFactoryRegistry } from "../../../../src/asset-modules/Metadex03/interfaces/IFactoryRegistry.sol";
import { IGaugeFactory } from "../../../../src/asset-modules/Metadex03/interfaces/IGaugeFactory.sol";
import { ILeafVoter } from "../../../../src/asset-modules/Metadex03/interfaces/ILeafVoter.sol";
import { IMetadex03Gauge } from "../../../../src/asset-modules/Metadex03/interfaces/IMetadex03Gauge.sol";
import { IRegistry } from "../../../../src/asset-modules/interfaces/IRegistry.sol";
import { StakedMetadex03AM } from "../../../../src/asset-modules/Metadex03/StakedMetadex03AM.sol";
import { StakedPosition_Symbolic_Test } from "./StakedPosition.symbolic.t.sol";
import { StakingAM } from "../../../../src/asset-modules/abstracts/AbstractStakingAM.sol";

/**
 * @notice Symbolic tests for the contract "StakedMetadex03AM".
 */
contract StakedMetadex03AM_Symbolic_Test is StakedPosition_Symbolic_Test {
    /* //////////////////////////////////////////////////////////////
                                 STRUCTS
    ////////////////////////////////////////////////////////////// */

    struct Deployment {
        address owner;
        address registry;
        address surplusRecipient;
        bool stableIsStable;
        bool volatileIsStable;
        address volatileLeafVoter;
        address factoryRegistry;
        address token;
        uint256 minRedeemAmount;
        bool isRoot;
    }

    /* //////////////////////////////////////////////////////////////
                                  TESTS
    ////////////////////////////////////////////////////////////// */

    function prove_constructor_RevertsAtItsFirstFailingCheckAndSetsTheContractsOfTheChain(
        Deployment memory deployment,
        FailingCall memory failingCall
    ) public {
        // Given: Any arguments, and any answers of the contracts of the chain.
        address predicted = vm.computeCreateAddress(address(this), vm.getNonce(address(this)));
        Expected memory expected;
        expected.failingCall = failingCall;
        expectError(
            expected,
            deployment.surplusRecipient == address(0) || deployment.surplusRecipient == predicted,
            StakingAM.RecipientNotValid.selector
        );
        bytes memory isStableCall = abi.encodeCall(IGaugeFactory.IS_STABLE, ());
        expectView(expected, stableGaugeFactory, isStableCall, toWord(deployment.stableIsStable));
        expectError(expected, !deployment.stableIsStable, StakedMetadex03AM.GaugeFactoryNotValid.selector);
        expectView(expected, volatileGaugeFactory, isStableCall, toWord(deployment.volatileIsStable));
        expectError(expected, deployment.volatileIsStable, StakedMetadex03AM.GaugeFactoryNotValid.selector);
        bytes memory leafVoterCall = abi.encodeCall(IGaugeFactory.LEAF_VOTER, ());
        expectView(expected, stableGaugeFactory, leafVoterCall, toWord(leafVoter));
        expectView(expected, volatileGaugeFactory, leafVoterCall, toWord(deployment.volatileLeafVoter));
        expectError(
            expected, deployment.volatileLeafVoter != leafVoter, StakedMetadex03AM.GaugeFactoryNotValid.selector
        );
        expectView(
            expected, leafVoter, abi.encodeCall(ILeafVoter.FACTORY_REGISTRY, ()), toWord(deployment.factoryRegistry)
        );
        expectView(expected, leafVoter, abi.encodeCall(ILeafVoter.EMISSIONS_HANDLER, ()), toWord(handler));
        if (deployment.isRoot) {
            setRootRewardToken(deployment.token);
            expectView(
                expected,
                leafVoter,
                abi.encodeCall(ILeafVoter.MIN_REDEEM_AMOUNT, ()),
                bytes32(deployment.minRedeemAmount)
            );
        } else {
            vm.mockCall(handler, abi.encodeCall(IEmissionsHandler.RECEIPT_TOKEN, ()), abi.encode(deployment.token));
        }

        // When: Deploying the module.
        try new StakedMetadex03AM(
            deployment.owner, deployment.registry, stableGaugeFactory, volatileGaugeFactory, deployment.surplusRecipient
        ) returns (
            StakedMetadex03AM stakedAM_
        ) {
            // Then: It deploys without a failing check, and has the contracts of the chain.
            assertFalse(expected.reverts);
            assertEq(address(stakedAM_), predicted);
            assertEq(stakedAM_.owner(), deployment.owner);
            assertEq(stakedAM_.REGISTRY(), deployment.registry);
            assertEq(stakedAM_.ASSET_TYPE(), 2);
            assertEq(stakedAM_.surplusRecipient(), deployment.surplusRecipient);
            assertEq(stakedAM_.STABLE_GAUGE_FACTORY(), stableGaugeFactory);
            assertEq(stakedAM_.VOLATILE_GAUGE_FACTORY(), volatileGaugeFactory);
            assertEq(stakedAM_.LEAF_VOTER(), leafVoter);
            assertEq(address(stakedAM_.FACTORY_REGISTRY()), deployment.factoryRegistry);
            assertEq(stakedAM_.EMISSIONS_HANDLER(), handler);
            assertEq(address(stakedAM_.REWARD_TOKEN()), deployment.token);
            assertEq(stakedAM_.IS_ROOT(), deployment.isRoot);
            assertEq(stakedAM_.MIN_REDEEM_AMOUNT(), deployment.isRoot ? deployment.minRedeemAmount : 0);
            assertEq(stakedAM_.STAKER(), vm.computeCreateAddress(predicted, 1));
            assertEq(stakedAM_.name(), "Arcadia Staked Metadex03 Positions");
            assertEq(stakedAM_.symbol(), "aSMDEXP");
            assertEq(stakedAM_.bookedSurplus(), 0);
        } catch (bytes memory reason) {
            // And: Else it reverts with that check.
            assertTrue(expected.reverts);
            assertEq(keccak256(reason), keccak256(expected.result));
        }
    }

    function prove_initialize_AddsTheModuleOnceTheRewardTokenIsAllowed(
        address owner,
        address caller,
        bool allowed,
        FailingCall memory failingCall
    ) public {
        // Given: Any owner, and any answers of the registry.
        setCaller(caller);
        stakedAM = stakedAMOnLeaf;
        address target = address(stakedAM);
        vm.store(target, ownerSlot, toWord(owner));
        Expected memory expected;
        expected.failingCall = failingCall;
        expectError(expected, caller != owner, "UNAUTHORIZED");
        expectView(expected, registry, abi.encodeCall(IRegistry.isAllowed, (rewardToken, 0)), toWord(allowed));
        expectError(expected, !allowed, StakedMetadex03AM.RewardTokenNotAllowed.selector);
        expectCall(expected, registry, abi.encodeCall(IRegistry.addAsset, (2, target)));

        // When: The caller initializes the module.
        vm.record();
        vm.prank(caller);
        (bool success, bytes memory result) = target.call(abi.encodeCall(StakingAM.initialize, ()));

        // Then: It reverts at its first failing check, else it adds itself to the registry.
        assertExpected(expected, success, result);
        if (!success) return;

        // And: It is an asset of the module, and nothing else is written.
        assertTrue(stakedAM.inAssetModule(target));
        assertWritesOnly(mappingSlot(target, 1, 0));
    }

    function prove_addAsset_RevertsAtItsFirstFailingCheckAndStoresTheGaugeOfThePool(
        address pool,
        address target_,
        address gaugeFactory,
        bool allowed,
        bool isAdded,
        FailingCall memory failingCall
    ) public {
        // Given: Any answers of the gauge and both registries, and a pool that may be added.
        stakedAM = stakedAMOnLeaf;
        address target = address(stakedAM);
        vm.store(target, mappingSlot(pool, assetStateSlot, 1), toWord(isAdded));
        Expected memory expected;
        expected.failingCall = failingCall;
        expectView(expected, gauge, abi.encodeCall(IMetadex03Gauge.stakingToken, ()), toWord(pool));
        expectView(expected, factoryRegistry, abi.encodeCall(IFactoryRegistry.gaugeToTarget, (gauge)), toWord(target_));
        expectError(expected, target_ != pool, StakedMetadex03AM.GaugeNotValid.selector);
        expectView(
            expected, factoryRegistry, abi.encodeCall(IFactoryRegistry.gaugeToFactory, (gauge)), toWord(gaugeFactory)
        );
        expectError(
            expected,
            gaugeFactory != stableGaugeFactory && gaugeFactory != volatileGaugeFactory,
            StakedMetadex03AM.GaugeNotValid.selector
        );
        expectView(expected, registry, abi.encodeCall(IRegistry.isAllowed, (pool, 0)), toWord(allowed));
        expectError(expected, !allowed, StakedMetadex03AM.PoolNotAllowed.selector);
        expectError(expected, isAdded, StakedMetadex03AM.AssetAlreadySet.selector);

        // When: Any caller adds the pool of the gauge.
        vm.record();
        vm.prank(CALLER);
        (bool success, bytes memory result) = target.call(abi.encodeCall(StakedMetadex03AM.addAsset, (gauge)));

        // Then: It reverts at its first failing check.
        assertExpected(expected, success, result);
        if (!success) return;

        // And: Else the pool is allowed with this gauge, and nothing else is written.
        assertEq(stakedAM.assetToGauge(pool), gauge);
        assertEq(uint256(vm.load(target, mappingSlot(pool, assetStateSlot, 1))), 1);
        bytes32[] memory slots = new bytes32[](2);
        slots[0] = mappingSlot(pool, assetToGaugeSlot, 0);
        slots[1] = mappingSlot(pool, assetStateSlot, 1);
        assertWritesOnly(target, slots);
    }

    function prove_isAllowed_IsTrueForTheIdsUpToTheLastPosition(address asset_, uint256 assetId, uint256 lastPositionId)
        public
    {
        // Given: Any last position.
        vm.store(address(stakedAMOnLeaf), lastPositionIdSlot, bytes32(lastPositionId));

        // When: Asking if an asset is allowed.
        bool allowed = stakedAMOnLeaf.isAllowed(asset_, assetId);

        // Then: It is for the module itself and an id up to that of the last position.
        assertEq(allowed, asset_ == address(stakedAMOnLeaf) && assetId <= lastPositionId);
    }

    function prove_assetState_positionState_bookedSurplus_surplusRecipient_assetToGauge_totalStaked_ReadTheirWords(
        address asset_,
        uint256 positionId,
        bytes32[8] memory words
    ) public {
        // Given: Any words of an asset, of a position and of the module.
        stakedAM = stakedAMOnLeaf;
        address target = address(stakedAM);
        vm.store(target, mappingSlot(asset_, assetStateSlot, 0), words[0]);
        vm.store(target, mappingSlot(asset_, assetStateSlot, 1), words[1]);
        vm.store(target, mappingSlot(positionId, positionStateSlot, 0), words[2]);
        vm.store(target, mappingSlot(positionId, positionStateSlot, 1), words[3]);
        vm.store(target, mappingSlot(positionId, positionStateSlot, 2), words[4]);
        vm.store(target, bookedSurplusSlot, words[5]);
        vm.store(target, surplusRecipientSlot, words[6]);
        vm.store(target, mappingSlot(asset_, assetToGaugeSlot, 0), words[7]);

        // When: Reading them.
        (bool success, bytes memory result) = target.staticcall(abi.encodeWithSignature("assetState(address)", asset_));

        // Then: Every field is its own part of its own word.
        assertTrue(success);
        assertEq(
            keccak256(result),
            keccak256(
                abi.encode(
                    uint128(uint256(words[0])), uint128(uint256(words[0] >> 128)), uint256(words[1]) % 2 ** 8 != 0
                )
            )
        );
        (success, result) = target.staticcall(abi.encodeWithSignature("positionState(uint256)", positionId));
        assertTrue(success);
        assertEq(
            keccak256(result),
            keccak256(
                abi.encode(
                    address(uint160(uint256(words[2]))),
                    uint128(uint256(words[3])),
                    uint128(uint256(words[3] >> 128)),
                    uint128(uint256(words[4]))
                )
            )
        );
        assertEq(stakedAM.bookedSurplus(), uint256(words[5]));
        assertEq(stakedAM.surplusRecipient(), address(uint160(uint256(words[6]))));
        assertEq(stakedAM.assetToGauge(asset_), address(uint160(uint256(words[7]))));
        assertEq(stakedAM.totalStaked(asset_), uint256(words[0] >> 128));
    }
}
