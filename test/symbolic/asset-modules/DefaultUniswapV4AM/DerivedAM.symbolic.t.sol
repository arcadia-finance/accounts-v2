/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { AssetModuleCallsMock } from "../../registries/AssetModuleCallsMock.sol";
import { AssetModule_Symbolic_Test } from "../ERC20PrimaryAM/AssetModule.symbolic.t.sol";
import { CallsMock } from "../../registries/CallsMock.sol";
import { DerivedAM } from "../../../../src/asset-modules/abstracts/AbstractDerivedAM.sol";
import { DerivedAMHarness } from "../DerivedAMHarness.sol";

/**
 * @notice Common logic and symbolic tests of the derived asset modules.
 */
// forge-lint: disable-next-item(unsafe-typecast)
abstract contract DerivedAM_Symbolic_Test is AssetModule_Symbolic_Test {
    /* //////////////////////////////////////////////////////////////
                                CONSTANTS
    ////////////////////////////////////////////////////////////// */

    uint256 internal constant LAST_EXPOSURE_ASSET_TO_UNDERLYING_ASSET_SLOT = 4;
    uint256 internal constant LAST_EXPOSURES_ASSET_SLOT = 3;

    /* //////////////////////////////////////////////////////////////
                                 STRUCTS
    ////////////////////////////////////////////////////////////// */

    struct ExposureState {
        uint256 exposuresWord;
        uint256 riskParamsWord;
        CallsMock.Answer answer;
        address caller;
        address creditor;
        address asset;
        uint256 assetId;
    }

    /* //////////////////////////////////////////////////////////////
                             TEST CONTRACTS
    ////////////////////////////////////////////////////////////// */

    DerivedAM internal assetModuleWithAnswers;
    DerivedAMHarness internal derivedAM;
    address internal registry;
    address internal underlyingAssets;

    /* //////////////////////////////////////////////////////////////
                                  SETUP
    ////////////////////////////////////////////////////////////// */

    function setUp() public virtual override {
        super.setUp();
        registry = address(new AssetModuleCallsMock(address(calls)));
        underlyingAssets = address(new AssetModuleCallsMock(address(calls)));
        derivedAM = new DerivedAMHarness(address(this), registry, 2, underlyingAssets, true);
    }

    /* //////////////////////////////////////////////////////////////
                              HELPER FUNCTIONS
    ////////////////////////////////////////////////////////////// */

    function getAssetKey(address asset, uint256 assetId) internal pure returns (bytes32 assetKey) {
        assetKey = bytes32(assetId << 160 | uint160(asset));
    }

    function exposuresSlot(address creditor, bytes32 assetKey) internal pure returns (bytes32 slot) {
        slot = keccak256(abi.encode(assetKey, keccak256(abi.encode(creditor, LAST_EXPOSURES_ASSET_SLOT))));
    }

    function riskParamsSlot(address creditor) internal pure returns (bytes32 slot) {
        slot = keccak256(abi.encode(creditor, RISK_PARAMS_SLOT));
    }

    function underlyingSlot(address creditor, bytes32 assetKey, uint256 index) internal pure returns (bytes32 slot) {
        slot = keccak256(abi.encode(creditor, LAST_EXPOSURE_ASSET_TO_UNDERLYING_ASSET_SLOT));
        slot = keccak256(abi.encode(index, keccak256(abi.encode(assetKey, slot))));
    }

    function setExposureState(ExposureState memory state, address target) internal {
        // Stages any words of an asset, and one answer for each of the two asset modules.
        bytes32 slot = exposuresSlot(state.creditor, getAssetKey(state.asset, state.assetId));
        vm.store(target, slot, bytes32(state.exposuresWord));
        vm.store(address(derivedAM), slot, bytes32(state.exposuresWord));
        slot = riskParamsSlot(state.creditor);
        vm.store(target, slot, bytes32(state.riskParamsWord));
        vm.store(address(derivedAM), slot, bytes32(state.riskParamsWord));
        calls.addAnswer(state.answer);
        calls.addAnswer(state.answer);
    }

    function assertActsAsDerivedAM(ExposureState memory state, address target, bytes memory call_)
        internal
        returns (bool success)
    {
        success = assertActsAsDerivedAM(state, target, call_, call_);
    }

    function assertActsAsDerivedAM(
        ExposureState memory state,
        address target,
        bytes memory call_,
        bytes memory callDerivedAM
    ) internal returns (bool success) {
        bytes memory result;
        vm.prank(state.caller);
        (success, result) = target.call(call_);
        vm.prank(state.caller);
        (bool successDerivedAM, bytes memory resultDerivedAM) = address(derivedAM).call(callDerivedAM);

        assertEq(success, successDerivedAM);
        assertEq(keccak256(result), keccak256(resultDerivedAM));
        assertSameExposures(state, target);

        uint256 length = calls.callsLength();
        assertTrue(length == 0 || length == 2);
        if (length == 0) return success;
        (bytes32 dataHash, address callee) = calls.calls(0);
        (bytes32 dataHashDerivedAM, address calleeDerivedAM) = calls.calls(1);
        assertEq(dataHash, dataHashDerivedAM);
        assertEq(callee, calleeDerivedAM);
    }

    function assertAnswersAs(bytes memory call_, bytes memory expectedCall) internal view {
        (bool passes, bytes memory expected) = address(this).staticcall(expectedCall);
        (bool success, bytes memory result) = address(assetModule).staticcall(call_);
        assertEq(success, passes);
        assertEq(keccak256(result), keccak256(expected));
    }

    function assertSameExposures(ExposureState memory state, address target) internal view {
        bytes32 slot = exposuresSlot(state.creditor, getAssetKey(state.asset, state.assetId));
        assertEq(vm.load(target, slot), vm.load(address(derivedAM), slot));
        slot = riskParamsSlot(state.creditor);
        assertEq(vm.load(target, slot), vm.load(address(derivedAM), slot));
    }

    /* //////////////////////////////////////////////////////////////
                                  TESTS
    ////////////////////////////////////////////////////////////// */

    function prove_riskParams_lastExposuresAsset_ActAsDerivedAM(ExposureState memory state) public {
        // Given: Any words of an asset.
        setExposureState(state, address(assetModule));

        // When: Reading them from the asset module and from DerivedAM.
        // Then: The results are the same.
        assertActsAsDerivedAM(state, address(assetModule), abi.encodeCall(derivedAM.riskParams, (state.creditor)));
        assertActsAsDerivedAM(
            state,
            address(assetModule),
            abi.encodeCall(derivedAM.lastExposuresAsset, (state.creditor, getAssetKey(state.asset, state.assetId)))
        );
    }

    function prove_lastExposureAssetToUnderlyingAsset_ReadsTheWordOfTheIndex(
        address creditor,
        bytes32 assetKey,
        uint256 index,
        uint256 exposure
    ) public {
        // Given: Any word of an underlying asset.
        vm.store(address(assetModule), underlyingSlot(creditor, assetKey, index), bytes32(exposure));

        // When: Reading it.
        // Then: It is the last exposure to that underlying asset.
        assertEq(
            DerivedAM(address(assetModule)).lastExposureAssetToUnderlyingAsset(creditor, assetKey, index), exposure
        );
    }

    function prove_setRiskParameters_ActsAsDerivedAM(ExposureState memory state, uint112 maxExposure, uint16 riskFactor)
        public
    {
        // Given: Any words of the creditor.
        setExposureState(state, address(assetModule));

        // When: The caller sets the risk parameters in the asset module and in DerivedAM.
        // Then: The results and the stored words are the same.
        assertActsAsDerivedAM(
            state,
            address(assetModule),
            abi.encodeCall(DerivedAM.setRiskParameters, (state.creditor, maxExposure, riskFactor))
        );
    }
}
