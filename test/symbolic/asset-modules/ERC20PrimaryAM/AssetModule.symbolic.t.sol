/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { AssetModule } from "../../../../src/asset-modules/abstracts/AbstractAM.sol";
import { CallsMock } from "../../registries/CallsMock.sol";
import { Owned } from "../../../../lib/solmate/src/auth/Owned.sol";
import { Symbolic_Test } from "../../Symbolic.t.sol";
import { Vm } from "../../../../lib/forge-std/src/Vm.sol";

/**
 * @notice Common logic and symbolic tests of the functions all asset modules share.
 */
abstract contract AssetModule_Symbolic_Test is Symbolic_Test {
    /* //////////////////////////////////////////////////////////////
                                CONSTANTS
    ////////////////////////////////////////////////////////////// */

    uint256 internal constant IN_ASSET_MODULE_SLOT = 1;
    bytes32 internal constant OWNER_SLOT = 0;
    uint256 internal constant RISK_PARAMS_SLOT = 2;

    /* //////////////////////////////////////////////////////////////
                             TEST CONTRACTS
    ////////////////////////////////////////////////////////////// */

    AssetModule internal assetModule;
    CallsMock internal calls;

    /* //////////////////////////////////////////////////////////////
                                  SETUP
    ////////////////////////////////////////////////////////////// */

    function setUp() public virtual {
        calls = new CallsMock();
    }

    /* //////////////////////////////////////////////////////////////
                              HELPER FUNCTIONS
    ////////////////////////////////////////////////////////////// */

    function inAssetModuleSlot(address asset) internal pure returns (bytes32 slot) {
        slot = keccak256(abi.encode(asset, IN_ASSET_MODULE_SLOT));
    }

    /* //////////////////////////////////////////////////////////////
                                  TESTS
    ////////////////////////////////////////////////////////////// */

    function prove_transferOwnership_OnlyTheOwnerPassesTheOwnership(
        address caller,
        address owner,
        address newOwner,
        bytes32 otherSlot,
        bytes32 otherWord
    ) public {
        // Given: Any owner, and any word in any other slot.
        vm.assume(otherSlot != OWNER_SLOT);
        vm.store(address(assetModule), otherSlot, otherWord);
        vm.store(address(assetModule), OWNER_SLOT, toWord(owner));

        // When: The caller transfers the ownership.
        vm.recordLogs();
        vm.prank(caller);
        (bool success, bytes memory result) =
            address(assetModule).call(abi.encodeCall(Owned.transferOwnership, (newOwner)));

        // Then: It reverts unless the owner calls.
        assertEq(success, caller == owner);
        if (!success) assertEq(result, toError("UNAUTHORIZED"));

        // And: Only the owner is replaced.
        assertEq(assetModule.owner(), success ? newOwner : owner);
        assertEq(vm.load(address(assetModule), otherSlot), otherWord);

        // And: The new owner is emitted.
        Vm.Log[] memory logs = vm.getRecordedLogs();
        assertEq(logs.length, success ? 1 : 0);
        if (!success) return;
        assertEq(logs[0].topics[0], Owned.OwnershipTransferred.selector);
        assertEq(logs[0].topics[1], toWord(caller));
        assertEq(logs[0].topics[2], toWord(newOwner));
    }

    function prove_inAssetModule_ReadsTheFlagOfTheAsset(address asset, uint256 flagWord) public {
        // Given: Any word in the slot of the asset.
        vm.store(address(assetModule), inAssetModuleSlot(asset), bytes32(flagWord));

        // When: Reading it.
        bool inAssetModule = assetModule.inAssetModule(asset);

        // Then: It is the flag in the first byte.
        assertEq(inAssetModule, flagWord % 2 ** 8 != 0);
    }
}
