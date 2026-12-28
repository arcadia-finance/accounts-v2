/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { DerivedAM } from "../../../../src/asset-modules/abstracts/AbstractDerivedAM.sol";
import { DerivedAM_Symbolic_Test } from "./DerivedAM.symbolic.t.sol";

/**
 * @notice Symbolic tests of the asset modules that process deposits and withdrawals as DerivedAM does.
 */
abstract contract ProcessAsDerivedAM_Symbolic_Test is DerivedAM_Symbolic_Test {
    /* //////////////////////////////////////////////////////////////
                                  TESTS
    ////////////////////////////////////////////////////////////// */

    function prove_processDirectDeposit_ActsAsDerivedAM(ExposureState memory state, uint256 amount) public {
        // Given: Any words of an asset.
        setExposureState(state, address(assetModuleWithAnswers));

        // When: The caller processes a direct deposit in the asset module and in DerivedAM.
        // Then: The results and the stored words are the same.
        assertActsAsDerivedAM(
            state,
            address(assetModuleWithAnswers),
            abi.encodeCall(DerivedAM.processDirectDeposit, (state.creditor, state.asset, state.assetId, amount))
        );
    }

    function prove_processIndirectDeposit_ActsAsDerivedAM(
        ExposureState memory state,
        uint256 exposureUpperAssetToAsset,
        int256 deltaExposureUpperAssetToAsset
    ) public {
        // Given: Any words of an asset.
        setExposureState(state, address(assetModuleWithAnswers));

        // When: The caller processes an indirect deposit in the asset module and in DerivedAM.
        // Then: The results and the stored words are the same.
        assertActsAsDerivedAM(
            state,
            address(assetModuleWithAnswers),
            abi.encodeCall(
                DerivedAM.processIndirectDeposit,
                (state.creditor, state.asset, state.assetId, exposureUpperAssetToAsset, deltaExposureUpperAssetToAsset)
            )
        );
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
}
