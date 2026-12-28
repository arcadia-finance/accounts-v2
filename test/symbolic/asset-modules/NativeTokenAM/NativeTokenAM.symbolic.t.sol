/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { CallsMock } from "../../registries/CallsMock.sol";
import { IRegistry } from "../../../../src/asset-modules/interfaces/IRegistry.sol";
import { NativeTokenAM } from "../../../../src/asset-modules/native-token/NativeTokenAM.sol";
import { PrimaryAM } from "../../../../src/asset-modules/abstracts/AbstractPrimaryAM.sol";
import { PrimaryAM_Symbolic_Test } from "../ERC20PrimaryAM/PrimaryAM.symbolic.t.sol";
import { PrimaryAMMock } from "../../../utils/mocks/asset-modules/PrimaryAMMock.sol";

/**
 * @notice Symbolic tests for the contract "NativeTokenAM".
 */
contract NativeTokenAM_Symbolic_Test is PrimaryAM_Symbolic_Test {
    /* //////////////////////////////////////////////////////////////
                                  SETUP
    ////////////////////////////////////////////////////////////// */

    function setUp() public override {
        super.setUp();
        assetModule = new NativeTokenAM(address(this), registry, 18);
        primaryAM = new PrimaryAMMock(address(this), registry, 4);
    }

    /* //////////////////////////////////////////////////////////////
                                  TESTS
    ////////////////////////////////////////////////////////////// */

    function prove_constructor_SetsTheUnitOfAtMostEighteenDecimals(
        address owner,
        address registry_,
        uint256 decimalsWord
    ) public {
        // Given: Any owner, registry and number of decimals.
        uint256 decimals;
        uint256 assetUnit = 1;
        for (; decimals < 19 && decimals < decimalsWord; ++decimals) {
            assetUnit *= 10;
        }

        // When: Deploying the asset module.
        NativeTokenAM deployed;
        bytes memory result;
        try new NativeTokenAM(owner, registry_, decimals < 19 ? decimals : decimalsWord) returns (
            NativeTokenAM nativeTokenAM
        ) {
            deployed = nativeTokenAM;
        } catch (bytes memory reason) {
            result = reason;
        }

        // Then: It reverts for more than 18 decimals.
        assertEq(address(deployed) != address(0), decimalsWord <= 18);
        if (decimalsWord > 18) {
            assertEq(result, abi.encodeWithSelector(NativeTokenAM.Max18Decimals.selector));
            return;
        }

        // And: Else it has the owner, the registry, asset type 4 and the unit.
        assertEq(deployed.owner(), owner);
        assertEq(deployed.REGISTRY(), registry_);
        assertEq(deployed.ASSET_TYPE(), 4);
        assertEq(deployed.ASSET_UNIT(), assetUnit);
    }

    function prove_addAsset_RevertsAtItsFirstFailingCheckAndElseStoresTheAsset(AddState memory state) public {
        // Given: Any caller and owner, and any answers of the registry.
        setAddState(state);

        // When: The caller adds the asset.
        vm.prank(state.caller);
        (bool success, bytes memory result) =
            address(assetModule).call(abi.encodeCall(NativeTokenAM.addAsset, (ASSET, state.oracleSequence)));

        // Then: It reverts at its first failing check.
        bool passes = true;
        bytes memory reason;
        if (state.caller != state.owner) {
            (passes, reason) = (false, toError("UNAUTHORIZED"));
        } else if (state.sequenceReverts) {
            (passes, reason) = (false, abi.encode(state.sequenceReason));
        } else if (!state.sequenceWorks) {
            (passes, reason) = (false, abi.encodeWithSelector(PrimaryAM.BadOracleSequence.selector));
        } else if (state.addReverts) {
            (passes, reason) = (false, abi.encode(state.addReason, 0));
        }
        assertEq(success, passes);
        if (!success) assertEq(keccak256(result), keccak256(reason));

        // And: Else the registry gets the asset, and its flag, unit and sequence are stored. Nothing else is written.
        assertAdded(state, success, 1e18);
    }

    function prove_addAsset_StoresTheUnitOfTheModule(uint256 decimalsWord, bytes32 oracleSequence) public {
        // Given: A module with up to 18 decimals, a working sequence, and an asset the registry accepts.
        vm.assume(decimalsWord <= 18);
        uint256 decimals;
        while (decimals < decimalsWord) ++decimals;
        NativeTokenAM nativeTokenAM;
        try new NativeTokenAM(address(this), registry, decimals) returns (NativeTokenAM nativeTokenAM_) {
            nativeTokenAM = nativeTokenAM_;
        } catch { }
        vm.mockCall(registry, abi.encodeCall(IRegistry.checkOracleSequence, (oracleSequence)), abi.encode(true));
        calls.addAnswer(CallsMock.Answer({ word0: 0, word1: 0, reverts: false }));

        // When: The owner adds the asset.
        nativeTokenAM.addAsset(ASSET, oracleSequence);

        // Then: The unit is the one of the module.
        assertEq(uint256(vm.load(address(nativeTokenAM), informationSlot(ASSET))), nativeTokenAM.ASSET_UNIT());
    }
}
