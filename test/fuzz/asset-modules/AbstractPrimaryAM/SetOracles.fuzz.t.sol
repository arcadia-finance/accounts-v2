/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { AbstractPrimaryAM_Fuzz_Test } from "./_AbstractPrimaryAM.fuzz.t.sol";
import { BitPackingLib } from "../../../../src/libraries/BitPackingLib.sol";
import { OracleModuleMock } from "../../../utils/mocks/oracle-modules/OracleModuleMock.sol";
import { PrimaryAM } from "../../../../src/asset-modules/abstracts/AbstractPrimaryAM.sol";
import { RegistryErrors } from "../../../../src/libraries/Errors.sol";

/**
 * @notice Fuzz tests for the function "checkOracleSequence" of contract "AbstractPrimaryAM".
 */
// forge-lint: disable-next-item(unsafe-typecast)
contract CheckOracleSequence_AbstractPrimaryAM_Fuzz_Test is AbstractPrimaryAM_Fuzz_Test {
    /* ///////////////////////////////////////////////////////////////
                              SETUP
    /////////////////////////////////////////////////////////////// */

    function setUp() public override {
        AbstractPrimaryAM_Fuzz_Test.setUp();

        oracleModule = new OracleModuleMock(users.owner, address(registry));
    }

    /*//////////////////////////////////////////////////////////////
                         HELPER FUNCTIONS
    //////////////////////////////////////////////////////////////*/

    function getOracleSequence(uint256 length, bool[3] memory baseToQuoteAsset, uint80[3] memory oracles)
        public
        pure
        returns (bytes32 oracleSequence)
    {
        bool[] memory directions_ = new bool[](length);
        uint80[] memory oracles_ = new uint80[](length);
        for (uint256 i; i < length; ++i) {
            directions_[i] = baseToQuoteAsset[i];
            oracles_[i] = oracles[i];

            // Oracles must be unique.
            for (uint256 j; j < i; ++j) {
                vm.assume(oracles_[i] != oracles_[j]);
            }
        }

        oracleSequence = BitPackingLib.pack(directions_, oracles_);
    }

    function addOracles(uint256 length, bool[3] memory baseToQuoteAsset, uint80[3] memory oracles) public {
        bytes16 baseAsset;
        bytes16 quoteAsset;
        if (length == 1) {
            (baseAsset, quoteAsset) =
                baseToQuoteAsset[0] ? (bytes16("A"), bytes16("USD")) : (bytes16("USD"), bytes16("A"));
            addMockedOracle(oracles[0], 0, baseAsset, quoteAsset, true);
        } else {
            (baseAsset, quoteAsset) = baseToQuoteAsset[0] ? (bytes16("A"), bytes16("B")) : (bytes16("B"), bytes16("A"));
            addMockedOracle(oracles[0], 0, baseAsset, quoteAsset, true);
            if (length == 2) {
                (baseAsset, quoteAsset) =
                    baseToQuoteAsset[1] ? (bytes16("B"), bytes16("USD")) : (bytes16("USD"), bytes16("B"));
                addMockedOracle(oracles[1], 0, baseAsset, quoteAsset, true);
            } else {
                (baseAsset, quoteAsset) =
                    baseToQuoteAsset[1] ? (bytes16("B"), bytes16("C")) : (bytes16("C"), bytes16("B"));
                addMockedOracle(oracles[1], 0, baseAsset, quoteAsset, true);
                (baseAsset, quoteAsset) =
                    baseToQuoteAsset[2] ? (bytes16("C"), bytes16("USD")) : (bytes16("USD"), bytes16("C"));
                addMockedOracle(oracles[2], 0, baseAsset, quoteAsset, true);
            }
        }
    }

    /*//////////////////////////////////////////////////////////////
                              TESTS
    //////////////////////////////////////////////////////////////*/

    function testFuzz_Revert_setOracles_NonOwner(
        address unprivilegedAddress_,
        address asset,
        uint256 assetId,
        bytes32 oracleSequenceNew
    ) public {
        vm.assume(unprivilegedAddress_ != users.owner);

        vm.prank(unprivilegedAddress_);
        vm.expectRevert("UNAUTHORIZED");
        assetModule.setOracles(asset, assetId, oracleSequenceNew);
    }

    function testFuzz_Revert_setOracles_UnknownAsset(address asset, uint96 assetId, bytes32 oracleSequenceNew) public {
        // Given: An asset that is not added to the Asset Module.

        // When: Calling setOracles(asset, assetId, oracleSequenceNew).
        // Then: It reverts with Min1Oracle.
        vm.prank(users.owner);
        vm.expectRevert(RegistryErrors.Min1Oracle.selector);
        assetModule.setOracles(asset, assetId, oracleSequenceNew);
    }

    function testFuzz_Revert_setOracles_OldOraclesActive(
        address asset,
        uint256 assetId,
        uint256 lengthOld,
        bool[3] memory directionsOld,
        uint80[3] memory oraclesOld,
        bytes32 oracleSequenceNew
    ) public {
        // Add the old oracles and set the oracle sequence for the asset.
        lengthOld = bound(lengthOld, 1, 3);
        addOracles(lengthOld, directionsOld, oraclesOld);
        bytes32 oracleSequenceOld = getOracleSequence(lengthOld, directionsOld, oraclesOld);
        assetModule.setAssetInformation(asset, assetId, 0, oracleSequenceOld);

        vm.prank(users.owner);
        vm.expectRevert(PrimaryAM.OracleStillActive.selector);
        assetModule.setOracles(asset, assetId, oracleSequenceNew);
    }

    function testFuzz_Revert_setOracles_ZeroNewOracles(
        address asset,
        uint96 assetId,
        uint256 lengthOld,
        bool[3] memory directionsOld,
        uint80[3] memory oraclesOld,
        bytes32 oracleSequenceNew
    ) public {
        // Given: An asset with a sequence of oracles, of which one is not active anymore.
        lengthOld = bound(lengthOld, 1, 3);
        addOracles(lengthOld, directionsOld, oraclesOld);
        assetModule.setAssetInformation(asset, assetId, 0, getOracleSequence(lengthOld, directionsOld, oraclesOld));
        oracleModule.setIsActive(oraclesOld[0], false);

        // And: The new sequence has no oracles.
        oracleSequenceNew = oracleSequenceNew << 2;

        // When: Calling setOracles(asset, assetId, oracleSequenceNew).
        // Then: It reverts with Min1Oracle.
        vm.prank(users.owner);
        vm.expectRevert(RegistryErrors.Min1Oracle.selector);
        assetModule.setOracles(asset, assetId, oracleSequenceNew);
    }

    function testFuzz_Revert_setOracles_UnknownOracle(
        address asset,
        uint96 assetId,
        uint256 lengthOld,
        bool[3] memory directionsOld,
        uint80[3] memory oraclesOld,
        bool directionNew,
        uint80 oracleNew
    ) public {
        // Add the old oracles and set the oracle sequence for the asset.
        lengthOld = bound(lengthOld, 1, 3);
        addOracles(lengthOld, directionsOld, oraclesOld);
        bytes32 oracleSequenceOld = getOracleSequence(lengthOld, directionsOld, oraclesOld);
        assetModule.setAssetInformation(asset, assetId, 0, oracleSequenceOld);

        // New oracle must be different from old oracles or oracles in Chainlink OM (-> unknown).
        oracleNew = uint80(bound(oracleNew, registry.getOracleCounter(), type(uint80).max));
        for (uint256 i; i < oraclesOld.length; ++i) {
            vm.assume(oracleNew != oraclesOld[i]);
        }

        // And: one of the old oracles is not active anymore.
        vm.assume(oraclesOld[0] != oracleNew);
        oracleModule.setIsActive(oraclesOld[0], false);

        uint80[] memory oraclesIds = new uint80[](1);
        oraclesIds[0] = oracleNew;
        bool[] memory baseToQuoteAsset = new bool[](1);
        baseToQuoteAsset[0] = directionNew;
        bytes32 oracleSequenceNew = BitPackingLib.pack(baseToQuoteAsset, oraclesIds);

        vm.prank(users.owner);
        vm.expectRevert(bytes(""));
        assetModule.setOracles(asset, assetId, oracleSequenceNew);
    }

    function testFuzz_Revert_setOracles_NewOracleInactive(
        address asset,
        uint96 assetId,
        uint256 lengthOld,
        bool[3] memory directionsOld,
        uint80[3] memory oraclesOld,
        uint256 lengthNew,
        bool[3] memory directionsNew,
        uint80[3] memory oraclesNew,
        uint256 index
    ) public {
        // Given: An asset with a sequence of oracles, of which one is not active anymore.
        lengthOld = bound(lengthOld, 1, 3);
        addOracles(lengthOld, directionsOld, oraclesOld);
        assetModule.setAssetInformation(asset, assetId, 0, getOracleSequence(lengthOld, directionsOld, oraclesOld));
        oracleModule.setIsActive(oraclesOld[0], false);

        // And: A new sequence that ends in USD.
        lengthNew = bound(lengthNew, 1, 3);
        for (uint256 i; i < lengthNew; ++i) {
            vm.assume(oraclesOld[0] != oraclesNew[i]);
        }
        addOracles(lengthNew, directionsNew, oraclesNew);
        bytes32 oracleSequenceNew = getOracleSequence(lengthNew, directionsNew, oraclesNew);

        // And: One of the new oracles is not active.
        oracleModule.setIsActive(oraclesNew[bound(index, 0, lengthNew - 1)], false);

        // When: Calling setOracles(asset, assetId, oracleSequenceNew).
        // Then: It reverts with BadOracleSequence.
        vm.prank(users.owner);
        vm.expectRevert(PrimaryAM.BadOracleSequence.selector);
        assetModule.setOracles(asset, assetId, oracleSequenceNew);
    }

    function testFuzz_Revert_setOracles_BadSequence(
        address asset,
        uint96 assetId,
        uint256 lengthOld,
        bool[3] memory directionsOld,
        uint80[3] memory oraclesOld,
        bool directionNew,
        uint80 oracleNew,
        bool active
    ) public {
        // Add the old oracles and set the oracle sequence for the asset.
        lengthOld = bound(lengthOld, 1, 3);
        addOracles(lengthOld, directionsOld, oraclesOld);
        assetModule.setAssetInformation(asset, assetId, 0, getOracleSequence(lengthOld, directionsOld, oraclesOld));

        // And: one of the old oracles is not active anymore.
        vm.assume(oraclesOld[0] != oracleNew);
        oracleModule.setIsActive(oraclesOld[0], false);

        // And: new oracles have a bad sequence.
        (bytes16 baseAsset, bytes16 quoteAsset) =
            directionNew ? (bytes16("A"), bytes16("NON_USD")) : (bytes16("NON_USD"), bytes16("A"));
        addMockedOracle(oracleNew, 0, baseAsset, quoteAsset, active);
        uint80[] memory oraclesIds = new uint80[](1);
        oraclesIds[0] = oracleNew;
        bool[] memory baseToQuoteAsset = new bool[](1);
        baseToQuoteAsset[0] = directionNew;
        bytes32 oracleSequenceNew = BitPackingLib.pack(baseToQuoteAsset, oraclesIds);

        vm.prank(users.owner);
        vm.expectRevert(PrimaryAM.BadOracleSequence.selector);
        assetModule.setOracles(asset, assetId, oracleSequenceNew);
    }

    function testFuzz_Success_setOracles(
        address asset,
        uint96 assetId,
        uint256 lengthOld,
        bool[3] memory directionsOld,
        uint80[3] memory oraclesOld,
        uint256 lengthNew,
        bool[3] memory directionsNew,
        uint80[3] memory oraclesNew
    ) public {
        // Add the old oracles and set the oracle sequence for the asset.
        lengthOld = bound(lengthOld, 1, 3);
        addOracles(lengthOld, directionsOld, oraclesOld);
        bytes32 oracleSequenceOld = getOracleSequence(lengthOld, directionsOld, oraclesOld);
        assetModule.setAssetInformation(asset, assetId, 0, oracleSequenceOld);

        // And: one of the old oracles is not active anymore.
        lengthNew = bound(lengthNew, 1, 3);
        for (uint256 i; i < lengthNew; ++i) {
            vm.assume(oraclesOld[0] != oraclesNew[i]);
        }
        oracleModule.setIsActive(oraclesOld[0], false);

        // Add the new oracles.
        addOracles(lengthNew, directionsNew, oraclesNew);
        bytes32 oracleSequenceNew = getOracleSequence(lengthNew, directionsNew, oraclesNew);

        vm.prank(users.owner);
        assetModule.setOracles(asset, assetId, oracleSequenceNew);

        bytes32 assetKey = bytes32(abi.encodePacked(assetId, asset));
        (, bytes32 oracleSequence) = assetModule.assetToInformation(assetKey);

        assertEq(oracleSequence, oracleSequenceNew);
    }
}
