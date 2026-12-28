/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { Emissions } from "../../../../src/asset-modules/Metadex03/libraries/Emissions.sol";
import { IEmissionsHandler } from "../../../../src/asset-modules/Metadex03/interfaces/IEmissionsHandler.sol";
import { IFactoryRegistry } from "../../../../src/asset-modules/Metadex03/interfaces/IFactoryRegistry.sol";
import {
    ILeafMessageOrchestrator
} from "../../../../src/asset-modules/Metadex03/interfaces/ILeafMessageOrchestrator.sol";
import { ILeafVoter } from "../../../../src/asset-modules/Metadex03/interfaces/ILeafVoter.sol";
import {
    IMetadex03CLGaugeFactory
} from "../../../../src/asset-modules/Metadex03/interfaces/IMetadex03CLGaugeFactory.sol";
import { IMetadex03CLPool } from "../../../../src/asset-modules/Metadex03/interfaces/IMetadex03CLPool.sol";
import { IMinter } from "../../../../src/asset-modules/Metadex03/interfaces/IMinter.sol";
import {
    INonfungiblePositionManager
} from "../../../../src/asset-modules/Slipstream/interfaces/INonfungiblePositionManager.sol";
import { IRegistry } from "../../../../src/asset-modules/interfaces/IRegistry.sol";
import { IRootLocalAdapter } from "../../../../src/asset-modules/Metadex03/interfaces/IRootLocalAdapter.sol";
import {
    IRootMessageOrchestrator
} from "../../../../src/asset-modules/Metadex03/interfaces/IRootMessageOrchestrator.sol";
import { IVoter } from "../../../../src/asset-modules/Metadex03/interfaces/IVoter.sol";
import { StakedMetadex03CLAMExtension } from "../../../utils/extensions/StakedMetadex03CLAMExtension.sol";
import { StakedPositions_Symbolic_Test } from "./StakedPositions.symbolic.t.sol";
import { StakedSlipstreamAM } from "../../../../src/asset-modules/Slipstream/StakedSlipstreamAM.sol";

/**
 * @notice Symbolic tests for the constructor and the function "addGauge()" of the contract "StakedMetadex03CLAM".
 */
// forge-lint: disable-next-item(unsafe-typecast)
contract StakedMetadex03CLAM_Symbolic_Test is StakedPositions_Symbolic_Test {
    /* //////////////////////////////////////////////////////////////
                              HELPER FUNCTIONS
    ////////////////////////////////////////////////////////////// */

    function expectConstructor(
        Expected memory expected,
        bool isRoot,
        address[4] memory accounts,
        uint256 minRedeemAmount,
        Revert[12] memory answers,
        address deployed
    ) internal {
        // Stages the contracts the constructor asks, in the order it asks them.
        address gaugeFactory = contracts.gaugeFactory;
        address handler = contracts.handler;
        address leafVoter = contracts.leafVoter;
        bytes memory answer = abi.encode(contracts.positionManager);
        expectView(expected, gaugeFactory, abi.encodeCall(IMetadex03CLGaugeFactory.nft, ()), answers[0], answer);
        bool isInvalid = accounts[2] == address(0) || accounts[2] == deployed;
        expectRevertWhen(expected, isInvalid, abi.encodeWithSelector(StakedSlipstreamAM.RecipientNotValid.selector));
        bytes memory call_ = abi.encodeCall(INonfungiblePositionManager.factory, ());
        expectCall(expected, contracts.positionManager, call_, answers[1], abi.encode(contracts.clFactory));
        answer = abi.encode(leafVoter);
        expectView(expected, gaugeFactory, abi.encodeCall(IMetadex03CLGaugeFactory.leafVoter, ()), answers[2], answer);
        call_ = abi.encodeCall(ILeafVoter.EMISSIONS_HANDLER, ());
        expectView(expected, leafVoter, call_, answers[3], abi.encode(handler));
        call_ = abi.encodeCall(IEmissionsHandler.RECEIPT_TOKEN, ());
        if (isRoot) {
            vm.mockCallRevert(handler, call_, "");
            expectView(expected, leafVoter, abi.encodeCall(ILeafVoter.ORCHESTRATOR, ()), answers[4], answer);
            expectView(expected, leafVoter, abi.encodeCall(ILeafMessageOrchestrator.adapter, ()), answers[5], answer);
            call_ = abi.encodeCall(IRootLocalAdapter.ROOT_MESSAGE_ORCHESTRATOR, ());
            expectView(expected, leafVoter, call_, answers[6], answer);
            expectView(expected, leafVoter, abi.encodeCall(IRootMessageOrchestrator.VOTER, ()), answers[7], answer);
            expectView(expected, leafVoter, abi.encodeCall(IVoter.MINTER, ()), answers[8], answer);
            call_ = abi.encodeCall(IMinter.TOKEN, ());
            expectView(expected, leafVoter, call_, answers[9], abi.encode(accounts[3]));
        } else {
            vm.mockCall(handler, call_, abi.encode(accounts[3]));
        }
        bytes memory invalid = abi.encodeWithSelector(StakedSlipstreamAM.RewardTokenNotValid.selector);
        expectRevertWhen(expected, accounts[3] != contracts.rewardToken, invalid);
        call_ = abi.encodeCall(ILeafVoter.FACTORY_REGISTRY, ());
        expectView(expected, leafVoter, call_, answers[10], abi.encode(contracts.factoryRegistry));
        if (!isRoot) return;
        call_ = abi.encodeCall(ILeafVoter.MIN_REDEEM_AMOUNT, ());
        expectView(expected, leafVoter, call_, answers[11], abi.encode(minRedeemAmount));
    }

    function assertConstructed(
        StakedMetadex03CLAMExtension stakedAM_,
        bool isRoot,
        address[4] memory accounts,
        uint256 minRedeemAmount
    ) internal view {
        assertEq(stakedAM_.owner(), accounts[0]);
        assertEq(stakedAM_.REGISTRY(), accounts[1]);
        assertEq(stakedAM_.surplusRecipient(), accounts[2]);
        assertEq(stakedAM_.ASSET_TYPE(), 2);
        assertEq(stakedAM_.name(), "Arcadia Staked Metadex03 CL Positions");
        assertEq(stakedAM_.symbol(), "aSMDEXCLP");
        assertEq(address(stakedAM_.REWARD_TOKEN()), contracts.rewardToken);
        assertEq(stakedAM_.getCLFactory(), contracts.clFactory);
        assertEq(stakedAM_.getNonfungiblePositionManager(), contracts.positionManager);
        assertEq(stakedAM_.getFactoryRegistry(), contracts.factoryRegistry);
        assertEq(stakedAM_.GAUGE_FACTORY(), contracts.gaugeFactory);
        assertEq(stakedAM_.LEAF_VOTER(), contracts.leafVoter);
        assertEq(stakedAM_.EMISSIONS_HANDLER(), contracts.handler);
        assertEq(stakedAM_.IS_ROOT(), isRoot);
        assertEq(stakedAM_.MIN_REDEEM_AMOUNT(), isRoot ? minRedeemAmount : 0);
    }

    /* //////////////////////////////////////////////////////////////
                                  TESTS
    ////////////////////////////////////////////////////////////// */

    /// forge-config: default.symbolic.max_depth = 100000
    function prove_constructor_RevertsAtItsFirstFailingCheckAndStoresTheContractsOfTheGaugeFactory(
        bool isRoot,
        address[4] memory accounts,
        uint256 minRedeemAmount,
        Revert[12] memory answers
    ) public {
        // Given: Any owner, registry, recipient and token of the emissions, and any answers.
        Expected memory expected = newExpected();
        address deployed = vm.computeCreateAddress(address(this), vm.getNonce(address(this)));
        expectConstructor(expected, isRoot, accounts, minRedeemAmount, answers, deployed);

        // When: Deploying the asset module.
        try new StakedMetadex03CLAMExtension(
            accounts[0], accounts[1], contracts.gaugeFactory, contracts.rewardToken, accounts[2]
        ) returns (
            StakedMetadex03CLAMExtension stakedAM_
        ) {
            // Then: It has the contracts of the gauge factory, as an asset module of ERC721 assets.
            assertExpected(expected, true, "");
            assertEq(address(stakedAM_), deployed);
            assertConstructed(stakedAM_, isRoot, accounts, minRedeemAmount);
        } catch (bytes memory result) {
            // And: Else it reverts at its first failing check.
            assertExpected(expected, false, result);
        }
    }

    function prove_constructor_RevertsForAnEmissionsHandlerThatIsNotValid(uint256 word) public {
        // Given: An emissions handler that returns no address, or reverts with data.
        setStakingContracts(contracts, false, 0);
        address handler = contracts.handler;
        bytes memory call_ = abi.encodeCall(IEmissionsHandler.RECEIPT_TOKEN, ());
        for (uint256 i; i < 3; ++i) {
            if (i == 0) vm.mockCall(handler, call_, "");
            if (i == 1) vm.mockCall(handler, call_, abi.encode(word, word));
            if (i == 2) vm.mockCallRevert(handler, call_, abi.encode(word));

            // When: Deploying the asset module.
            // Then: It reverts.
            try new StakedMetadex03CLAMExtension(
                address(this), registry, contracts.gaugeFactory, contracts.rewardToken, address(this)
            ) {
                assert(false);
            } catch (bytes memory result) {
                assertEq(result, abi.encodeWithSelector(Emissions.HandlerNotValid.selector));
            }
        }
    }

    function prove_addGauge_RevertsAtItsFirstFailingCheckAndStoresTheGaugeOfThePool(
        address caller,
        address owner,
        address[5] memory words,
        bool[2] memory isAllowed,
        Revert[7] memory answers
    ) public {
        // Given: Any owner, and any answer of the gauge factories, the pool and the registry.
        stakedAM = stakedAMOnLeaf;
        vm.store(address(stakedAM), ownerSlot, toWord(owner));
        Expected memory expected = newExpected();
        expectRevertWhen(expected, caller != owner, toError("UNAUTHORIZED"));
        address registry_ = contracts.factoryRegistry;
        bytes memory call_ = abi.encodeCall(IFactoryRegistry.gaugeToFactory, (words[0]));
        expectView(expected, registry_, call_, answers[0], abi.encode(words[1]));
        bytes memory invalid = abi.encodeWithSelector(StakedSlipstreamAM.GaugeNotValid.selector);
        expectRevertWhen(expected, words[1] != contracts.gaugeFactory, invalid);
        call_ = abi.encodeCall(IFactoryRegistry.gaugeToTarget, (words[0]));
        expectView(expected, registry_, call_, answers[1], abi.encode(pool));
        expectView(expected, pool, abi.encodeCall(IMetadex03CLPool.gauge, ()), answers[2], abi.encode(words[2]));
        expectRevertWhen(expected, words[2] != words[0], invalid);
        invalid = abi.encodeWithSelector(StakedSlipstreamAM.AssetNotAllowed.selector);
        expectView(expected, pool, abi.encodeCall(IMetadex03CLPool.token0, ()), answers[3], abi.encode(words[3]));
        call_ = abi.encodeCall(IRegistry.isAllowed, (words[3], 0));
        expectView(expected, registry, call_, answers[4], abi.encode(isAllowed[0]));
        expectRevertWhen(expected, !isAllowed[0], invalid);
        expectView(expected, pool, abi.encodeCall(IMetadex03CLPool.token1, ()), answers[5], abi.encode(words[4]));
        vm.assume(words[4] != words[3]);
        call_ = abi.encodeCall(IRegistry.isAllowed, (words[4], 0));
        expectView(expected, registry, call_, answers[6], abi.encode(isAllowed[1]));
        expectRevertWhen(expected, !isAllowed[1], invalid);

        // When: Any caller adds any gauge.
        vm.record();
        vm.prank(caller);
        (bool success, bytes memory result) =
            address(stakedAM).call(abi.encodeCall(StakedSlipstreamAM.addGauge, (words[0])));

        // Then: It reverts at its first failing check.
        assertExpected(expected, success, result);
        if (!success) return;

        // And: Else only the gauge of the pool is written.
        assertEq(stakedAM.poolToGauge(pool), words[0]);
        bytes32[] memory slots = new bytes32[](1);
        slots[0] = toSlot(uint160(pool), POOL_TO_GAUGE_SLOT);
        assertWritesOnly(address(stakedAM), slots);
    }
}
