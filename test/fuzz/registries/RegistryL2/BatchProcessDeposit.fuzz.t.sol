/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { RegistryL2_Fuzz_Test } from "./_RegistryL2.fuzz.t.sol";

import { AssetModule } from "../../../../src/asset-modules/abstracts/AbstractAM.sol";
import { GuardianErrors } from "../../../../src/libraries/Errors.sol";
import { RegistryErrors } from "../../../../src/libraries/Errors.sol";

/**
 * @notice Fuzz tests for the function "batchProcessDeposit" of contract "RegistryL2".
 */

// forge-lint: disable-next-item(unsafe-typecast)
contract BatchProcessDeposit_RegistryL2_Fuzz_Test is RegistryL2_Fuzz_Test {
    /* ///////////////////////////////////////////////////////////////
                              SETUP
    /////////////////////////////////////////////////////////////// */

    function setUp() public override {
        RegistryL2_Fuzz_Test.setUp();
    }

    /*//////////////////////////////////////////////////////////////
                              TESTS
    //////////////////////////////////////////////////////////////*/
    function testFuzz_Revert_batchProcessDeposit_Paused(address sender) public {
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
        registry.batchProcessDeposit(address(creditorUsd), assetAddresses, assetIds, assetAmounts);
        vm.stopPrank();
    }

    function testFuzz_Revert_batchProcessDeposit_Paused(
        address creditor,
        uint112 amountToken1,
        uint112 amountToken2,
        address guardian
    ) public {
        // Given: Assets
        address[] memory assetAddresses = new address[](2);
        assetAddresses[0] = address(mockERC20.token1);
        assetAddresses[1] = address(mockERC20.token2);

        uint256[] memory assetIds = new uint256[](2);
        assetIds[0] = 0;
        assetIds[1] = 0;

        uint256[] memory assetAmounts = new uint256[](2);
        assetAmounts[0] = amountToken1;
        assetAmounts[1] = amountToken2;

        // When: guardian pauses registry
        vm.prank(users.owner);
        registry.changeGuardian(guardian);
        vm.warp(35 days);
        vm.prank(guardian);
        registry.pause();

        // Then: batchProcessDeposit should reverted
        vm.prank(address(account));
        vm.expectRevert(GuardianErrors.FunctionIsPaused.selector);
        registry.batchProcessDeposit(creditor, assetAddresses, assetIds, assetAmounts);
    }

    function testFuzz_Revert_batchProcessDeposit_DepositPaused(
        address creditor,
        address asset,
        uint256 assetId,
        uint256 amount
    ) public {
        // Given: Only deposits are paused.
        vm.warp(35 days);
        vm.prank(users.guardian);
        registry.pause();
        vm.prank(users.owner);
        registry.unpause(false, true);

        address[] memory assetAddresses = new address[](1);
        assetAddresses[0] = asset;
        uint256[] memory assetIds = new uint256[](1);
        assetIds[0] = assetId;
        uint256[] memory assetAmounts = new uint256[](1);
        assetAmounts[0] = amount;

        // When: An Account processes the deposit.
        // Then: It reverts.
        vm.prank(address(account));
        vm.expectRevert(GuardianErrors.FunctionIsPaused.selector);
        registry.batchProcessDeposit(creditor, assetAddresses, assetIds, assetAmounts);
    }

    function testFuzz_Revert_batchProcessDeposit_MaxRecursionReached_DerivedAsset(
        address asset,
        uint96 assetId,
        uint8 numberOfUnderlyingAssets,
        uint64 maxRecursiveCalls,
        uint112 amount
    ) public {
        // Given: A derived asset with "numberOfUnderlyingAssets" underlying assets.
        vm.assume(asset != address(mockERC20.token1));
        numberOfUnderlyingAssets = uint8(bound(numberOfUnderlyingAssets, 1, type(uint8).max));
        address[] memory underlyingAssets = new address[](numberOfUnderlyingAssets);
        for (uint256 i; i < numberOfUnderlyingAssets; ++i) {
            underlyingAssets[i] = address(mockERC20.token1);
        }
        derivedAM.addAsset(asset, assetId, underlyingAssets, new uint256[](numberOfUnderlyingAssets));
        derivedAM.setUnderlyingAssetsAmounts(new uint256[](numberOfUnderlyingAssets));
        registry.setAssetModule(asset, address(derivedAM));

        // And: "maxRecursiveCalls" is not zero and smaller than the calls for the asset and its underlying assets.
        maxRecursiveCalls = uint64(bound(maxRecursiveCalls, 1, numberOfUnderlyingAssets));
        vm.startPrank(users.riskManager);
        registry.setRiskParametersOfDerivedAM(address(creditorUsd), address(derivedAM), type(uint112).max, 0);
        registry.setRiskParameters(address(creditorUsd), 0, 0, maxRecursiveCalls);
        vm.stopPrank();

        address[] memory assetAddresses = new address[](1);
        assetAddresses[0] = asset;
        uint256[] memory assetIds = new uint256[](1);
        assetIds[0] = assetId;
        uint256[] memory assetAmounts = new uint256[](1);
        assetAmounts[0] = amount;

        // When: An Account processes the deposit.
        // Then: It reverts.
        vm.prank(address(account));
        vm.expectRevert(RegistryErrors.MaxRecursiveCallsReached.selector);
        registry.batchProcessDeposit(address(creditorUsd), assetAddresses, assetIds, assetAmounts);
    }

    function testFuzz_Revert_batchProcessDeposit_MaxRecursionReached(uint112 amountToken1, uint112 amountToken2)
        public
    {
        amountToken1 = uint112(bound(amountToken1, 1, type(uint112).max - 1));
        amountToken2 = uint112(bound(amountToken2, 1, type(uint112).max - 1));
        address[] memory assetAddresses = new address[](2);
        assetAddresses[0] = address(mockERC20.token1);
        assetAddresses[1] = address(mockERC20.token2);

        uint256[] memory assetIds = new uint256[](2);
        assetIds[0] = 0;
        assetIds[1] = 0;

        uint256[] memory assetAmounts = new uint256[](2);
        assetAmounts[0] = amountToken1;
        assetAmounts[1] = amountToken2;

        vm.prank(users.riskManager);
        registry.setRiskParameters(address(creditorUsd), 0, 15 minutes, 0);

        vm.prank(address(account));
        vm.expectRevert(RegistryErrors.MaxRecursiveCallsReached.selector);
        registry.batchProcessDeposit(address(creditorUsd), assetAddresses, assetIds, assetAmounts);
    }

    function testFuzz_Revert_batchProcessDeposit_NonAccount(address unprivilegedAddress_) public {
        vm.assume(unprivilegedAddress_ != address(account));

        address[] memory assetAddresses = new address[](1);
        assetAddresses[0] = address(mockERC20.token1);

        uint256[] memory assetIds = new uint256[](1);
        assetIds[0] = 0;

        uint256[] memory assetAmounts = new uint256[](1);
        assetAmounts[0] = 1;

        vm.startPrank(unprivilegedAddress_);
        vm.expectRevert(RegistryErrors.OnlyAccount.selector);
        registry.batchProcessDeposit(address(creditorUsd), assetAddresses, assetIds, assetAmounts);
        vm.stopPrank();
    }

    function testFuzz_Revert_batchProcessDeposit_LengthMismatch() public {
        address[] memory assetAddresses = new address[](2);
        assetAddresses[0] = address(mockERC20.token1);
        assetAddresses[1] = address(mockERC20.stable2);

        uint256[] memory assetIds = new uint256[](1);
        assetIds[0] = 0;

        uint256[] memory assetAmounts = new uint256[](2);
        assetAmounts[0] = 1000;
        assetAmounts[1] = 1000;

        vm.startPrank(address(account));
        vm.expectRevert(RegistryErrors.LengthMismatch.selector);
        registry.batchProcessDeposit(address(creditorUsd), assetAddresses, assetIds, assetAmounts);
        vm.stopPrank();
    }

    function testFuzz_Revert_batchProcessDeposit_LengthMismatch_Ids(address creditor, uint8 length, uint8 lengthIds)
        public
    {
        // Given: Only "assetIds" has a different length.
        vm.assume(length != lengthIds);

        vm.prank(address(account));
        vm.expectRevert(RegistryErrors.LengthMismatch.selector);
        registry.batchProcessDeposit(creditor, new address[](length), new uint256[](lengthIds), new uint256[](length));
    }

    function testFuzz_Revert_batchProcessDeposit_LengthMismatch_Amounts(
        address creditor,
        uint8 length,
        uint8 lengthAmounts
    ) public {
        // Given: Only "amounts" has a different length.
        vm.assume(length != lengthAmounts);

        vm.prank(address(account));
        vm.expectRevert(RegistryErrors.LengthMismatch.selector);
        registry.batchProcessDeposit(
            creditor, new address[](length), new uint256[](length), new uint256[](lengthAmounts)
        );
    }

    function testFuzz_Revert_batchProcessDeposit_WithoutCreditor_NonAllowedAsset() public {
        address[] memory assetAddresses = new address[](2);
        assetAddresses[0] = address(mockERC20.token1);
        assetAddresses[1] = address(mockERC1155.sft1);

        uint256[] memory assetIds = new uint256[](2);
        assetIds[0] = 0;
        assetIds[1] = 2;

        uint256[] memory assetAmounts = new uint256[](2);
        assetAmounts[0] = 1;
        assetAmounts[1] = 1;

        vm.startPrank(address(account));
        vm.expectRevert(RegistryErrors.AssetNotAllowed.selector);
        registry.batchProcessDeposit(address(0), assetAddresses, assetIds, assetAmounts);
        vm.stopPrank();
    }

    function testFuzz_Revert_batchProcessDeposit_WithoutCreditor_AssetNotInReg(address asset) public {
        vm.assume(!registry.inRegistry(asset));

        address[] memory assetAddresses = new address[](1);
        assetAddresses[0] = asset;

        uint256[] memory assetIds = new uint256[](1);
        assetIds[0] = 0;

        uint256[] memory assetAmounts = new uint256[](1);
        assetAmounts[0] = 1;

        vm.startPrank(address(account));
        vm.expectRevert(bytes(""));
        registry.batchProcessDeposit(address(0), assetAddresses, assetIds, assetAmounts);
        vm.stopPrank();
    }

    function testFuzz_Revert_batchProcessDeposit_WithCreditor_ExposureNotSufficient(
        uint112 newMaxExposure,
        uint112 amount
    ) public {
        amount = uint112(bound(amount, 1, type(uint112).max));
        newMaxExposure = uint112(bound(newMaxExposure, 0, amount));

        vm.prank(users.riskManager);
        registry.setRiskParametersOfPrimaryAsset(
            address(creditorUsd), address(mockERC20.token1), 0, newMaxExposure, 0, 0
        );

        address[] memory assetAddresses = new address[](1);
        assetAddresses[0] = address(mockERC20.token1);

        uint256[] memory assetIds = new uint256[](1);
        assetIds[0] = 0;

        uint256[] memory assetAmounts = new uint256[](1);
        assetAmounts[0] = amount;

        vm.startPrank(address(account));
        vm.expectRevert(AssetModule.ExposureNotInLimits.selector);
        registry.batchProcessDeposit(address(creditorUsd), assetAddresses, assetIds, assetAmounts);
        vm.stopPrank();
    }

    function testFuzz_Revert_batchProcessDeposit_WithCreditor_AssetNotInReg(address asset) public {
        vm.assume(!registry.inRegistry(asset));

        address[] memory assetAddresses = new address[](1);
        assetAddresses[0] = asset;

        uint256[] memory assetIds = new uint256[](1);
        assetIds[0] = 0;

        uint256[] memory assetAmounts = new uint256[](1);
        assetAmounts[0] = 1;

        vm.startPrank(address(account));
        vm.expectRevert(bytes(""));
        registry.batchProcessDeposit(address(creditorUsd), assetAddresses, assetIds, assetAmounts);
        vm.stopPrank();
    }

    function testFuzz_Success_batchProcessDeposit_EmptyArrays(address creditor) public {
        // When: "batchProcessDeposit" is called with empty arrays.
        // Then: No Asset Module is called.
        vm.expectCall(address(erc20AM), abi.encodeWithSelector(AssetModule.processDirectDeposit.selector), 0);
        vm.prank(address(account));
        registry.batchProcessDeposit(creditor, new address[](0), new uint256[](0), new uint256[](0));
    }

    function testFuzz_Success_batchProcessDeposit_WithdrawPaused(uint112 amount) public {
        // Given: "exposure" is strictly smaller than "maxExposure".
        amount = uint112(bound(amount, 0, type(uint112).max - 1));

        // And: Withdrawals are paused, deposits are not paused.
        vm.warp(35 days);
        vm.prank(users.guardian);
        registry.pause();
        vm.prank(users.owner);
        registry.unpause(true, false);

        address[] memory assetAddresses = new address[](1);
        assetAddresses[0] = address(mockERC20.token1);

        uint256[] memory assetIds = new uint256[](1);

        uint256[] memory assetAmounts = new uint256[](1);
        assetAmounts[0] = amount;

        vm.prank(address(account));
        registry.batchProcessDeposit(address(creditorUsd), assetAddresses, assetIds, assetAmounts);

        bytes32 assetKey = bytes32(abi.encodePacked(uint96(0), address(mockERC20.token1)));
        (uint112 exposure,,,) = erc20AM.riskParams(address(creditorUsd), assetKey);
        assertEq(exposure, amount);
    }

    function testFuzz_Success_batchProcessDeposit_WithoutCreditor_ZeroAmounts(uint8 erc721Id) public {
        address[] memory assetAddresses = new address[](3);
        assetAddresses[0] = address(mockERC20.token1);
        assetAddresses[1] = address(mockERC721.nft1);
        assetAddresses[2] = address(mockERC1155.sft1);

        uint256[] memory assetIds = new uint256[](3);
        assetIds[0] = 0;
        assetIds[1] = erc721Id;
        assetIds[2] = 1;

        uint256[] memory assetAmounts = new uint256[](3);

        vm.prank(address(account));
        registry.batchProcessDeposit(address(0), assetAddresses, assetIds, assetAmounts);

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

    function testFuzz_Success_batchProcessDeposit_WithCreditor_ZeroAmounts(uint8 erc721Id) public {
        address[] memory assetAddresses = new address[](3);
        assetAddresses[0] = address(mockERC20.token1);
        assetAddresses[1] = address(mockERC721.nft1);
        assetAddresses[2] = address(mockERC1155.sft1);

        uint256[] memory assetIds = new uint256[](3);
        assetIds[0] = 0;
        assetIds[1] = erc721Id;
        assetIds[2] = 1;

        uint256[] memory assetAmounts = new uint256[](3);

        vm.prank(address(account));
        registry.batchProcessDeposit(address(creditorUsd), assetAddresses, assetIds, assetAmounts);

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

    function testFuzz_Success_batchProcessDeposit_WithoutCreditor_MultipleAssets(
        uint112 amountErc20,
        uint112 amountErc1155
    ) public {
        // Given: "exposure" is strictly smaller than "maxExposure".
        amountErc20 = uint112(bound(amountErc20, 0, type(uint112).max - 1));
        amountErc1155 = uint112(bound(amountErc1155, 0, type(uint112).max - 1));

        address[] memory assetAddresses = new address[](2);
        assetAddresses[0] = address(mockERC20.token1);
        assetAddresses[1] = address(mockERC1155.sft1);

        uint256[] memory assetIds = new uint256[](2);
        assetIds[0] = 0;
        assetIds[1] = 1;

        uint256[] memory assetAmounts = new uint256[](2);
        assetAmounts[0] = amountErc20;
        assetAmounts[1] = amountErc1155;

        vm.prank(address(account));
        registry.batchProcessDeposit(address(0), assetAddresses, assetIds, assetAmounts);

        bytes32 assetKey = bytes32(abi.encodePacked(uint96(0), address(mockERC20.token1)));
        (uint112 exposureErc20,,,) = erc20AM.riskParams(address(0), assetKey);
        assetKey = bytes32(abi.encodePacked(uint96(1), address(mockERC1155.sft1)));
        (uint112 exposureErc1155,,,) = floorERC1155AM.riskParams(address(0), assetKey);

        assertEq(exposureErc20, 0);
        assertEq(exposureErc1155, 0);
    }

    function testFuzz_Success_batchProcessDeposit_WithCreditor_SingleAsset(uint112 amount) public {
        // Given: "exposure" is strictly smaller than "maxExposure".
        amount = uint112(bound(amount, 0, type(uint112).max - 1));

        address[] memory assetAddresses = new address[](1);
        assetAddresses[0] = address(mockERC20.token1);

        uint256[] memory assetIds = new uint256[](1);
        assetIds[0] = 0;

        uint256[] memory assetAmounts = new uint256[](1);
        assetAmounts[0] = amount;

        vm.prank(address(account));
        registry.batchProcessDeposit(address(creditorUsd), assetAddresses, assetIds, assetAmounts);

        bytes32 assetKey = bytes32(abi.encodePacked(uint96(0), address(mockERC20.token1)));
        (uint112 exposure,,,) = erc20AM.riskParams(address(creditorUsd), assetKey);
        assertEq(exposure, amount);
    }

    function testFuzz_Success_batchProcessDeposit_WithCreditor_MultipleAssets(
        uint112 amountToken1,
        uint112 amountToken2
    ) public {
        // Given: "exposure" is strictly smaller than "maxExposure".
        amountToken1 = uint112(bound(amountToken1, 0, type(uint112).max - 1));
        amountToken2 = uint112(bound(amountToken2, 0, type(uint112).max - 1));

        address[] memory assetAddresses = new address[](2);
        assetAddresses[0] = address(mockERC20.token1);
        assetAddresses[1] = address(mockERC20.token2);

        uint256[] memory assetIds = new uint256[](2);
        assetIds[0] = 0;
        assetIds[1] = 0;

        uint256[] memory assetAmounts = new uint256[](2);
        assetAmounts[0] = amountToken1;
        assetAmounts[1] = amountToken2;

        vm.prank(address(account));
        registry.batchProcessDeposit(address(creditorUsd), assetAddresses, assetIds, assetAmounts);

        bytes32 assetKey = bytes32(abi.encodePacked(uint96(0), address(mockERC20.token1)));
        (uint112 exposureToken1,,,) = erc20AM.riskParams(address(creditorUsd), assetKey);
        assetKey = bytes32(abi.encodePacked(uint96(0), address(mockERC20.token2)));
        (uint112 exposureToken2,,,) = erc20AM.riskParams(address(creditorUsd), assetKey);

        assertEq(exposureToken1, amountToken1);
        assertEq(exposureToken2, amountToken2);
    }

    function testFuzz_Success_batchProcessDeposit_WithCreditor_EqualToMaxRecursiveCalls(
        address asset,
        uint96 assetId,
        uint8 numberOfUnderlyingAssets,
        uint112 amount
    ) public {
        // Given: A derived asset with "numberOfUnderlyingAssets" underlying assets.
        vm.assume(asset != address(mockERC20.token1));
        address[] memory underlyingAssets = new address[](numberOfUnderlyingAssets);
        for (uint256 i; i < numberOfUnderlyingAssets; ++i) {
            underlyingAssets[i] = address(mockERC20.token1);
        }
        derivedAM.addAsset(asset, assetId, underlyingAssets, new uint256[](numberOfUnderlyingAssets));
        derivedAM.setUnderlyingAssetsAmounts(new uint256[](numberOfUnderlyingAssets));
        registry.setAssetModule(asset, address(derivedAM));

        // And: "maxRecursiveCalls" is equal to the calls for the asset and its underlying assets.
        vm.startPrank(users.riskManager);
        registry.setRiskParametersOfDerivedAM(address(creditorUsd), address(derivedAM), type(uint112).max, 0);
        registry.setRiskParameters(address(creditorUsd), 0, 15 minutes, uint64(numberOfUnderlyingAssets) + 1);
        vm.stopPrank();

        address[] memory assetAddresses = new address[](1);
        assetAddresses[0] = asset;

        uint256[] memory assetIds = new uint256[](1);
        assetIds[0] = assetId;

        uint256[] memory assetAmounts = new uint256[](1);
        assetAmounts[0] = amount;

        vm.prank(address(account));
        registry.batchProcessDeposit(address(creditorUsd), assetAddresses, assetIds, assetAmounts);

        (uint128 exposure,) =
            derivedAM.getAssetExposureLast(address(creditorUsd), derivedAM.getKeyFromAsset(asset, assetId));
        assertEq(exposure, amount);
    }

    function testFuzz_Success_batchProcessDeposit_directCall(uint112 amountToken2) public {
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

        bytes32 assetKey = bytes32(abi.encodePacked(uint96(0), address(mockERC20.token2)));
        (uint112 newExposure,,,) = erc20AM.riskParams(address(creditorUsd), assetKey);

        assertEq(newExposure, amountToken2);
    }

    function testFuzz_Success_batchProcessDeposit_SequencerDown(uint112 amount, uint256 startedAt) public {
        // Given: "exposure" is strictly smaller than "maxExposure".
        amount = uint112(bound(amount, 0, type(uint112).max - 1));

        // And: An Account with a Creditor and without open position.
        vm.prank(users.accountOwner);
        account.openMarginAccount(address(creditorStable1));

        // And: Sequencer is down.
        sequencerUptimeOracle.setLatestRoundData(1, startedAt);

        address[] memory assetAddresses = new address[](1);
        assetAddresses[0] = address(mockERC20.token1);

        uint256[] memory assetIds = new uint256[](1);

        uint256[] memory assetAmounts = new uint256[](1);
        assetAmounts[0] = amount;

        // When: The owner deposits in the Account.
        mockERC20.token1.mint(users.accountOwner, amount);
        vm.startPrank(users.accountOwner);
        mockERC20.token1.approve(address(account), amount);
        account.deposit(assetAddresses, assetIds, assetAmounts);
        vm.stopPrank();

        // Then: The exposure is updated.
        bytes32 assetKey = bytes32(abi.encodePacked(uint96(0), address(mockERC20.token1)));
        (uint112 exposure,,,) = erc20AM.riskParams(address(creditorStable1), assetKey);
        assertEq(exposure, amount);
    }
}
