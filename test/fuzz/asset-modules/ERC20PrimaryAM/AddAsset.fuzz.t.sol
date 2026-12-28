/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { ArcadiaOracle } from "../../../utils/mocks/oracles/ArcadiaOracle.sol";
import { BitPackingLib } from "../../../../src/libraries/BitPackingLib.sol";
import { ERC20Mock } from "../../../utils/mocks/tokens/ERC20Mock.sol";
import { ERC20PrimaryAM_Fuzz_Test } from "./_ERC20PrimaryAM.fuzz.t.sol";
import { PrimaryAM, ERC20PrimaryAM } from "../../../../src/asset-modules/ERC20-Primaries/ERC20PrimaryAM.sol";
import { RegistryErrors } from "../../../../src/libraries/Errors.sol";
import { stdError } from "../../../../lib/forge-std/src/StdError.sol";

/**
 * @notice Fuzz tests for the function "addAsset" of contract "ERC20PrimaryAM".
 */
// forge-lint: disable-next-item(unsafe-typecast)
contract AddAsset_ERC20PrimaryAM_Fuzz_Test is ERC20PrimaryAM_Fuzz_Test {
    /* ///////////////////////////////////////////////////////////////
                              SETUP
    /////////////////////////////////////////////////////////////// */

    function setUp() public override {
        ERC20PrimaryAM_Fuzz_Test.setUp();
    }

    /*//////////////////////////////////////////////////////////////
                              TESTS
    //////////////////////////////////////////////////////////////*/
    function testFuzz_Revert_addAsset_NonOwner(address unprivilegedAddress_) public {
        vm.assume(unprivilegedAddress_ != users.owner);

        vm.prank(unprivilegedAddress_);
        vm.expectRevert("UNAUTHORIZED");
        erc20AM.addAsset(address(mockERC20.token4), oraclesToken4ToUsd);
    }

    function testFuzz_Revert_addAsset_ZeroOracles(bytes32 oracleSequence) public {
        // Given: A sequence without oracles.
        oracleSequence = oracleSequence << 2;

        // When: Calling addAsset(asset, oracleSequence).
        // Then: It reverts with Min1Oracle.
        vm.prank(users.owner);
        vm.expectRevert(RegistryErrors.Min1Oracle.selector);
        erc20AM.addAsset(address(mockERC20.token4), oracleSequence);
    }

    function testFuzz_Revert_addAsset_UnknownOracle(bool baseToQuoteAsset, uint80 oracleId) public {
        // Given: An oracle not added to the "Registry".
        uint80[] memory oracleIds = new uint80[](1);
        oracleIds[0] = uint80(bound(oracleId, registry.getOracleCounter(), type(uint80).max));
        bool[] memory directions = new bool[](1);
        directions[0] = baseToQuoteAsset;

        // When: Calling addAsset(asset, oracleSequence).
        // Then: It reverts.
        vm.prank(users.owner);
        vm.expectRevert(bytes(""));
        erc20AM.addAsset(address(mockERC20.token4), BitPackingLib.pack(directions, oracleIds));
    }

    function testFuzz_Revert_addAsset_InactiveOracle(uint32 timePassed) public {
        // Given: The last round of the oracle is at least its cut-off time old.
        vm.warp(block.timestamp + bound(timePassed, 2 days, type(uint32).max));

        // When: Calling addAsset(asset, oracleSequence).
        // Then: It reverts with BadOracleSequence.
        vm.prank(users.owner);
        vm.expectRevert(PrimaryAM.BadOracleSequence.selector);
        erc20AM.addAsset(address(mockERC20.token4), oraclesToken4ToUsd);
    }

    function testFuzz_Revert_addAsset_BadOracleSequence() public {
        bool[] memory badDirection = new bool[](1);
        badDirection[0] = false;
        uint80[] memory oracleToken4ToUsdArr = new uint80[](1);
        oracleToken4ToUsdArr[0] = uint80(chainlinkOM.oracleToOracleId(address(mockOracles.token4ToUsd)));
        bytes32 badSequence = BitPackingLib.pack(badDirection, oracleToken4ToUsdArr);

        vm.startPrank(users.owner);
        vm.expectRevert(PrimaryAM.BadOracleSequence.selector);
        erc20AM.addAsset(address(mockERC20.token4), badSequence);
        vm.stopPrank();
    }

    function testFuzz_Revert_addAsset_OverwriteExistingAsset() public {
        vm.startPrank(users.owner);
        erc20AM.addAsset(address(mockERC20.token4), oraclesToken4ToUsd);
        vm.expectRevert(RegistryErrors.AssetAlreadyInRegistry.selector);
        erc20AM.addAsset(address(mockERC20.token4), oraclesToken4ToUsd);
        vm.stopPrank();
    }

    function testFuzz_Revert_addAsset_AssetUnitOverflow(uint8 decimals) public {
        // Given: 10 to the power of the decimals does not fit in a uint256.
        decimals = uint8(bound(decimals, 78, type(uint8).max));
        ERC20Mock asset = new ERC20Mock("ASSET", "ASSET", decimals);

        // When: Calling addAsset(asset, oracleSequence).
        // Then: It reverts with an arithmetic overflow.
        vm.prank(users.owner);
        vm.expectRevert(stdError.arithmeticError);
        erc20AM.addAsset(address(asset), oraclesToken4ToUsd);
    }

    function testFuzz_Revert_addAsset_MoreThan18Decimals(uint8 decimals) public {
        // Given: An asset with more than 18 decimals.
        decimals = uint8(bound(decimals, 19, 77));

        ArcadiaOracle oracle = initMockedOracle(uint8(0), "ASSET / USD", int256(0));
        vm.prank(users.tokenCreator);
        ERC20Mock asset = new ERC20Mock("ASSET", "ASSET", decimals);
        vm.prank(users.owner);
        chainlinkOM.addOracle(address(oracle), "ASSET", "USD", 2 days);
        vm.stopPrank();

        uint80[] memory oracleAssetToUsdArr = new uint80[](1);
        oracleAssetToUsdArr[0] = uint80(chainlinkOM.oracleToOracleId(address(oracle)));

        vm.prank(users.owner);
        vm.expectRevert(ERC20PrimaryAM.Max18Decimals.selector);
        erc20AM.addAsset(address(asset), BitPackingLib.pack(BA_TO_QA_SINGLE, oracleAssetToUsdArr));
    }

    function testFuzz_Success_addAsset(uint8 decimals) public {
        // Given: An asset with at most 18 decimals.
        decimals = uint8(bound(decimals, 0, 18));
        ERC20Mock asset = new ERC20Mock("ASSET", "ASSET", decimals);

        // When: Calling addAsset(asset, oracleSequence).
        vm.prank(users.owner);
        erc20AM.addAsset(address(asset), oraclesToken4ToUsd);

        // Then: The asset is added to the Asset Module.
        assertTrue(erc20AM.inAssetModule(address(asset)));
        assertTrue(erc20AM.isAllowed(address(asset), 0));
        bytes32 assetKey = bytes32(abi.encodePacked(uint96(0), address(asset)));
        (uint64 assetUnit, bytes32 oracles) = erc20AM.assetToInformation(assetKey);
        assertEq(assetUnit, 10 ** decimals);
        assertEq(oracles, oraclesToken4ToUsd);

        // And: The asset is added to the Registry.
        assertTrue(registry.inRegistry(address(asset)));
        (uint256 assetType, address assetModule) = registry.assetToAssetInformation(address(asset));
        assertEq(assetType, 1);
        assertEq(assetModule, address(erc20AM));
    }
}
