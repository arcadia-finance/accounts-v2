/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { AssetModuleMock } from "../../utils/mocks/asset-modules/AssetModuleMock.sol";
import { Symbolic_Test } from "../Symbolic.t.sol";

/**
 * @notice Symbolic tests for the abstract contract "AssetModule".
 */
contract AbstractAM_Symbolic_Test is Symbolic_Test {
    /* //////////////////////////////////////////////////////////////
                                CONSTANTS
    ////////////////////////////////////////////////////////////// */

    uint256 internal constant IN_ASSET_MODULE_SLOT = 1;

    /* //////////////////////////////////////////////////////////////
                             TEST CONTRACTS
    ////////////////////////////////////////////////////////////// */

    AssetModuleMock internal assetModule;

    /* //////////////////////////////////////////////////////////////
                                  SETUP
    ////////////////////////////////////////////////////////////// */

    function setUp() public {
        assetModule = new AssetModuleMock(address(this), address(this), 1);
    }

    /* //////////////////////////////////////////////////////////////
                                  TESTS
    ////////////////////////////////////////////////////////////// */

    function prove_constructor_SetsTheOwnerTheRegistryAndTheAssetType(
        address owner,
        address registry,
        uint256 assetType
    ) public {
        // Given: Any owner, registry and asset type.
        // When: Deploying the asset module.
        AssetModuleMock deployed = new AssetModuleMock(owner, registry, assetType);

        // Then: It has them.
        assertEq(deployed.owner(), owner);
        assertEq(deployed.REGISTRY(), registry);
        assertEq(deployed.ASSET_TYPE(), assetType);
    }

    function prove_inAssetModule_ReadsItsFlag(address asset, uint256 word) public {
        // Given: Any word of an asset.
        vm.store(address(assetModule), keccak256(abi.encode(asset, IN_ASSET_MODULE_SLOT)), bytes32(word));

        // When: Reading its flag.
        bool inAssetModule = assetModule.inAssetModule(asset);

        // Then: It is the lowest byte.
        assertEq(inAssetModule, word % 256 != 0);
    }

    function prove_getKeyFromAsset_IsTheAddressAndTheIdModuloTwoPow96(address asset, uint256 assetId) public view {
        // Given: Any asset and id.
        // When: Getting its key.
        bytes32 key = assetModule.getKeyFromAsset(asset, assetId);

        // Then: The address has the lowest 160 bits, and the id modulo 2 ** 96 the others.
        assertEq(uint256(key) % 2 ** 160, uint160(asset));
        assertEq(uint256(key) >> 160, assetId % 2 ** 96);
    }

    function prove_getAssetFromKey_ReadsTheAddressAndTheIdOfAnyWord(bytes32 key) public view {
        // Given: Any word.
        // When: Getting its asset.
        (address asset, uint256 assetId) = assetModule.getAssetFromKey(key);

        // Then: Both are read from their own bits.
        assertEq(uint160(asset), uint256(key) % 2 ** 160);
        assertEq(assetId, uint256(key) >> 160);
    }

    function prove_getAssetFromKey_getKeyFromAsset_AreInverseForIdsBelowTwoPow96(
        address asset,
        uint96 assetId,
        bytes32 key
    ) public view {
        // Given: Any asset with an id below 2 ** 96, and any key.
        // When: Going to its key and back, and the other way around.
        (address returnedAsset, uint256 returnedAssetId) =
            assetModule.getAssetFromKey(assetModule.getKeyFromAsset(asset, assetId));
        (address assetOfKey, uint256 assetIdOfKey) = assetModule.getAssetFromKey(key);

        // Then: Nothing changes.
        assertEq(returnedAsset, asset);
        assertEq(returnedAssetId, assetId);
        assertEq(assetModule.getKeyFromAsset(assetOfKey, assetIdOfKey), key);
    }
}
