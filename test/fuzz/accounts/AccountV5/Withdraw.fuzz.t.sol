/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { AccountErrors } from "../../../../src/libraries/Errors.sol";
import { AccountsGuard } from "../../../../src/accounts/helpers/AccountsGuard.sol";
import { AccountV5 } from "../../../../src/accounts/AccountV5.sol";
import { AccountV5_Fuzz_Test } from "./_AccountV5.fuzz.t.sol";
import { AccountV5Extension } from "../../../utils/extensions/AccountV5Extension.sol";
import { AssetModuleMock } from "../../../utils/mocks/asset-modules/AssetModuleMock.sol";
import { BitPackingLib } from "../../../../src/libraries/BitPackingLib.sol";
import { ERC721Mock } from "../../../utils/mocks/tokens/ERC721Mock.sol";
import { RegistryErrors } from "../../../../src/libraries/Errors.sol";
import { stdError } from "../../../../lib/forge-std/src/StdError.sol";
import { StdStorage, stdStorage } from "../../../../lib/forge-std/src/Test.sol";

/**
 * @notice Fuzz tests for the function "withdraw" of contract "AccountV5".
 */
// forge-lint: disable-next-item(unsafe-typecast)
contract Withdraw_AccountV5_Fuzz_Test is AccountV5_Fuzz_Test {
    using stdStorage for StdStorage;
    /* ///////////////////////////////////////////////////////////////
                              SETUP
    /////////////////////////////////////////////////////////////// */

    function setUp() public override {
        AccountV5_Fuzz_Test.setUp();

        // Given: Creditor is set.
        openMarginAccount();
    }

    /*//////////////////////////////////////////////////////////////
                              TESTS
    //////////////////////////////////////////////////////////////*/
    function testFuzz_Revert_withdraw_NonOwner(
        address nonOwner,
        address[] calldata assetAddresses,
        uint256[] calldata assetIds,
        uint256[] calldata assetAmounts
    ) public {
        vm.assume(nonOwner != users.accountOwner);

        vm.prank(nonOwner);
        vm.expectRevert(AccountErrors.OnlyOwner.selector);
        accountExtension.withdraw(assetAddresses, assetIds, assetAmounts);
    }

    function testFuzz_Revert_withdraw_Reentered(
        address[] calldata assetAddresses,
        uint256[] calldata assetIds,
        uint256[] calldata assetAmounts
    ) public {
        // Reentrancy guard is in locked state.
        accountsGuard.setAccount(address(1));

        // Should revert if the Account is in an auction.
        vm.startPrank(users.accountOwner);
        vm.expectRevert(AccountsGuard.Reentered.selector);
        accountExtension.withdraw(assetAddresses, assetIds, assetAmounts);
        vm.stopPrank();
    }

    function testFuzz_Revert_withdraw_InAuction(
        address[] calldata assetAddresses,
        uint256[] calldata assetIds,
        uint256[] calldata assetAmounts
    ) public {
        // Will set "inAuction" to true.
        accountExtension.setInAuction();

        // Should revert if the Account is in an auction.
        vm.startPrank(users.accountOwner);
        vm.expectRevert(AccountErrors.AccountInAuction.selector);
        accountExtension.withdraw(assetAddresses, assetIds, assetAmounts);
        vm.stopPrank();
    }

    function testFuzz_Revert_withdraw_LengthOfListDoesNotMatch(uint8 addrLen, uint8 idLen, uint8 amountLen) public {
        vm.assume((addrLen != idLen && addrLen != amountLen));

        address[] memory assetAddresses = new address[](addrLen);
        for (uint256 i; i < addrLen; ++i) {
            assetAddresses[i] = address(uint160(i));
        }

        uint256[] memory assetIds = new uint256[](idLen);
        for (uint256 j; j < idLen; j++) {
            assetIds[j] = j;
        }

        uint256[] memory assetAmounts = new uint256[](amountLen);
        for (uint256 k; k < amountLen; k++) {
            assetAmounts[k] = k;
        }

        vm.startPrank(users.accountOwner);
        vm.expectRevert(RegistryErrors.LengthMismatch.selector);
        accountExtension.withdraw(assetAddresses, assetIds, assetAmounts);
        vm.stopPrank();
    }

    function testFuzz_Revert_withdraw_ERC20WithId(uint256 id, uint112 amount) public {
        amount = uint112(bound(amount, 1, type(uint112).max - 1));
        id = bound(id, 1, type(uint256).max);

        address[] memory assetAddresses = new address[](1);
        assetAddresses[0] = address(mockERC20.token1);

        uint256[] memory assetIds = new uint256[](1);
        assetIds[0] = id;

        uint256[] memory assetAmounts = new uint256[](1);
        assetAmounts[0] = amount;

        vm.startPrank(users.accountOwner);
        vm.expectRevert(AccountErrors.InvalidERC20Id.selector);
        accountExtension.withdraw(assetAddresses, assetIds, assetAmounts);
        vm.stopPrank();
    }

    function testFuzz_Revert_withdraw_ERC721WithAmount(uint8 id, uint112 amount) public {
        amount = uint112(bound(amount, 2, type(uint112).max - 1));

        address[] memory assetAddresses = new address[](1);
        assetAddresses[0] = address(mockERC721.nft1);

        uint256[] memory assetIds = new uint256[](1);
        assetIds[0] = id;

        uint256[] memory assetAmounts = new uint256[](1);
        assetAmounts[0] = amount;

        vm.startPrank(users.accountOwner);
        vm.expectRevert(AccountErrors.InvalidERC721Amount.selector);
        accountExtension.withdraw(assetAddresses, assetIds, assetAmounts);
        vm.stopPrank();
    }

    function testFuzz_Revert_withdraw_UnknownAssetType(uint96 assetType) public {
        assetType = uint96(bound(assetType, 4, type(uint96).max));

        vm.startPrank(users.owner);
        AssetModuleMock assetModule = new AssetModuleMock(users.owner, address(registry), assetType);
        registry.addAssetModule(address(assetModule));
        vm.stopPrank();
        registry.setAssetInformation(address(mockERC20.token1), assetType, address(assetModule));

        address[] memory assetAddresses = new address[](1);
        assetAddresses[0] = address(mockERC20.token1);

        uint256[] memory assetIds = new uint256[](1);
        assetIds[0] = 0;

        uint256[] memory assetAmounts = new uint256[](1);
        assetAmounts[0] = 1;

        vm.startPrank(users.accountOwner);
        vm.expectRevert(AccountErrors.UnknownAssetType.selector);
        accountExtension.withdraw(assetAddresses, assetIds, assetAmounts);
        vm.stopPrank();
    }

    function testFuzz_Revert_withdraw_MoreThanMaxExposure(uint256 amountWithdraw, uint112 maxExposure) public {
        amountWithdraw = bound(amountWithdraw, uint256(maxExposure) + 1, type(uint256).max);

        vm.startPrank(users.riskManager);
        registry.setRiskParametersOfPrimaryAsset(address(creditorUsd), address(mockERC20.token1), 0, maxExposure, 0, 0);

        address[] memory assetAddresses = new address[](1);
        assetAddresses[0] = address(mockERC20.token1);

        uint256[] memory assetIds = new uint256[](1);
        assetIds[0] = 0;

        uint256[] memory assetAmounts = new uint256[](1);
        assetAmounts[0] = amountWithdraw;

        vm.startPrank(users.accountOwner);
        vm.expectRevert(stdError.arithmeticError);
        accountExtension.withdraw(assetAddresses, assetIds, assetAmounts);
        vm.stopPrank();
    }

    function testFuzz_Revert_withdraw_WithoutCreditor_UnknownAsset(address asset, uint256 id, uint256 amount) public {
        vm.prank(users.accountOwner);
        accountExtension.closeMarginAccount();

        vm.assume(!registry.inRegistry(asset));

        address[] memory assetAddresses = new address[](1);
        assetAddresses[0] = asset;

        uint256[] memory assetIds = new uint256[](1);
        assetIds[0] = id;

        uint256[] memory assetAmounts = new uint256[](1);
        assetAmounts[0] = amount;

        vm.startPrank(users.accountOwner);
        vm.expectRevert(RegistryErrors.UnknownAsset.selector);
        accountExtension.withdraw(assetAddresses, assetIds, assetAmounts);
        vm.stopPrank();
    }

    function testFuzz_Revert_withdraw_WithCreditor_UnknownAsset(address asset, uint256 id, uint256 amount) public {
        vm.assume(!registry.inRegistry(asset));

        amount = bound(amount, 1, type(uint256).max);

        address[] memory assetAddresses = new address[](1);
        assetAddresses[0] = asset;

        uint256[] memory assetIds = new uint256[](1);
        assetIds[0] = id;

        uint256[] memory assetAmounts = new uint256[](1);
        assetAmounts[0] = amount;

        vm.startPrank(users.accountOwner);
        vm.expectRevert(bytes(""));
        accountExtension.withdraw(assetAddresses, assetIds, assetAmounts);
        vm.stopPrank();
    }

    function testFuzz_Revert_withdraw_UnknownAsset_OneERC721Deposited() public {
        // Given: two ERC721.
        mockERC721.nft1.mint(users.accountOwner, 100);
        mockERC721.nft1.mint(users.accountOwner, 101);

        // And: "accountOwner" deposits exactly one nft.
        address[] memory assetAddresses = new address[](1);
        assetAddresses[0] = address(mockERC721.nft1);

        uint256[] memory assetIds = new uint256[](1);
        assetIds[0] = 100;

        uint256[] memory assetAmounts = new uint256[](1);
        assetAmounts[0] = 1;

        vm.startPrank(users.accountOwner);
        mockERC721.nft1.approve(address(accountExtension), 100);
        accountExtension.deposit(assetAddresses, assetIds, assetAmounts);
        vm.stopPrank();

        // And: "accountOwner" transfers second nft directly to account without a deposit.
        vm.prank(users.accountOwner);
        mockERC721.nft1.safeTransferFrom(users.accountOwner, address(accountExtension), 101);

        // When: "accountOwner" withdraws the second nft.
        // Then: Transaction should revert with AccountErrors.UnknownAsset.selector.
        assetIds[0] = 101;
        vm.startPrank(users.accountOwner);
        vm.expectRevert(AccountErrors.UnknownAsset.selector);
        accountExtension.withdraw(assetAddresses, assetIds, assetAmounts);
        vm.stopPrank();
    }

    function testFuzz_Revert_withdraw_UnknownAsset_OtherERC721Deposited(
        bool nft1Deposited,
        bool sameContract,
        uint8 depositedId,
        uint8 withdrawnId
    ) public {
        // Given: The Account did not deposit the ERC721, but one with a different contract or id.
        if (sameContract) vm.assume(depositedId != withdrawnId);
        else withdrawnId = depositedId;
        vm.prank(users.accountOwner);
        accountExtension.closeMarginAccount();
        vm.prank(users.owner);
        floorERC721AM.addAsset(
            address(mockERC721.nft2), 0, 999, BitPackingLib.pack(BA_TO_QA_SINGLE, oracleToken1ToUsdArr)
        );
        ERC721Mock deposited = nft1Deposited ? mockERC721.nft1 : mockERC721.nft2;
        address[] memory assetAddresses = new address[](1);
        assetAddresses[0] = address(deposited);
        uint256[] memory assetIds = new uint256[](1);
        assetIds[0] = depositedId;
        uint256[] memory assetAmounts = new uint256[](1);
        assetAmounts[0] = 1;
        deposited.mint(users.accountOwner, depositedId);
        vm.startPrank(users.accountOwner);
        deposited.approve(address(accountExtension), depositedId);
        accountExtension.deposit(assetAddresses, assetIds, assetAmounts);
        vm.stopPrank();

        // And: The ERC721 is transferred to the Account without a deposit.
        ERC721Mock withdrawn = nft1Deposited == sameContract ? mockERC721.nft1 : mockERC721.nft2;
        withdrawn.mint(address(accountExtension), withdrawnId);

        // When: accountOwner withdraws the ERC721.
        // Then: It reverts.
        assetAddresses[0] = address(withdrawn);
        assetIds[0] = withdrawnId;
        vm.prank(users.accountOwner);
        vm.expectRevert(AccountErrors.UnknownAsset.selector);
        accountExtension.withdraw(assetAddresses, assetIds, assetAmounts);
    }

    function testFuzz_Revert_withdraw_UnknownAsset_NotOneERC721Deposited(uint8 arrLength) public {
        // Given: two ERC721.
        mockERC721.nft1.mint(users.accountOwner, 100);
        mockERC721.nft1.mint(users.accountOwner, 101);

        // Given: At least one nft of same collection is deposited in other account.
        // (otherwise processWithdrawal underflows when arrLength is 0: account didn't deposit any nfts yet).
        AccountV5Extension account2 = new AccountV5Extension(address(factory), address(accountsGuard), address(0));
        stdstore.target(address(factory))
            .sig(factory.isAccount.selector)
            .with_key(address(account2))
            .checked_write(true);
        vm.prank(address(factory));
        account2.initialize(users.accountOwner, address(registry), address(creditorStable1));

        address[] memory assetAddresses = new address[](1);
        uint256[] memory assetIds = new uint256[](1);
        uint256[] memory assetAmounts = new uint256[](1);
        assetAddresses[0] = address(mockERC721.nft1);
        assetIds[0] = 100;
        assetAmounts[0] = 1;

        vm.startPrank(users.accountOwner);
        mockERC721.nft1.approve(address(account2), 100);
        account2.deposit(assetAddresses, assetIds, assetAmounts);
        vm.stopPrank();

        // Given: "accountOwner" deposits a number of nfts different from 1 in first account.
        arrLength = uint8(bound(arrLength, 0, accountExtension.ASSET_LIMIT() - 1));
        vm.assume(arrLength != 1);

        assetAddresses = new address[](arrLength);
        assetIds = new uint256[](arrLength);
        assetAmounts = new uint256[](arrLength);
        (assetAddresses, assetIds, assetAmounts,) = generateErc721DepositList(arrLength);
        vm.startPrank(users.accountOwner);
        mockERC721.nft1.setApprovalForAll(address(accountExtension), true);
        accountExtension.deposit(assetAddresses, assetIds, assetAmounts);
        vm.stopPrank();

        // And: "accountOwner" transfers a different nft directly to account without a deposit.
        vm.prank(users.accountOwner);
        mockERC721.nft1.safeTransferFrom(users.accountOwner, address(accountExtension), 101);

        // When: "accountOwner" withdraws the wrongly transferred nft.
        // Then: Transaction should revert with AccountErrors.UnknownAsset.selector.
        assetAddresses = new address[](1);
        assetIds = new uint256[](1);
        assetAmounts = new uint256[](1);
        assetAddresses[0] = address(mockERC721.nft1);
        assetIds[0] = 101;
        assetAmounts[0] = 1;
        vm.startPrank(users.accountOwner);
        vm.expectRevert(AccountErrors.UnknownAsset.selector);
        accountExtension.withdraw(assetAddresses, assetIds, assetAmounts);
        vm.stopPrank();
    }

    function testFuzz_Revert_withdraw_ERC1155_AboveStoredBalance(uint112 storedAmount, uint256 withdrawAmount) public {
        // Given: An Account with an ERC1155.
        storedAmount = uint112(bound(storedAmount, 0, type(uint112).max - 1));
        address[] memory assetAddresses = new address[](1);
        assetAddresses[0] = address(mockERC1155.sft1);
        uint256[] memory assetIds = new uint256[](1);
        assetIds[0] = 1;
        uint256[] memory assetAmounts = new uint256[](1);
        assetAmounts[0] = storedAmount;
        mockERC1155.sft1.mint(users.accountOwner, 1, storedAmount);
        approveAllAssets();
        vm.prank(users.accountOwner);
        accountExtension.deposit(assetAddresses, assetIds, assetAmounts);

        // And: The withdrawn amount is in the Account, but only partially deposited.
        assetAmounts[0] = bound(withdrawAmount, uint256(storedAmount) + 1, type(uint256).max);
        mockERC1155.sft1.mint(address(accountExtension), 1, assetAmounts[0] - storedAmount);

        // When: accountOwner withdraws the asset.
        // Then: It reverts.
        vm.prank(users.accountOwner);
        vm.expectRevert(stdError.arithmeticError);
        accountExtension.withdraw(assetAddresses, assetIds, assetAmounts);
    }

    function testFuzz_Revert_withdraw_WithDebt_UnsufficientCollateral(
        uint256 debt,
        uint112 collateralValueInitial,
        uint256 collateralValueDecrease,
        uint256 minimumMargin
    ) public {
        // Test-case: With debt.
        debt = bound(debt, 1, type(uint256).max);

        // No overflow of Used Margin.
        minimumMargin = bound(
            minimumMargin, 0, type(uint256).max - debt < type(uint96).max ? type(uint256).max - debt : type(uint96).max
        );
        uint256 usedMargin = debt + minimumMargin;

        // "exposure" is strictly smaller than "maxExposure".
        collateralValueInitial = uint112(bound(collateralValueInitial, 0, type(uint112).max - 1));

        // No underflow Withdrawal, test-case: Insufficient collateralValue after withdrawal.
        collateralValueDecrease = bound(
            collateralValueDecrease,
            collateralValueInitial > usedMargin ? collateralValueInitial - usedMargin + 1 : 0,
            collateralValueInitial
        );

        // Set minimumMargin
        accountExtension.setMinimumMargin(uint96(minimumMargin));

        // Mock initial debt.
        creditorStable1.setOpenPosition(address(accountExtension), debt);

        // Set Liquidation Value of assets (Liquidation value of token1 is 1:1 the amount of token1 tokens).
        depositErc20InAccount(accountExtension, mockERC20.stable1, collateralValueInitial);

        // When: "accountOwner" withdraws assets.
        // Then: Transaction should revert with AccountErrors.UnknownAsset.selector.
        address[] memory assetAddresses = new address[](1);
        assetAddresses[0] = address(mockERC20.stable1);
        uint256[] memory assetIds = new uint256[](1);
        assetIds[0] = 0;
        uint256[] memory assetAmounts = new uint256[](1);
        assetAmounts[0] = collateralValueDecrease;
        vm.prank(users.accountOwner);
        vm.expectRevert(AccountErrors.AccountUnhealthy.selector);
        accountExtension.withdraw(assetAddresses, assetIds, assetAmounts);
    }

    function testFuzz_Success_withdraw_Paused(uint112 initialAmount, uint112 withdrawAmount) public {
        // Given: An Account with an ERC20.
        initialAmount = uint112(bound(initialAmount, 1, type(uint112).max - 1));
        (address[] memory assetAddresses, uint256[] memory assetIds, uint256[] memory assetAmounts) =
            depositErc20InAccount(mockERC20.token1, initialAmount, users.accountOwner, address(accountExtension));

        // And: The Accounts Guard is paused.
        vm.prank(users.owner);
        accountsGuard.setPauseFlag(true);

        // When: accountOwner withdraws the asset.
        assetAmounts[0] = bound(withdrawAmount, 1, initialAmount);
        vm.prank(users.accountOwner);
        accountExtension.withdraw(assetAddresses, assetIds, assetAmounts);

        // Then: The asset is transferred.
        assertEq(mockERC20.token1.balanceOf(users.accountOwner), assetAmounts[0]);
        assertEq(accountExtension.getERC20Balances(address(mockERC20.token1)), initialAmount - assetAmounts[0]);
    }

    function testFuzz_Success_withdraw_NoDebt_WithoutCreditor_FullWithdrawal(
        uint112 erc20Amount,
        uint8 erc721Id,
        uint112 erc1155Amount,
        uint32 time
    ) public {
        vm.prank(users.accountOwner);
        accountExtension.closeMarginAccount();

        // Given: "exposure" is strictly smaller than "maxExposure".
        erc20Amount = uint112(bound(erc20Amount, 0, type(uint112).max - 1));
        erc1155Amount = uint112(bound(erc1155Amount, 0, type(uint112).max - 1));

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

        mintDepositAssets(erc20Amount, erc721Id, erc1155Amount);
        approveAllAssets();

        vm.prank(users.accountOwner);
        accountExtension.deposit(assetAddresses, assetIds, assetAmounts);

        vm.warp(time);

        // When: A user Fully withdraws assets.
        vm.prank(users.accountOwner);
        accountExtension.withdraw(assetAddresses, assetIds, assetAmounts);

        // Then: Asset arrays are properly updated.
        (uint256 erc20Length, uint256 erc721Length,, uint256 erc1155Length) = accountExtension.getLengths();

        assertEq(erc20Length, 0);
        assertEq(
            accountExtension.getERC20Balances(address(mockERC20.token1)),
            mockERC20.token1.balanceOf(address(accountExtension))
        );
        assertEq(accountExtension.getERC20Balances(address(mockERC20.token1)), 0);
        assertEq(mockERC20.token1.balanceOf(address(users.accountOwner)), erc20Amount);

        assertEq(erc721Length, 0);

        assertEq(erc1155Length, 0);
        assertEq(
            accountExtension.getERC1155Balances(address(mockERC1155.sft1), 1),
            mockERC1155.sft1.balanceOf(address(accountExtension), 1)
        );
        assertEq(accountExtension.getERC1155Balances(address(mockERC1155.sft1), 1), 0);
        assertEq(mockERC1155.sft1.balanceOf(address(users.accountOwner), 1), erc1155Amount);

        // And: lastActionTimestamp is updated.
        assertEq(accountExtension.lastActionTimestamp(), time);
    }

    function testFuzz_Success_withdraw_NoDebt_WithCreditor_FullWithdrawal(
        uint112 erc20Amount,
        uint8 erc721Id,
        uint112 erc1155Amount
    ) public {
        // Given: "exposure" is strictly smaller than "maxExposure".
        erc20Amount = uint112(bound(erc20Amount, 0, type(uint112).max - 1));
        erc1155Amount = uint112(bound(erc1155Amount, 0, type(uint112).max - 1));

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

        mintDepositAssets(erc20Amount, erc721Id, erc1155Amount);
        approveAllAssets();

        vm.prank(users.accountOwner);
        accountExtension.deposit(assetAddresses, assetIds, assetAmounts);

        // When: A user Fully withdraws assets.
        // Then: Correct events are emitted.
        uint256[] memory types = new uint256[](3);
        types[0] = 1;
        types[1] = 2;
        types[2] = 3;
        vm.expectEmit(address(accountExtension));
        emit AccountV5.Transfers(
            address(accountExtension), users.accountOwner, assetAddresses, assetIds, assetAmounts, types
        );
        vm.prank(users.accountOwner);
        accountExtension.withdraw(assetAddresses, assetIds, assetAmounts);

        // And: Asset arrays are properly updated.
        (uint256 erc20Length, uint256 erc721Length,, uint256 erc1155Length) = accountExtension.getLengths();

        assertEq(erc20Length, 0);
        assertEq(
            accountExtension.getERC20Balances(address(mockERC20.token1)),
            mockERC20.token1.balanceOf(address(accountExtension))
        );
        assertEq(accountExtension.getERC20Balances(address(mockERC20.token1)), 0);
        assertEq(mockERC20.token1.balanceOf(address(users.accountOwner)), erc20Amount);

        assertEq(erc721Length, 0);

        assertEq(erc1155Length, 0);
        assertEq(
            accountExtension.getERC1155Balances(address(mockERC1155.sft1), 1),
            mockERC1155.sft1.balanceOf(address(accountExtension), 1)
        );
        assertEq(accountExtension.getERC1155Balances(address(mockERC1155.sft1), 1), 0);
        assertEq(mockERC1155.sft1.balanceOf(address(users.accountOwner), 1), erc1155Amount);
    }

    function testFuzz_Success_withdraw_FullAmountOfOneAsset(
        uint256 length,
        uint256 offset,
        uint256 index,
        uint256[4] memory erc20Amounts,
        uint256[4] memory erc1155Amounts
    ) public {
        // Given: An Account with one or more ERC20, ERC721 and ERC1155 assets.
        length = bound(length, 1, 4);
        (address[] memory assetAddresses, uint256[] memory assetIds, uint256[] memory assetAmounts) =
            depositMultipleAssets(offset, erc20Amounts, erc1155Amounts, length);

        // When: accountOwner withdraws the full amount of one asset.
        index = bound(index, 0, assetAddresses.length - 1);
        {
            address[] memory withdrawAddresses = new address[](1);
            withdrawAddresses[0] = assetAddresses[index];
            uint256[] memory withdrawIds = new uint256[](1);
            withdrawIds[0] = assetIds[index];
            uint256[] memory withdrawAmounts = new uint256[](1);
            withdrawAmounts[0] = assetAmounts[index];
            vm.prank(users.accountOwner);
            accountExtension.withdraw(withdrawAddresses, withdrawIds, withdrawAmounts);
        }

        // Then: Only the withdrawn asset is removed from the Account.
        (address[] memory storedAddresses, uint256[] memory storedIds, uint256[] memory storedAmounts) =
            accountExtension.generateAssetData();
        assertEq(storedAddresses.length, assetAddresses.length - 1);
        for (uint256 i; i < assetAddresses.length; ++i) {
            uint256 matches;
            for (uint256 j; j < storedAddresses.length; ++j) {
                if (
                    storedAddresses[j] == assetAddresses[i] && storedIds[j] == assetIds[i]
                        && storedAmounts[j] == assetAmounts[i]
                ) ++matches;
            }
            assertEq(matches, i == index ? 0 : 1);
        }
    }

    function testFuzz_Success_withdraw_NoDebt_PartialWithdrawal(
        uint112 erc20InitialAmount,
        uint112 erc20WithdrawAmount,
        uint8 erc721Id,
        uint112 erc1155InitialAmount,
        uint112 erc1155WithdrawAmount
    ) public {
        // Given: "exposure" is strictly smaller than "maxExposure".
        erc20InitialAmount = uint112(bound(erc20InitialAmount, 0, type(uint112).max - 1));
        erc1155InitialAmount = uint112(bound(erc1155InitialAmount, 0, type(uint112).max - 1));

        // And: total deposit amounts are bigger than zero.
        erc20InitialAmount = uint112(bound(erc20InitialAmount, 1, type(uint112).max));
        erc1155InitialAmount = uint112(bound(erc1155InitialAmount, 1, type(uint112).max));
        // And: Assets don't underflow.
        erc20WithdrawAmount = uint112(bound(erc20WithdrawAmount, 0, erc20InitialAmount - 1));
        erc1155WithdrawAmount = uint112(bound(erc1155WithdrawAmount, 0, erc1155InitialAmount - 1));

        // Given: An initial state of the account with assets.
        address[] memory assetAddresses = new address[](3);
        assetAddresses[0] = address(mockERC20.token1);
        assetAddresses[1] = address(mockERC721.nft1);
        assetAddresses[2] = address(mockERC1155.sft1);

        uint256[] memory assetIds = new uint256[](3);
        assetIds[0] = 0;
        assetIds[1] = erc721Id;
        assetIds[2] = 1;

        uint256[] memory assetAmounts = new uint256[](3);
        assetAmounts[0] = erc20InitialAmount;
        assetAmounts[1] = 1;
        assetAmounts[2] = erc1155InitialAmount;

        mintDepositAssets(erc20InitialAmount, erc721Id, erc1155InitialAmount);
        approveAllAssets();

        vm.prank(users.accountOwner);
        accountExtension.deposit(assetAddresses, assetIds, assetAmounts);

        // When: "accountOwner" partially withdraws assets.
        assetAddresses = new address[](2);
        assetAddresses[0] = address(mockERC20.token1);
        assetAddresses[1] = address(mockERC1155.sft1);

        assetIds = new uint256[](2);
        assetIds[0] = 0;
        assetIds[1] = 1;

        assetAmounts = new uint256[](2);
        assetAmounts[0] = erc20WithdrawAmount;
        assetAmounts[1] = erc1155WithdrawAmount;

        // Then: Correct events are emitted.
        uint256[] memory types = new uint256[](2);
        types[0] = 1;
        types[1] = 3;
        vm.expectEmit(address(accountExtension));
        emit AccountV5.Transfers(
            address(accountExtension), users.accountOwner, assetAddresses, assetIds, assetAmounts, types
        );
        vm.prank(users.accountOwner);
        accountExtension.withdraw(assetAddresses, assetIds, assetAmounts);

        // And: Asset arrays are properly updated.
        (uint256 erc20Length, uint256 erc721Length,, uint256 erc1155Length) = accountExtension.getLengths();

        assertEq(erc20Length, 1);
        assertEq(
            accountExtension.getERC20Balances(address(mockERC20.token1)),
            mockERC20.token1.balanceOf(address(accountExtension))
        );
        assertEq(accountExtension.getERC20Balances(address(mockERC20.token1)), erc20InitialAmount - erc20WithdrawAmount);
        assertEq(mockERC20.token1.balanceOf(address(users.accountOwner)), erc20WithdrawAmount);

        assertEq(erc721Length, 1);
        assertEq(accountExtension.getERC721Stored(0), address(mockERC721.nft1));
        assertEq(accountExtension.getERC721TokenIds(0), erc721Id);

        assertEq(erc1155Length, 1);
        assertEq(accountExtension.getERC1155Stored(0), address(mockERC1155.sft1));
        assertEq(accountExtension.getERC1155TokenIds(0), 1);
        assertEq(
            accountExtension.getERC1155Balances(address(mockERC1155.sft1), 1),
            mockERC1155.sft1.balanceOf(address(accountExtension), 1)
        );
        assertEq(
            accountExtension.getERC1155Balances(address(mockERC1155.sft1), 1),
            erc1155InitialAmount - erc1155WithdrawAmount
        );
        assertEq(mockERC1155.sft1.balanceOf(address(users.accountOwner), 1), erc1155WithdrawAmount);
    }

    function testFuzz_Success_withdraw_ZeroAmount(uint112 erc20Amount, uint8 erc721Id, uint112 erc1155Amount) public {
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

        mintDepositAssets(erc20Amount, erc721Id, erc1155Amount);
        approveAllAssets();

        vm.prank(users.accountOwner);
        accountExtension.deposit(assetAddresses, assetIds, assetAmounts);

        // When: A user withdraws zero amounts.
        assetAmounts = new uint256[](3);
        vm.prank(users.accountOwner);
        accountExtension.withdraw(assetAddresses, assetIds, assetAmounts);

        // Then: Asset arrays are not updated.
        (uint256 erc20Length, uint256 erc721Length, uint256 erc721TokenIdsLength, uint256 erc1155Length) =
            accountExtension.getLengths();

        assertEq(erc20Length, 1);
        assertEq(
            accountExtension.getERC20Balances(address(mockERC20.token1)),
            mockERC20.token1.balanceOf(address(accountExtension))
        );
        assertEq(accountExtension.getERC20Balances(address(mockERC20.token1)), erc20Amount);

        assertEq(erc721Length, 1);
        assertEq(erc721TokenIdsLength, 1);
        assertEq(accountExtension.getERC721Stored(0), address(mockERC721.nft1));
        assertEq(accountExtension.getERC721TokenIds(0), erc721Id);

        assertEq(erc1155Length, 1);
        assertEq(accountExtension.getERC1155Stored(0), address(mockERC1155.sft1));
        assertEq(accountExtension.getERC1155TokenIds(0), 1);
        assertEq(
            accountExtension.getERC1155Balances(address(mockERC1155.sft1), 1),
            mockERC1155.sft1.balanceOf(address(accountExtension), 1)
        );
        assertEq(accountExtension.getERC1155Balances(address(mockERC1155.sft1), 1), erc1155Amount);
    }

    function testFuzz_Success_withdraw_WithDebt(
        uint256 debt,
        uint112 collateralValueInitial,
        uint256 collateralValueDecrease,
        uint256 minimumMargin
    ) public {
        // Test-case: With debt.
        // No overflow of Used Margin, and the used margin fits in the collateral value.
        minimumMargin = bound(minimumMargin, 0, type(uint96).max);
        debt = bound(debt, 1, type(uint112).max - 1 - minimumMargin);
        uint256 usedMargin = debt + minimumMargin;

        // "exposure" is strictly smaller than "maxExposure".
        collateralValueInitial = uint112(bound(collateralValueInitial, usedMargin, type(uint112).max - 1));

        // No underflow Withdrawal, test-case: Sufficient collateralValue after withdrawal.
        collateralValueDecrease = bound(collateralValueDecrease, 0, collateralValueInitial - usedMargin);

        // Set minimumMargin
        accountExtension.setMinimumMargin(uint96(minimumMargin));

        // Mock initial debt.
        creditorStable1.setOpenPosition(address(accountExtension), debt);

        // Set Liquidation Value of assets (Liquidation value of token1 is 1:1 the amount of token1 tokens).
        depositErc20InAccount(accountExtension, mockERC20.stable1, collateralValueInitial);

        // When: "accountOwner" withdraws assets.
        address[] memory assetAddresses = new address[](1);
        assetAddresses[0] = address(mockERC20.stable1);
        uint256[] memory assetIds = new uint256[](1);
        assetIds[0] = 0;
        uint256[] memory assetAmounts = new uint256[](1);
        assetAmounts[0] = collateralValueDecrease;
        vm.prank(users.accountOwner);
        accountExtension.withdraw(assetAddresses, assetIds, assetAmounts);

        // Then: Asset arrays are properly updated.
        (uint256 erc20Length,,,) = accountExtension.getLengths();

        assertEq(erc20Length, 1);
        assertEq(
            accountExtension.getERC20Balances(address(mockERC20.stable1)),
            mockERC20.stable1.balanceOf(address(accountExtension))
        );
        assertEq(
            accountExtension.getERC20Balances(address(mockERC20.stable1)),
            collateralValueInitial - collateralValueDecrease
        );
        assertEq(mockERC20.stable1.balanceOf(address(users.accountOwner)), collateralValueDecrease);
    }

    function testFuzz_Success_withdraw_EmptyArrays(uint112 erc20Amount, uint32 time) public {
        // Given: An Account with an ERC20.
        erc20Amount = uint112(bound(erc20Amount, 1, type(uint112).max - 1));
        depositErc20InAccount(mockERC20.token1, erc20Amount, users.accountOwner, address(accountExtension));
        vm.warp(time);

        // When: accountOwner withdraws no assets.
        vm.recordLogs();
        vm.prank(users.accountOwner);
        accountExtension.withdraw(new address[](0), new uint256[](0), new uint256[](0));

        // Then: No events are emitted.
        assertEq(vm.getRecordedLogs().length, 0);

        // And: The Account's asset accounting is unchanged.
        assertEq(accountExtension.getERC20Balances(address(mockERC20.token1)), erc20Amount);
        assertExposures(address(creditorStable1), erc20Amount, 0, 0);

        // And: lastActionTimestamp is updated.
        assertEq(accountExtension.lastActionTimestamp(), time);
    }
}
