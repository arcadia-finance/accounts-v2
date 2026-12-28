/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { RegistryL2_Fuzz_Test } from "./_RegistryL2.fuzz.t.sol";

import { AssetModule } from "../../../../src/asset-modules/abstracts/AbstractAM.sol";
import { GuardianErrors } from "../../../../src/libraries/Errors.sol";
import { RegistryErrors } from "../../../../src/libraries/Errors.sol";
import { StdStorage, stdStorage } from "../../../../lib/forge-std/src/Test.sol";

/**
 * @notice Fuzz tests for the function "batchProcessWithdrawal" of contract "RegistryL2".
 */
// forge-lint: disable-next-item(unsafe-typecast)
contract BatchProcessWithdrawal_RegistryL2_Fuzz_Test is RegistryL2_Fuzz_Test {
    using stdStorage for StdStorage;
    /* ///////////////////////////////////////////////////////////////
                              SETUP
    /////////////////////////////////////////////////////////////// */

    function setUp() public override {
        RegistryL2_Fuzz_Test.setUp();
    }

    /*//////////////////////////////////////////////////////////////
                              TESTS
    //////////////////////////////////////////////////////////////*/
    function testFuzz_Revert_batchProcessWithdrawal_Paused(address sender) public {
        vm.warp(35 days);
        vm.prank(users.guardian);
        registry.pause();

        address[] memory assetAddresses = new address[](1);
        assetAddresses[0] = address(mockERC20.token1);

        uint256[] memory assetIds = new uint256[](1);
        assetIds[0] = 0;

        uint256[] memory assetAmounts = new uint256[](1);
        assetAmounts[0] = 1;

        vm.startPrank(sender);
        vm.expectRevert(GuardianErrors.FunctionIsPaused.selector);
        registry.batchProcessWithdrawal(address(creditorUsd), assetAddresses, assetIds, assetAmounts);
        vm.stopPrank();
    }

    function testFuzz_Revert_batchProcessWithdrawal_Paused(uint112 amountToken2, address guardian) public {
        // Given: "exposure" is strictly smaller than "maxExposure".
        amountToken2 = uint112(bound(amountToken2, 0, type(uint112).max - 1));

        // And: Assets are deposited
        address[] memory assetAddresses = new address[](1);
        assetAddresses[0] = address(mockERC20.token2);

        uint256[] memory assetIds = new uint256[](1);
        assetIds[0] = 0;

        uint256[] memory assetAmounts = new uint256[](1);
        assetAmounts[0] = amountToken2;

        vm.prank(address(account));
        registry.batchProcessDeposit(address(creditorUsd), assetAddresses, assetIds, assetAmounts);

        // When: Registry is paused
        vm.prank(users.owner);
        registry.changeGuardian(guardian);
        vm.warp(35 days);
        vm.prank(guardian);
        registry.pause();

        // Then: Withdrawal is reverted due to paused Registry
        vm.startPrank(address(account));
        vm.expectRevert(GuardianErrors.FunctionIsPaused.selector);
        registry.batchProcessWithdrawal(address(creditorUsd), assetAddresses, assetIds, assetAmounts);
        vm.stopPrank();
    }

    function testFuzz_Revert_batchProcessWithdrawal_NonAccount(address unprivilegedAddress_) public {
        vm.assume(unprivilegedAddress_ != address(account));

        address[] memory assetAddresses = new address[](1);
        assetAddresses[0] = address(mockERC20.token1);

        uint256[] memory assetIds = new uint256[](1);
        assetIds[0] = 0;

        uint256[] memory assetAmounts = new uint256[](1);
        assetAmounts[0] = 1;

        vm.startPrank(unprivilegedAddress_);
        vm.expectRevert(RegistryErrors.OnlyAccount.selector);
        registry.batchProcessWithdrawal(address(creditorUsd), assetAddresses, assetIds, assetAmounts);
        vm.stopPrank();
    }

    function testFuzz_Revert_batchProcessWithdrawal_lengthMismatch() public {
        address[] memory assetAddresses = new address[](2);
        assetAddresses[0] = address(mockERC20.token1);
        assetAddresses[1] = address(mockERC20.stable2);

        uint256[] memory assetIds = new uint256[](1);
        assetIds[0] = 0;

        uint256[] memory assetAmounts = new uint256[](1);
        assetAmounts[0] = 1000;

        vm.startPrank(address(account));
        vm.expectRevert(RegistryErrors.LengthMismatch.selector);
        registry.batchProcessWithdrawal(address(creditorUsd), assetAddresses, assetIds, assetAmounts);
        vm.stopPrank();
    }

    function testFuzz_Revert_batchProcessWithdrawal_LengthMismatch_Ids(address creditor, uint8 length, uint8 lengthIds)
        public
    {
        // Given: Only "assetIds" has a different length.
        vm.assume(length != lengthIds);

        vm.prank(address(account));
        vm.expectRevert(RegistryErrors.LengthMismatch.selector);
        registry.batchProcessWithdrawal(
            creditor, new address[](length), new uint256[](lengthIds), new uint256[](length)
        );
    }

    function testFuzz_Revert_batchProcessWithdrawal_LengthMismatch_Amounts(
        address creditor,
        uint8 length,
        uint8 lengthAmounts
    ) public {
        // Given: Only "amounts" has a different length.
        vm.assume(length != lengthAmounts);

        vm.prank(address(account));
        vm.expectRevert(RegistryErrors.LengthMismatch.selector);
        registry.batchProcessWithdrawal(
            creditor, new address[](length), new uint256[](length), new uint256[](lengthAmounts)
        );
    }

    function testFuzz_Revert_batchProcessWithdrawal_WithoutCreditor_AssetNotInReg(
        uint112 amountDeposited,
        uint112 amountWithdrawn,
        address asset
    ) public {
        vm.assume(!registry.inRegistry(asset));
        amountDeposited = uint112(bound(amountDeposited, amountWithdrawn, type(uint112).max));

        stdstore.target(address(registry))
            .sig(registry.inRegistry.selector)
            .with_key(address(asset))
            .checked_write(true);

        address[] memory assetAddresses = new address[](1);
        assetAddresses[0] = asset;

        uint256[] memory assetIds = new uint256[](1);
        assetIds[0] = 0;

        uint256[] memory assetAmounts = new uint256[](1);
        assetAmounts[0] = amountDeposited;

        stdstore.target(address(registry)).sig(registry.inRegistry.selector).with_key(asset).checked_write(false);

        assetAmounts[0] = amountWithdrawn;

        vm.prank(address(account));
        vm.expectRevert(RegistryErrors.UnknownAsset.selector);
        registry.batchProcessWithdrawal(address(0), assetAddresses, assetIds, assetAmounts);
    }

    function testFuzz_Revert_batchProcessWithdrawal_WithCreditor_AssetNotInReg(
        uint112 amountDeposited,
        uint112 amountWithdrawn,
        address asset
    ) public {
        vm.assume(!registry.inRegistry(asset));
        amountWithdrawn = uint112(bound(amountWithdrawn, 1, type(uint112).max));
        amountDeposited = uint112(bound(amountDeposited, amountWithdrawn, type(uint112).max));

        stdstore.target(address(registry))
            .sig(registry.inRegistry.selector)
            .with_key(address(asset))
            .checked_write(true);

        address[] memory assetAddresses = new address[](1);
        assetAddresses[0] = asset;

        uint256[] memory assetIds = new uint256[](1);
        assetIds[0] = 0;

        uint256[] memory assetAmounts = new uint256[](1);
        assetAmounts[0] = amountDeposited;

        stdstore.target(address(registry)).sig(registry.inRegistry.selector).with_key(asset).checked_write(false);

        assetAmounts[0] = amountWithdrawn;

        vm.prank(address(account));
        vm.expectRevert(bytes(""));
        registry.batchProcessWithdrawal(address(creditorUsd), assetAddresses, assetIds, assetAmounts);
    }

    function testFuzz_Revert_batchProcessWithdrawal_WithCreditor_AssetModuleReverts(
        address asset,
        uint96 assetId,
        address underlyingAsset,
        uint96 underlyingAssetId,
        uint112 lastExposureUnderlyingAsset,
        uint256 exposureAssetToUnderlyingAsset,
        uint112 amount
    ) public {
        // Given: A derived asset with a primary asset as underlying asset.
        vm.assume(asset != underlyingAsset);
        address[] memory underlyingAssets = new address[](1);
        underlyingAssets[0] = underlyingAsset;
        uint256[] memory underlyingAssetIds = new uint256[](1);
        underlyingAssetIds[0] = underlyingAssetId;
        derivedAM.addAsset(asset, assetId, underlyingAssets, underlyingAssetIds);
        registry.setAssetModule(asset, address(derivedAM));
        registry.setAssetModule(underlyingAsset, address(primaryAM));

        // And: The exposure to the underlying asset exceeds type(uint112).max.
        primaryAM.setExposure(
            address(creditorUsd), underlyingAsset, underlyingAssetId, lastExposureUnderlyingAsset, type(uint112).max
        );
        exposureAssetToUnderlyingAsset = bound(
            exposureAssetToUnderlyingAsset,
            uint256(type(uint112).max) - lastExposureUnderlyingAsset + 1,
            uint256(type(int256).max)
        );
        derivedAM.setUnderlyingAssetsAmount(exposureAssetToUnderlyingAsset);

        address[] memory assetAddresses = new address[](1);
        assetAddresses[0] = asset;

        uint256[] memory assetIds = new uint256[](1);
        assetIds[0] = assetId;

        uint256[] memory assetAmounts = new uint256[](1);
        assetAmounts[0] = amount;

        vm.prank(address(account));
        vm.expectRevert(AssetModule.Overflow.selector);
        registry.batchProcessWithdrawal(address(creditorUsd), assetAddresses, assetIds, assetAmounts);
    }

    function testFuzz_Success_batchProcessWithdrawal_EmptyArrays(address creditor) public {
        vm.prank(address(account));
        uint256[] memory assetTypes =
            registry.batchProcessWithdrawal(creditor, new address[](0), new uint256[](0), new uint256[](0));

        assertEq(assetTypes.length, 0);
    }

    function testFuzz_Revert_batchProcessWithdrawal_WithdrawalPaused(
        address creditor,
        address asset,
        uint256 assetId,
        uint256 amount
    ) public {
        // Given: Only withdrawals are paused.
        vm.warp(35 days);
        vm.prank(users.guardian);
        registry.pause();
        vm.prank(users.owner);
        registry.unpause(true, false);

        address[] memory assetAddresses = new address[](1);
        assetAddresses[0] = asset;
        uint256[] memory assetIds = new uint256[](1);
        assetIds[0] = assetId;
        uint256[] memory assetAmounts = new uint256[](1);
        assetAmounts[0] = amount;

        // When: An Account processes the withdrawal.
        // Then: It reverts.
        vm.prank(address(account));
        vm.expectRevert(GuardianErrors.FunctionIsPaused.selector);
        registry.batchProcessWithdrawal(creditor, assetAddresses, assetIds, assetAmounts);
    }

    function testFuzz_Success_batchProcessWithdrawal_DepositPaused(uint112 amountDeposited, uint112 amountWithdrawn)
        public
    {
        // Given: "exposure" is strictly smaller than "maxExposure".
        amountDeposited = uint112(bound(amountDeposited, 0, type(uint112).max - 1));
        amountWithdrawn = uint112(bound(amountWithdrawn, 0, amountDeposited));

        // And: Assets are deposited.
        address[] memory assetAddresses = new address[](1);
        assetAddresses[0] = address(mockERC20.token1);

        uint256[] memory assetIds = new uint256[](1);

        uint256[] memory assetAmounts = new uint256[](1);
        assetAmounts[0] = amountDeposited;

        vm.prank(address(account));
        registry.batchProcessDeposit(address(creditorUsd), assetAddresses, assetIds, assetAmounts);

        // And: Deposits are paused, withdrawals are not paused.
        vm.warp(35 days);
        vm.prank(users.guardian);
        registry.pause();
        vm.prank(users.owner);
        registry.unpause(false, true);

        assetAmounts[0] = amountWithdrawn;
        vm.prank(address(account));
        registry.batchProcessWithdrawal(address(creditorUsd), assetAddresses, assetIds, assetAmounts);

        bytes32 assetKey = bytes32(abi.encodePacked(uint96(0), address(mockERC20.token1)));
        (uint112 exposure,,,) = erc20AM.riskParams(address(creditorUsd), assetKey);
        assertEq(exposure, amountDeposited - amountWithdrawn);
    }

    function testFuzz_Success_batchProcessWithdrawal_WithoutCreditor_ZeroAmounts(
        uint112 erc20Amount,
        uint8 erc721Id,
        uint112 erc1155Amount
    ) public {
        // Given: "exposure" is strictly smaller than "maxExposure" and bigger as 0.
        erc20Amount = uint112(bound(erc20Amount, 1, type(uint112).max - 1));
        erc1155Amount = uint112(bound(erc1155Amount, 1, type(uint112).max - 1));

        // And: An initial state of the account with assets.
        address[] memory assetAddresses = new address[](3);
        assetAddresses[0] = address(mockERC20.token1);
        assetAddresses[1] = address(mockERC721.nft1);
        assetAddresses[2] = address(mockERC1155.sft1);

        uint256[] memory assetIds = new uint256[](3);
        assetIds[0] = 0;
        assetIds[1] = erc721Id;
        assetIds[2] = 1;

        uint256[] memory assetAmounts = new uint256[](3);
        assetAmounts[0] = erc20Amount;
        assetAmounts[1] = 1;
        assetAmounts[2] = erc1155Amount;

        vm.prank(address(account));
        registry.batchProcessDeposit(address(0), assetAddresses, assetIds, assetAmounts);

        // When: zero amounts are withdrawn.
        assetAmounts = new uint256[](3);
        vm.prank(address(account));
        uint256[] memory assetTypes =
            registry.batchProcessWithdrawal(address(0), assetAddresses, assetIds, assetAmounts);

        // Then: assetType 0 is returned for all assets.
        assertEq(assetTypes[0], 1);
        assertEq(assetTypes[1], 2);
        assertEq(assetTypes[2], 3);

        // And: exposures remain zero.
        bytes32 assetKey = bytes32(abi.encodePacked(uint96(0), address(mockERC20.token1)));
        (uint112 exposureErc20,,,) = erc20AM.riskParams(address(0), assetKey);
        assertEq(exposureErc20, 0);

        assetKey = bytes32(abi.encodePacked(uint96(0), address(mockERC721.nft1)));
        (uint112 exposureErc721,,,) = floorERC721AM.riskParams(address(0), assetKey);
        assertEq(exposureErc721, 0);

        assetKey = bytes32(abi.encodePacked(uint96(1), address(mockERC1155.sft1)));
        (uint112 exposureErc1155,,,) = floorERC1155AM.riskParams(address(0), assetKey);
        assertEq(exposureErc1155, 0);
    }

    function testFuzz_Success_batchProcessWithdrawal_WithCreditor_ZeroAmounts(
        uint112 erc20Amount,
        uint8 erc721Id,
        uint112 erc1155Amount
    ) public {
        // Given: "exposure" is strictly smaller than "maxExposure" and bigger as 0.
        erc20Amount = uint112(bound(erc20Amount, 1, type(uint112).max - 1));
        erc1155Amount = uint112(bound(erc1155Amount, 1, type(uint112).max - 1));

        // And: An initial state of the account with assets.
        address[] memory assetAddresses = new address[](3);
        assetAddresses[0] = address(mockERC20.token1);
        assetAddresses[1] = address(mockERC721.nft1);
        assetAddresses[2] = address(mockERC1155.sft1);

        uint256[] memory assetIds = new uint256[](3);
        assetIds[0] = 0;
        assetIds[1] = erc721Id;
        assetIds[2] = 1;

        uint256[] memory assetAmounts = new uint256[](3);
        assetAmounts[0] = erc20Amount;
        assetAmounts[1] = 1;
        assetAmounts[2] = erc1155Amount;

        vm.prank(address(account));
        registry.batchProcessDeposit(address(creditorUsd), assetAddresses, assetIds, assetAmounts);

        // When: zero amounts are withdrawn.
        assetAmounts = new uint256[](3);
        vm.prank(address(account));
        uint256[] memory assetTypes =
            registry.batchProcessWithdrawal(address(creditorUsd), assetAddresses, assetIds, assetAmounts);

        // Then: assetType are returned.
        assertEq(assetTypes[0], 1);
        assertEq(assetTypes[1], 2);
        assertEq(assetTypes[2], 3);

        // And: exposures are not updated.
        bytes32 assetKey = bytes32(abi.encodePacked(uint96(0), address(mockERC20.token1)));
        (uint112 exposureErc20,,,) = erc20AM.riskParams(address(creditorUsd), assetKey);
        assertEq(exposureErc20, erc20Amount);

        assetKey = bytes32(abi.encodePacked(uint96(0), address(mockERC721.nft1)));
        (uint112 exposureErc721,,,) = floorERC721AM.riskParams(address(creditorUsd), assetKey);
        assertEq(exposureErc721, 1);

        assetKey = bytes32(abi.encodePacked(uint96(1), address(mockERC1155.sft1)));
        (uint112 exposureErc1155,,,) = floorERC1155AM.riskParams(address(creditorUsd), assetKey);
        assertEq(exposureErc1155, erc1155Amount);
    }

    function testFuzz_Success_batchProcessWithdrawal_WithoutCreditor(uint112 amountDeposited, uint112 amountWithdrawn)
        public
    {
        // Given: "exposure" is strictly smaller than "maxExposure".
        amountDeposited = uint112(bound(amountDeposited, 0, type(uint112).max - 1));
        amountWithdrawn = uint112(bound(amountWithdrawn, 0, amountDeposited));

        address[] memory assetAddresses = new address[](1);
        assetAddresses[0] = address(mockERC20.token1);

        uint256[] memory assetIds = new uint256[](1);
        assetIds[0] = 0;

        uint256[] memory assetAmounts = new uint256[](1);
        assetAmounts[0] = amountDeposited;

        vm.prank(address(account));
        registry.batchProcessDeposit(address(0), assetAddresses, assetIds, assetAmounts);

        bytes32 assetKey = bytes32(abi.encodePacked(uint96(0), address(mockERC20.token1)));
        (uint128 exposure,,,) = erc20AM.riskParams(address(0), assetKey);

        assertEq(exposure, 0);

        assetAmounts[0] = amountWithdrawn;

        vm.prank(address(account));
        uint256[] memory assetTypes =
            registry.batchProcessWithdrawal(address(0), assetAddresses, assetIds, assetAmounts);

        assertEq(assetTypes[0], 1);

        (exposure,,,) = erc20AM.riskParams(address(0), assetKey);

        assertEq(exposure, 0);
    }

    function testFuzz_Success_batchProcessWithdrawal_WithCreditor(uint112 amountDeposited, uint112 amountWithdrawn)
        public
    {
        // Given: "exposure" is strictly smaller than "maxExposure".
        amountDeposited = uint112(bound(amountDeposited, 0, type(uint112).max - 1));
        amountWithdrawn = uint112(bound(amountWithdrawn, 0, amountDeposited));

        address[] memory assetAddresses = new address[](1);
        assetAddresses[0] = address(mockERC20.token1);

        uint256[] memory assetIds = new uint256[](1);
        assetIds[0] = 0;

        uint256[] memory assetAmounts = new uint256[](1);
        assetAmounts[0] = amountDeposited;

        vm.prank(address(account));
        registry.batchProcessDeposit(address(creditorUsd), assetAddresses, assetIds, assetAmounts);

        bytes32 assetKey = bytes32(abi.encodePacked(uint96(0), address(mockERC20.token1)));
        (uint128 exposure,,,) = erc20AM.riskParams(address(creditorUsd), assetKey);

        assertEq(exposure, amountDeposited);

        assetAmounts[0] = amountWithdrawn;

        vm.prank(address(account));
        uint256[] memory assetTypes =
            registry.batchProcessWithdrawal(address(creditorUsd), assetAddresses, assetIds, assetAmounts);

        assertEq(assetTypes[0], 1);

        (exposure,,,) = erc20AM.riskParams(address(creditorUsd), assetKey);

        assertEq(exposure, amountDeposited - amountWithdrawn);
    }

    function testFuzz_Success_batchProcessWithdrawal_directCall(uint112 amountToken2) public {
        // Given: "exposure" is strictly smaller than "maxExposure".
        amountToken2 = uint112(bound(amountToken2, 0, type(uint112).max - 1));

        address[] memory assetAddresses = new address[](1);
        assetAddresses[0] = address(mockERC20.token2);

        uint256[] memory assetIds = new uint256[](1);
        assetIds[0] = 0;

        uint256[] memory assetAmounts = new uint256[](1);
        assetAmounts[0] = amountToken2;

        vm.startPrank(address(account));
        registry.batchProcessDeposit(address(creditorUsd), assetAddresses, assetIds, assetAmounts);
        vm.stopPrank();

        vm.startPrank(address(account));
        registry.batchProcessWithdrawal(address(creditorUsd), assetAddresses, assetIds, assetAmounts);
        vm.stopPrank();

        bytes32 assetKey = bytes32(abi.encodePacked(uint96(0), address(mockERC20.token2)));
        (uint128 endExposure,,,) = erc20AM.riskParams(address(creditorUsd), assetKey);

        assertEq(endExposure, 0);
    }

    function testFuzz_Success_batchProcessWithdrawal_SequencerDown(
        uint112 amountDeposited,
        uint112 amountWithdrawn,
        uint256 startedAt
    ) public {
        // Given: "exposure" is strictly smaller than "maxExposure".
        amountDeposited = uint112(bound(amountDeposited, 0, type(uint112).max - 1));
        amountWithdrawn = uint112(bound(amountWithdrawn, 0, amountDeposited));

        // And: An Account with a Creditor and without open position.
        vm.prank(users.accountOwner);
        account.openMarginAccount(address(creditorStable1));

        address[] memory assetAddresses = new address[](1);
        assetAddresses[0] = address(mockERC20.token1);

        uint256[] memory assetIds = new uint256[](1);

        uint256[] memory assetAmounts = new uint256[](1);
        assetAmounts[0] = amountDeposited;

        // And: Assets are deposited in the Account.
        mockERC20.token1.mint(users.accountOwner, amountDeposited);
        vm.startPrank(users.accountOwner);
        mockERC20.token1.approve(address(account), amountDeposited);
        account.deposit(assetAddresses, assetIds, assetAmounts);
        vm.stopPrank();

        // And: Sequencer is down.
        sequencerUptimeOracle.setLatestRoundData(1, startedAt);

        // When: The owner withdraws from the Account.
        assetAmounts[0] = amountWithdrawn;
        vm.prank(users.accountOwner);
        account.withdraw(assetAddresses, assetIds, assetAmounts);

        // Then: The exposure is updated.
        bytes32 assetKey = bytes32(abi.encodePacked(uint96(0), address(mockERC20.token1)));
        (uint112 exposure,,,) = erc20AM.riskParams(address(creditorStable1), assetKey);
        assertEq(exposure, amountDeposited - amountWithdrawn);
    }
}
