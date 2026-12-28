/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { AssetModuleCallsMock } from "../../registries/AssetModuleCallsMock.sol";
import { AssetModule_Symbolic_Test } from "./AssetModule.symbolic.t.sol";
import { CallsMock } from "../../registries/CallsMock.sol";
import { IRegistry } from "../../../../src/asset-modules/interfaces/IRegistry.sol";
import { PrimaryAM } from "../../../../src/asset-modules/abstracts/AbstractPrimaryAM.sol";
import { PrimaryAMMock } from "../../../utils/mocks/asset-modules/PrimaryAMMock.sol";

/**
 * @notice Common logic and symbolic tests of the primary asset modules for assets without an id.
 */
// forge-lint: disable-next-item(unsafe-typecast)
abstract contract PrimaryAM_Symbolic_Test is AssetModule_Symbolic_Test {
    /* //////////////////////////////////////////////////////////////
                                CONSTANTS
    ////////////////////////////////////////////////////////////// */

    address internal constant ASSET = address(0xA55E7);
    uint256 internal constant ASSET_TO_INFORMATION_SLOT = 3;

    /* //////////////////////////////////////////////////////////////
                                 STRUCTS
    ////////////////////////////////////////////////////////////// */

    struct AssetState {
        uint256 unitWord;
        bytes32 riskParamsWord;
        bytes32 oracleSequence;
        address caller;
        address owner;
        address creditor;
        address asset;
        uint256 assetId;
    }

    struct RateAnswer {
        uint256 rate;
        bool reverts;
    }

    struct AddState {
        bytes32 oracleSequence;
        bytes32 sequenceReason;
        bytes32 addReason;
        uint256 flagWord;
        uint256 unitWord;
        bytes32 otherWord;
        bytes32 otherSlot;
        address caller;
        address owner;
        bool sequenceReverts;
        bool sequenceWorks;
        bool addReverts;
    }

    /* //////////////////////////////////////////////////////////////
                             TEST CONTRACTS
    ////////////////////////////////////////////////////////////// */

    PrimaryAMMock internal primaryAM;
    address internal registry;

    /* //////////////////////////////////////////////////////////////
                                  SETUP
    ////////////////////////////////////////////////////////////// */

    function setUp() public virtual override {
        super.setUp();
        registry = address(new AssetModuleCallsMock(address(calls)));
    }

    /* //////////////////////////////////////////////////////////////
                              HELPER FUNCTIONS
    ////////////////////////////////////////////////////////////// */

    function informationSlot(address asset) internal pure returns (bytes32 slot) {
        slot = keccak256(abi.encode(asset, ASSET_TO_INFORMATION_SLOT));
    }

    function riskParamsSlot(address creditor, address asset) internal pure returns (bytes32 slot) {
        slot = keccak256(abi.encode(asset, keccak256(abi.encode(creditor, RISK_PARAMS_SLOT))));
    }

    function setAssetState(AssetState memory state) internal {
        // Stages any owner and any words of an asset, in the asset module and in PrimaryAM.
        address target = address(assetModule);
        bytes32 slot = informationSlot(state.asset);
        for (uint256 i; i < 2; ++i) {
            vm.store(target, OWNER_SLOT, toWord(state.owner));
            vm.store(target, riskParamsSlot(state.creditor, state.asset), state.riskParamsWord);
            vm.store(target, slot, bytes32(state.unitWord));
            vm.store(target, addToSlot(slot, 1), state.oracleSequence);
            target = address(primaryAM);
        }
    }

    function setRateAnswer(AssetState memory state, RateAnswer memory answer) internal {
        // Stages any answer of the registry for the rate of the sequence.
        bytes memory call_ = abi.encodeCall(IRegistry.getRateInUsd, (state.oracleSequence));
        if (answer.reverts) vm.mockCallRevert(registry, call_, abi.encode(answer.rate));
        else vm.mockCall(registry, call_, abi.encode(answer.rate));
    }

    function setAddState(AddState memory state) internal {
        // Stages any owner, any words of the asset and any answers of the registry.
        bytes32 slot = informationSlot(ASSET);
        vm.assume(state.otherSlot != slot && state.otherSlot != addToSlot(slot, 1));
        vm.assume(state.otherSlot != inAssetModuleSlot(ASSET) && state.otherSlot != OWNER_SLOT);
        vm.store(address(assetModule), state.otherSlot, state.otherWord);
        vm.store(address(assetModule), OWNER_SLOT, toWord(state.owner));
        vm.store(address(assetModule), inAssetModuleSlot(ASSET), bytes32(state.flagWord));
        vm.store(address(assetModule), slot, bytes32(state.unitWord));
        bytes memory call_ = abi.encodeCall(IRegistry.checkOracleSequence, (state.oracleSequence));
        if (state.sequenceReverts) vm.mockCallRevert(registry, call_, abi.encode(state.sequenceReason));
        else vm.mockCall(registry, call_, abi.encode(state.sequenceWorks));
        calls.addAnswer(CallsMock.Answer({ word0: uint256(state.addReason), word1: 0, reverts: state.addReverts }));
    }

    function assertAdded(AddState memory state, bool success, uint256 assetUnit) internal view {
        bytes32 slot = informationSlot(ASSET);
        assertEq(assetModule.inAssetModule(ASSET), success || state.flagWord % 2 ** 8 != 0);
        assertEq(uint256(vm.load(address(assetModule), slot)) % 2 ** 64, success ? assetUnit : state.unitWord % 2 ** 64);
        assertEq(vm.load(address(assetModule), addToSlot(slot, 1)), success ? state.oracleSequence : bytes32(0));
        assertEq(vm.load(address(assetModule), OWNER_SLOT), toWord(state.owner));
        assertEq(vm.load(address(assetModule), state.otherSlot), state.otherWord);
        assertEq(calls.callsLength(), success ? 1 : 0);
        if (!success) return;
        (bytes32 dataHash, address callee) = calls.calls(0);
        assertEq(dataHash, keccak256(abi.encodeCall(IRegistry.addAsset, (uint96(assetModule.ASSET_TYPE()), ASSET))));
        assertEq(callee, registry);
    }

    function assertActsAsPrimaryAMOnIdZero(AssetState memory state, bytes memory call_, bytes memory callIdZero)
        internal
    {
        vm.prank(state.caller);
        (bool success, bytes memory result) = address(assetModule).call(call_);
        vm.prank(state.caller);
        (bool successIdZero, bytes memory resultIdZero) = address(primaryAM).call(callIdZero);

        assertEq(success, successIdZero);
        assertEq(keccak256(result), keccak256(resultIdZero));
        bytes32 slot = informationSlot(state.asset);
        assertEq(vm.load(address(assetModule), slot), vm.load(address(primaryAM), slot));
        slot = addToSlot(slot, 1);
        assertEq(vm.load(address(assetModule), slot), vm.load(address(primaryAM), slot));
        slot = riskParamsSlot(state.creditor, state.asset);
        assertEq(vm.load(address(assetModule), slot), vm.load(address(primaryAM), slot));
    }

    /* //////////////////////////////////////////////////////////////
                                  TESTS
    ////////////////////////////////////////////////////////////// */

    function prove_isAllowed_ReturnsTheFlagOfTheAssetForAnyId(address asset, uint256 assetId, uint256 flagWord) public {
        // Given: Any word in the slot of the asset.
        vm.store(address(assetModule), inAssetModuleSlot(asset), bytes32(flagWord));

        // When: Asking if the asset is allowed.
        bool allowed = assetModule.isAllowed(asset, assetId);

        // Then: It is, only with its flag.
        assertEq(allowed, flagWord % 2 ** 8 != 0);
    }

    function prove_riskParams_assetToInformation_ReadThePackedWords(AssetState memory state) public {
        // Given: Any words of an asset.
        setAssetState(state);
        bytes32 assetKey = toWord(state.asset);
        uint256 riskParamsWord = uint256(state.riskParamsWord);

        // When: Reading them.
        (uint112 lastExposureAsset, uint112 maxExposure, uint16 collateralFactor, uint16 liquidationFactor) =
            PrimaryAM(address(assetModule)).riskParams(state.creditor, assetKey);
        (uint64 assetUnit, bytes32 oracleSequence) = PrimaryAM(address(assetModule)).assetToInformation(assetKey);

        // Then: Every field is its own part of the word.
        assertEq(lastExposureAsset, riskParamsWord % 2 ** 112);
        assertEq(maxExposure, (riskParamsWord >> 112) % 2 ** 112);
        assertEq(collateralFactor, (riskParamsWord >> 224) % 2 ** 16);
        assertEq(liquidationFactor, riskParamsWord >> 240);
        assertEq(assetUnit, state.unitWord % 2 ** 64);
        assertEq(oracleSequence, state.oracleSequence);
    }

    function prove_setOracles_ActsAsPrimaryAMOnIdZero(
        AssetState memory state,
        bytes32 newOracles,
        bool oldWorks,
        bool newWorks
    ) public {
        // Given: Any words of an asset, and any answers of the registry for both sequences.
        setAssetState(state);
        vm.mockCall(registry, abi.encodeCall(IRegistry.checkOracleSequence, (newOracles)), abi.encode(newWorks));
        vm.mockCall(
            registry, abi.encodeCall(IRegistry.checkOracleSequence, (state.oracleSequence)), abi.encode(oldWorks)
        );

        // When: Calling it with any id, and with id zero in PrimaryAM.
        // Then: The results and the stored words are the same.
        assertActsAsPrimaryAMOnIdZero(
            state,
            abi.encodeCall(PrimaryAM.setOracles, (state.asset, state.assetId, newOracles)),
            abi.encodeCall(PrimaryAM.setOracles, (state.asset, 0, newOracles))
        );
    }

    function prove_getValue_ActsAsPrimaryAMOnIdZero(AssetState memory state, RateAnswer memory answer, uint256 amount)
        public
    {
        // Given: Any words of an asset, and any answer of the registry for its rate.
        setAssetState(state);
        setRateAnswer(state, answer);

        // When: Calling it with any id, and with id zero in PrimaryAM.
        // Then: The results and the stored words are the same.
        assertActsAsPrimaryAMOnIdZero(
            state,
            abi.encodeCall(PrimaryAM.getValue, (state.creditor, state.asset, state.assetId, amount)),
            abi.encodeCall(PrimaryAM.getValue, (state.creditor, state.asset, 0, amount))
        );
    }

    function prove_getRiskFactors_ActsAsPrimaryAMOnIdZero(AssetState memory state) public {
        // Given: Any words of an asset.
        setAssetState(state);

        // When: Calling it with any id, and with id zero in PrimaryAM.
        // Then: The results and the stored words are the same.
        assertActsAsPrimaryAMOnIdZero(
            state,
            abi.encodeCall(PrimaryAM.getRiskFactors, (state.creditor, state.asset, state.assetId)),
            abi.encodeCall(PrimaryAM.getRiskFactors, (state.creditor, state.asset, 0))
        );
    }

    function prove_setRiskParameters_ActsAsPrimaryAMOnIdZero(
        AssetState memory state,
        uint112 maxExposure,
        uint16 collateralFactor,
        uint16 liquidationFactor
    ) public {
        // Given: Any words of an asset.
        setAssetState(state);

        // When: Calling it with any id, and with id zero in PrimaryAM.
        // Then: The results and the stored words are the same.
        assertActsAsPrimaryAMOnIdZero(
            state,
            abi.encodeCall(
                PrimaryAM.setRiskParameters,
                (state.creditor, state.asset, state.assetId, maxExposure, collateralFactor, liquidationFactor)
            ),
            abi.encodeCall(
                PrimaryAM.setRiskParameters,
                (state.creditor, state.asset, 0, maxExposure, collateralFactor, liquidationFactor)
            )
        );
    }

    function prove_processDirectDeposit_ActsAsPrimaryAMOnIdZero(AssetState memory state, uint256 amount) public {
        // Given: Any words of an asset.
        setAssetState(state);

        // When: Calling it with any id, and with id zero in PrimaryAM.
        // Then: The results and the stored words are the same.
        assertActsAsPrimaryAMOnIdZero(
            state,
            abi.encodeCall(PrimaryAM.processDirectDeposit, (state.creditor, state.asset, state.assetId, amount)),
            abi.encodeCall(PrimaryAM.processDirectDeposit, (state.creditor, state.asset, 0, amount))
        );
    }

    function prove_processIndirectDeposit_ActsAsPrimaryAMOnIdZero(
        AssetState memory state,
        RateAnswer memory answer,
        uint256 exposureUpperAssetToAsset,
        int256 deltaExposureUpperAssetToAsset
    ) public {
        // Given: Any words of an asset, and any answer of the registry for its rate.
        setAssetState(state);
        setRateAnswer(state, answer);

        // When: Calling it with any id, and with id zero in PrimaryAM.
        // Then: The results and the stored words are the same.
        assertActsAsPrimaryAMOnIdZero(
            state,
            abi.encodeCall(
                PrimaryAM.processIndirectDeposit,
                (state.creditor, state.asset, state.assetId, exposureUpperAssetToAsset, deltaExposureUpperAssetToAsset)
            ),
            abi.encodeCall(
                PrimaryAM.processIndirectDeposit,
                (state.creditor, state.asset, 0, exposureUpperAssetToAsset, deltaExposureUpperAssetToAsset)
            )
        );
    }

    function prove_processDirectWithdrawal_ActsAsPrimaryAMOnIdZero(AssetState memory state, uint256 amount) public {
        // Given: Any words of an asset.
        setAssetState(state);

        // When: Calling it with any id, and with id zero in PrimaryAM.
        // Then: The results and the stored words are the same.
        assertActsAsPrimaryAMOnIdZero(
            state,
            abi.encodeCall(PrimaryAM.processDirectWithdrawal, (state.creditor, state.asset, state.assetId, amount)),
            abi.encodeCall(PrimaryAM.processDirectWithdrawal, (state.creditor, state.asset, 0, amount))
        );
    }

    function prove_processIndirectWithdrawal_ActsAsPrimaryAMOnIdZero(
        AssetState memory state,
        RateAnswer memory answer,
        uint256 exposureUpperAssetToAsset,
        int256 deltaExposureUpperAssetToAsset
    ) public {
        // Given: Any words of an asset, and any answer of the registry for its rate.
        setAssetState(state);
        setRateAnswer(state, answer);

        // When: Calling it with any id, and with id zero in PrimaryAM.
        // Then: The results and the stored words are the same.
        assertActsAsPrimaryAMOnIdZero(
            state,
            abi.encodeCall(
                PrimaryAM.processIndirectWithdrawal,
                (state.creditor, state.asset, state.assetId, exposureUpperAssetToAsset, deltaExposureUpperAssetToAsset)
            ),
            abi.encodeCall(
                PrimaryAM.processIndirectWithdrawal,
                (state.creditor, state.asset, 0, exposureUpperAssetToAsset, deltaExposureUpperAssetToAsset)
            )
        );
    }
}
