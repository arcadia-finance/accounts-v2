/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { IEmissionsHandler } from "../../../../src/asset-modules/Metadex03/interfaces/IEmissionsHandler.sol";
import {
    ILeafMessageOrchestrator
} from "../../../../src/asset-modules/Metadex03/interfaces/ILeafMessageOrchestrator.sol";
import { ILeafVoter } from "../../../../src/asset-modules/Metadex03/interfaces/ILeafVoter.sol";
import {
    IMetadex03CLGaugeFactory
} from "../../../../src/asset-modules/Metadex03/interfaces/IMetadex03CLGaugeFactory.sol";
import { IMinter } from "../../../../src/asset-modules/Metadex03/interfaces/IMinter.sol";
import {
    INonfungiblePositionManager
} from "../../../../src/asset-modules/Slipstream/interfaces/INonfungiblePositionManager.sol";
import { IRootLocalAdapter } from "../../../../src/asset-modules/Metadex03/interfaces/IRootLocalAdapter.sol";
import {
    IRootMessageOrchestrator
} from "../../../../src/asset-modules/Metadex03/interfaces/IRootMessageOrchestrator.sol";
import { IVoter } from "../../../../src/asset-modules/Metadex03/interfaces/IVoter.sol";
import { Symbolic_Test } from "../../Symbolic.t.sol";

/**
 * @notice Common logic of the symbolic tests that deploy the contract "StakedMetadex03CLAM".
 */
abstract contract StakingContracts_Symbolic_Test is Symbolic_Test {
    /* //////////////////////////////////////////////////////////////
                                 STRUCTS
    ////////////////////////////////////////////////////////////// */

    struct StakingContracts {
        address clFactory;
        address factoryRegistry;
        address gaugeFactory;
        address handler;
        address leafVoter;
        address positionManager;
        address rewardToken;
    }

    /* //////////////////////////////////////////////////////////////
                              HELPER FUNCTIONS
    ////////////////////////////////////////////////////////////// */

    function getStakingContracts() internal pure returns (StakingContracts memory contracts) {
        contracts = StakingContracts({
            clFactory: address(0x9001),
            factoryRegistry: address(0x9002),
            gaugeFactory: address(0x9003),
            handler: address(0x9004),
            leafVoter: address(0x9005),
            positionManager: address(0x9006),
            rewardToken: address(0x9007)
        });
    }

    function setStakingContracts(StakingContracts memory contracts, bool isRoot, uint256 minRedeemAmount) internal {
        // Stages the answers the constructor of the asset module reads on a root or a leaf chain.
        address leafVoter = contracts.leafVoter;
        vm.mockCall(
            contracts.gaugeFactory,
            abi.encodeCall(IMetadex03CLGaugeFactory.nft, ()),
            abi.encode(contracts.positionManager)
        );
        vm.mockCall(
            contracts.gaugeFactory, abi.encodeCall(IMetadex03CLGaugeFactory.leafVoter, ()), abi.encode(leafVoter)
        );
        vm.mockCall(
            contracts.positionManager,
            abi.encodeCall(INonfungiblePositionManager.factory, ()),
            abi.encode(contracts.clFactory)
        );
        vm.mockCall(leafVoter, abi.encodeCall(ILeafVoter.EMISSIONS_HANDLER, ()), abi.encode(contracts.handler));
        vm.mockCall(leafVoter, abi.encodeCall(ILeafVoter.FACTORY_REGISTRY, ()), abi.encode(contracts.factoryRegistry));
        bytes memory call_ = abi.encodeCall(IEmissionsHandler.RECEIPT_TOKEN, ());
        if (!isRoot) {
            vm.mockCall(contracts.handler, call_, abi.encode(contracts.rewardToken));
            return;
        }
        vm.mockCallRevert(contracts.handler, call_, "");
        vm.mockCall(leafVoter, abi.encodeCall(ILeafVoter.ORCHESTRATOR, ()), abi.encode(leafVoter));
        vm.mockCall(leafVoter, abi.encodeCall(ILeafMessageOrchestrator.adapter, ()), abi.encode(leafVoter));
        vm.mockCall(leafVoter, abi.encodeCall(IRootLocalAdapter.ROOT_MESSAGE_ORCHESTRATOR, ()), abi.encode(leafVoter));
        vm.mockCall(leafVoter, abi.encodeCall(IRootMessageOrchestrator.VOTER, ()), abi.encode(leafVoter));
        vm.mockCall(leafVoter, abi.encodeCall(IVoter.MINTER, ()), abi.encode(leafVoter));
        vm.mockCall(leafVoter, abi.encodeCall(IMinter.TOKEN, ()), abi.encode(contracts.rewardToken));
        vm.mockCall(leafVoter, abi.encodeCall(ILeafVoter.MIN_REDEEM_AMOUNT, ()), abi.encode(minRedeemAmount));
    }
}
