/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { CallsMock } from "../../registries/CallsMock.sol";
import { ERC20PrimaryAM } from "../../../../src/asset-modules/ERC20-Primaries/ERC20PrimaryAM.sol";
import { IERC20 } from "../../../../src/interfaces/IERC20.sol";
import { IRegistry } from "../../../../src/asset-modules/interfaces/IRegistry.sol";
import { PrimaryAM } from "../../../../src/asset-modules/abstracts/AbstractPrimaryAM.sol";
import { PrimaryAM_Symbolic_Test } from "./PrimaryAM.symbolic.t.sol";
import { PrimaryAMMock } from "../../../utils/mocks/asset-modules/PrimaryAMMock.sol";
import { stdError } from "../../../../lib/forge-std/src/StdError.sol";

/**
 * @notice Symbolic tests for the contract "ERC20PrimaryAM".
 */
contract ERC20PrimaryAM_Symbolic_Test is PrimaryAM_Symbolic_Test {
    /* //////////////////////////////////////////////////////////////
                                  SETUP
    ////////////////////////////////////////////////////////////// */

    function setUp() public override {
        super.setUp();
        assetModule = new ERC20PrimaryAM(address(this), registry);
        primaryAM = new PrimaryAMMock(address(this), registry, 1);
    }

    /* //////////////////////////////////////////////////////////////
                                  TESTS
    ////////////////////////////////////////////////////////////// */

    function prove_constructor_SetsTheOwnerTheRegistryAndTheAssetTypeOfAnERC20(address owner, address registry_)
        public
    {
        // Given: Any owner and registry.
        // When: Deploying the asset module.
        ERC20PrimaryAM deployed;
        try new ERC20PrimaryAM(owner, registry_) returns (ERC20PrimaryAM erc20PrimaryAM) {
            deployed = erc20PrimaryAM;
        } catch { }

        // Then: It has them, with asset type 1.
        assertTrue(address(deployed) != address(0));
        assertEq(deployed.owner(), owner);
        assertEq(deployed.REGISTRY(), registry_);
        assertEq(deployed.ASSET_TYPE(), 1);
    }

    function prove_addAsset_RevertsAtItsFirstFailingCheckAndElseStoresTheAsset(
        AddState memory state,
        bytes32 decimalsReason,
        bool decimalsRevert
    ) public {
        // Given: Any caller and owner, any answers of the registry, and a token with 18 decimals or that reverts.
        setAddState(state);
        bytes memory call_ = abi.encodeCall(IERC20.decimals, ());
        if (decimalsRevert) vm.mockCallRevert(ASSET, call_, abi.encode(decimalsReason));
        else vm.mockCall(ASSET, call_, abi.encode(18));

        // When: The caller adds the asset.
        vm.prank(state.caller);
        (bool success, bytes memory result) =
            address(assetModule).call(abi.encodeCall(ERC20PrimaryAM.addAsset, (ASSET, state.oracleSequence)));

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
        } else if (decimalsRevert) {
            (passes, reason) = (false, abi.encode(decimalsReason));
        }
        assertEq(success, passes);
        if (!success) assertEq(keccak256(result), keccak256(reason));

        // And: Else the registry gets the asset, and its flag, unit and sequence are stored. Nothing else is written.
        assertAdded(state, success, 1e18);
    }

    function prove_addAsset_StoresTheUnitOfUpToEighteenDecimals(uint256 decimalsWord, bytes32 oracleSequence) public {
        // Given: A working sequence, an asset the registry accepts, and a token with up to 18 decimals.
        vm.assume(decimalsWord <= 18);
        uint256 decimals;
        uint256 assetUnit = 1;
        for (; decimals < decimalsWord; ++decimals) {
            assetUnit *= 10;
        }
        vm.mockCall(ASSET, abi.encodeCall(IERC20.decimals, ()), abi.encode(decimals));
        vm.mockCall(registry, abi.encodeCall(IRegistry.checkOracleSequence, (oracleSequence)), abi.encode(true));
        calls.addAnswer(CallsMock.Answer({ word0: 0, word1: 0, reverts: false }));

        // When: The owner adds the asset.
        ERC20PrimaryAM(address(assetModule)).addAsset(ASSET, oracleSequence);

        // Then: The unit is one token.
        assertEq(uint256(vm.load(address(assetModule), informationSlot(ASSET))), assetUnit);
    }

    function prove_addAsset_RevertsForMoreThanEighteenDecimals(uint256 decimalsWord, bytes32 oracleSequence) public {
        // Given: A working sequence, an asset the registry accepts, and a token with more than 18 decimals.
        vm.assume(decimalsWord > 18);
        uint256 decimals = 19;
        while (decimals < 78 && decimals < decimalsWord) ++decimals;
        vm.mockCall(ASSET, abi.encodeCall(IERC20.decimals, ()), abi.encode(decimals < 78 ? decimals : decimalsWord));
        vm.mockCall(registry, abi.encodeCall(IRegistry.checkOracleSequence, (oracleSequence)), abi.encode(true));
        calls.addAnswer(CallsMock.Answer({ word0: 0, word1: 0, reverts: false }));

        // When: The owner adds the asset.
        (bool success, bytes memory result) =
            address(assetModule).call(abi.encodeCall(ERC20PrimaryAM.addAsset, (ASSET, oracleSequence)));

        // Then: It reverts, with a panic when the unit exceeds a word.
        assertFalse(success);
        assertEq(
            result,
            decimalsWord > 77 ? stdError.arithmeticError : abi.encodeWithSelector(ERC20PrimaryAM.Max18Decimals.selector)
        );
    }
}
