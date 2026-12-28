/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { AccountErrors } from "../../../../src/libraries/Errors.sol";
import { AccountsGuard } from "../../../../src/accounts/helpers/AccountsGuard.sol";
import { AccountV5 } from "../../../../src/accounts/AccountV5.sol";
import { AccountV5_Fuzz_Test } from "./_AccountV5.fuzz.t.sol";
import { BitPackingLib } from "../../../../src/libraries/BitPackingLib.sol";
import { ERC20 } from "../../../../lib/solmate/src/tokens/ERC20.sol";
import { ERC721 } from "../../../../lib/solmate/src/tokens/ERC721.sol";
import { ERC721Mock } from "../../../utils/mocks/tokens/ERC721Mock.sol";
import { ERC1155 } from "../../../../lib/solmate/src/tokens/ERC1155.sol";
import { RevertingReceive } from "../../../utils/mocks/RevertingReceive.sol";

/**
 * @notice Fuzz tests for the function "skim" of contract "AccountV5".
 */
// forge-lint: disable-next-item(unsafe-typecast)
contract Skim_AccountV5_Fuzz_Test is AccountV5_Fuzz_Test {
    /* ///////////////////////////////////////////////////////////////
                            TEST CONTRACTS
    /////////////////////////////////////////////////////////////// */

    /* ///////////////////////////////////////////////////////////////
                              SETUP
    /////////////////////////////////////////////////////////////// */

    function setUp() public override {
        AccountV5_Fuzz_Test.setUp();
    }

    /*//////////////////////////////////////////////////////////////
                              TESTS
    //////////////////////////////////////////////////////////////*/
    function testFuzz_Revert_skim_NonOwner(address nonOwner, address asset, uint256 id, uint256 type_) public {
        vm.assume(nonOwner != users.accountOwner);

        vm.startPrank(nonOwner);
        vm.expectRevert(AccountErrors.OnlyOwner.selector);
        accountExtension.skim(asset, id, type_);
        vm.stopPrank();
    }

    function testFuzz_Revert_skim_Reentered(address asset, uint256 id, uint256 type_) public {
        // Reentrancy guard is in locked state.
        accountsGuard.setAccount(address(1));

        vm.startPrank(users.accountOwner);
        vm.expectRevert(AccountsGuard.Reentered.selector);
        accountExtension.skim(asset, id, type_);
        vm.stopPrank();
    }

    function testFuzz_Revert_skim_Receive(uint256 transferAmount) public {
        address revertingReceiver = address(new RevertingReceive());

        accountExtension.setOwner(revertingReceiver);

        uint256 balancePre = revertingReceiver.balance;

        // No overflow.
        transferAmount = bound(transferAmount, 0, type(uint256).max - balancePre);

        vm.deal(revertingReceiver, transferAmount);

        vm.prank(revertingReceiver);
        vm.expectRevert(RevertingReceive.TestError.selector);
        accountExtension.skim(address(0), 0, 0);
    }

    function testFuzz_Revert_skim_Type2_NotOwned(address holder, uint256 id) public {
        // Given: An ERC721 that is not owned by the Account.
        vm.assume(holder != address(0));
        vm.assume(holder != address(accountExtension));
        mockERC721.nft1.mint(holder, id);

        // When: accountOwner calls "skim" on the Account.
        // Then: It reverts.
        vm.prank(users.accountOwner);
        vm.expectRevert("WRONG_FROM");
        accountExtension.skim(address(mockERC721.nft1), id, 2);
    }

    function testFuzz_Revert_skim_UnknownAssetType(address asset, uint256 id, uint256 type_) public {
        vm.assume(asset != address(0));
        vm.assume(type_ < 1 || type_ > 3);

        vm.prank(users.accountOwner);
        vm.expectRevert(AccountErrors.UnknownAssetType.selector);
        accountExtension.skim(asset, id, type_);
    }

    function testFuzz_Success_skim_Paused(uint256 transferAmount) public {
        // Given: An ERC20 is transferred to the Account without a deposit.
        mockERC20.token1.mint(address(accountExtension), transferAmount);

        // And: The Accounts Guard is paused.
        vm.prank(users.owner);
        accountsGuard.setPauseFlag(true);

        // When: accountOwner calls "skim" on the Account.
        vm.prank(users.accountOwner);
        accountExtension.skim(address(mockERC20.token1), 0, 1);

        // Then: The ERC20 is transferred to accountOwner.
        assertEq(mockERC20.token1.balanceOf(users.accountOwner), transferAmount);
    }

    function testFuzz_Success_skim_Type1_NonZeroSkim(uint256 depositAmount, uint256 transferAmount, uint32 time)
        public
    {
        // Deposit ERC20.
        depositAmount = bound(depositAmount, 1, type(uint112).max - 1);
        transferAmount = bound(transferAmount, 1, type(uint256).max - depositAmount);

        depositErc20InAccount(mockERC20.token1, depositAmount, users.accountOwner, address(accountExtension));

        // Mint erc20 directly to account without proper deposit.
        mockERC20.token1.mint(address(accountExtension), transferAmount);

        vm.warp(time);

        vm.startPrank(users.accountOwner);
        vm.expectEmit(address(mockERC20.token1));
        emit ERC20.Transfer(address(accountExtension), users.accountOwner, transferAmount);
        vm.expectEmit(address(accountExtension));
        emit AccountV5.Skim(
            address(accountExtension), users.accountOwner, address(mockERC20.token1), 0, transferAmount, 1
        );
        accountExtension.skim(address(mockERC20.token1), 0, 1);
        vm.stopPrank();

        assertEq(
            accountExtension.getERC20Balances(address(mockERC20.token1)),
            mockERC20.token1.balanceOf(address(accountExtension))
        );
        assertEq(accountExtension.getERC20Balances(address(mockERC20.token1)), depositAmount);
        assertEq(mockERC20.token1.balanceOf(address(users.accountOwner)), transferAmount);

        assertEq(accountExtension.lastActionTimestamp(), time);
    }

    function testFuzz_Success_skim_Type1_NothingToSkim(uint256 depositAmount, uint32 time) public {
        // Deposit ERC20.
        depositAmount = bound(depositAmount, 1, type(uint112).max - 1);

        depositErc20InAccount(mockERC20.token1, depositAmount, users.accountOwner, address(accountExtension));

        vm.warp(time);

        vm.recordLogs();
        vm.prank(users.accountOwner);
        accountExtension.skim(address(mockERC20.token1), 0, 1);
        assertEq(vm.getRecordedLogs().length, 0);

        assertEq(
            accountExtension.getERC20Balances(address(mockERC20.token1)),
            mockERC20.token1.balanceOf(address(accountExtension))
        );
        assertEq(accountExtension.getERC20Balances(address(mockERC20.token1)), depositAmount);
        assertEq(mockERC20.token1.balanceOf(address(users.accountOwner)), 0);

        assertEq(accountExtension.lastActionTimestamp(), time);
    }

    function testFuzz_Success_skim_Type2_NoStoredAssets(uint256 id, uint32 time) public {
        // Given: An Account without stored ERC721 assets.
        (, uint256 erc721Length,,) = accountExtension.getLengths();
        assertEq(erc721Length, 0);

        // And: An ERC721 is transferred to the Account without a deposit.
        mockERC721.nft1.mint(address(accountExtension), id);
        vm.warp(time);

        // When: accountOwner calls "skim" on the Account.
        vm.expectEmit(address(accountExtension));
        emit AccountV5.Skim(address(accountExtension), users.accountOwner, address(mockERC721.nft1), id, 1, 2);
        vm.prank(users.accountOwner);
        accountExtension.skim(address(mockERC721.nft1), id, 2);

        // Then: The ERC721 is transferred to accountOwner.
        assertEq(mockERC721.nft1.ownerOf(id), users.accountOwner);

        // And: lastActionTimestamp is updated.
        assertEq(accountExtension.lastActionTimestamp(), time);
    }

    function testFuzz_Success_skim_Type2_NonZeroSkim(uint256 arrLength, uint32 time) public {
        // Deposit number of nfts.
        arrLength = bound(arrLength, 1, accountExtension.ASSET_LIMIT());

        address[] memory assetAddresses = new address[](arrLength);
        uint256[] memory assetIds = new uint256[](arrLength);
        uint256[] memory assetAmounts = new uint256[](arrLength);

        (assetAddresses, assetIds, assetAmounts,) = generateErc721DepositList(uint8(arrLength));
        vm.startPrank(users.accountOwner);
        mockERC721.nft1.setApprovalForAll(address(accountExtension), true);
        accountExtension.deposit(assetAddresses, assetIds, assetAmounts);
        vm.stopPrank();

        // Mint nft directly to account without proper deposit.
        mockERC721.nft1.mint(address(accountExtension), 100);

        vm.warp(time);

        vm.startPrank(users.accountOwner);
        vm.expectEmit(address(mockERC721.nft1));
        emit ERC721.Transfer(address(accountExtension), users.accountOwner, 100);
        vm.expectEmit(address(accountExtension));
        emit AccountV5.Skim(address(accountExtension), users.accountOwner, address(mockERC721.nft1), 100, 1, 2);
        accountExtension.skim(address(mockERC721.nft1), 100, 2);
        vm.stopPrank();

        (, uint256 erc721Length,,) = accountExtension.getLengths();
        assertEq(erc721Length, arrLength);
        assertEq(mockERC721.nft1.ownerOf(100), users.accountOwner);

        assertEq(accountExtension.lastActionTimestamp(), time);
    }

    function testFuzz_Success_skim_Type2_OtherERC721Stored(
        bool nft1Stored,
        bool sameContract,
        uint8 storedId,
        uint8 skimmedId
    ) public {
        // Given: An Account that stores an ERC721 with a different contract or id.
        if (sameContract) vm.assume(storedId != skimmedId);
        else skimmedId = storedId;
        vm.prank(users.accountOwner);
        accountExtension.closeMarginAccount();
        vm.prank(users.owner);
        floorERC721AM.addAsset(
            address(mockERC721.nft2), 0, 999, BitPackingLib.pack(BA_TO_QA_SINGLE, oracleToken1ToUsdArr)
        );
        ERC721Mock stored = nft1Stored ? mockERC721.nft1 : mockERC721.nft2;
        address[] memory assetAddresses = new address[](1);
        assetAddresses[0] = address(stored);
        uint256[] memory assetIds = new uint256[](1);
        assetIds[0] = storedId;
        uint256[] memory assetAmounts = new uint256[](1);
        assetAmounts[0] = 1;
        stored.mint(users.accountOwner, storedId);
        vm.startPrank(users.accountOwner);
        stored.approve(address(accountExtension), storedId);
        accountExtension.deposit(assetAddresses, assetIds, assetAmounts);
        vm.stopPrank();

        // And: An ERC721 is transferred to the Account without a deposit.
        ERC721Mock skimmed = nft1Stored == sameContract ? mockERC721.nft1 : mockERC721.nft2;
        skimmed.mint(address(accountExtension), skimmedId);

        // When: accountOwner calls "skim" on the Account.
        vm.prank(users.accountOwner);
        accountExtension.skim(address(skimmed), skimmedId, 2);

        // Then: Only the ERC721 that is not stored is transferred.
        assertEq(skimmed.ownerOf(skimmedId), users.accountOwner);
        assertEq(stored.ownerOf(storedId), address(accountExtension));
    }

    function testFuzz_Success_skim_Type2_NothingToSkim(uint256 arrLength, uint32 time) public {
        // Deposit number of nfts.
        arrLength = bound(arrLength, 1, accountExtension.ASSET_LIMIT());

        address[] memory assetAddresses = new address[](arrLength);
        uint256[] memory assetIds = new uint256[](arrLength);
        uint256[] memory assetAmounts = new uint256[](arrLength);

        (assetAddresses, assetIds, assetAmounts,) = generateErc721DepositList(uint8(arrLength));
        vm.startPrank(users.accountOwner);
        mockERC721.nft1.setApprovalForAll(address(accountExtension), true);
        accountExtension.deposit(assetAddresses, assetIds, assetAmounts);
        vm.stopPrank();

        vm.warp(time);

        vm.prank(users.accountOwner);
        accountExtension.skim(address(mockERC721.nft1), 10, 2);

        (, uint256 erc721Length,,) = accountExtension.getLengths();
        assertEq(erc721Length, arrLength);
        assertEq(mockERC721.nft1.ownerOf(10), address(accountExtension));

        assertEq(accountExtension.lastActionTimestamp(), time);
    }

    function testFuzz_Success_skim_Type3_NonZeroSkim(uint256 depositAmount, uint256 transferAmount, uint32 time)
        public
    {
        // Deposit ERC1155.
        depositAmount = bound(depositAmount, 1, type(uint112).max - 1);
        transferAmount = bound(transferAmount, 1, type(uint256).max - depositAmount);

        address[] memory assetAddresses = new address[](1);
        assetAddresses[0] = address(mockERC1155.sft1);

        uint256[] memory assetIds = new uint256[](1);
        assetIds[0] = 1;

        uint256[] memory assetAmounts = new uint256[](1);
        assetAmounts[0] = depositAmount;

        mockERC1155.sft1.mint(users.accountOwner, 1, depositAmount);
        vm.startPrank(users.accountOwner);
        mockERC1155.sft1.setApprovalForAll(address(accountExtension), true);
        accountExtension.deposit(assetAddresses, assetIds, assetAmounts);
        vm.stopPrank();

        // Mint erc1155 directly to account without proper deposit.
        mockERC1155.sft1.mint(address(accountExtension), 1, transferAmount);

        vm.warp(time);

        vm.startPrank(users.accountOwner);
        vm.expectEmit(address(mockERC1155.sft1));
        emit ERC1155.TransferSingle(
            address(accountExtension), address(accountExtension), users.accountOwner, 1, transferAmount
        );
        vm.expectEmit(address(accountExtension));
        emit AccountV5.Skim(
            address(accountExtension), users.accountOwner, address(mockERC1155.sft1), 1, transferAmount, 3
        );
        accountExtension.skim(address(mockERC1155.sft1), 1, 3);
        vm.stopPrank();

        (,,, uint256 erc1155Length) = accountExtension.getLengths();
        assertEq(erc1155Length, 1);
        assertEq(
            accountExtension.getERC1155Balances(address(mockERC1155.sft1), 1),
            mockERC1155.sft1.balanceOf(address(accountExtension), 1)
        );
        assertEq(accountExtension.getERC1155Balances(address(mockERC1155.sft1), 1), depositAmount);
        assertEq(mockERC1155.sft1.balanceOf(address(users.accountOwner), 1), transferAmount);

        assertEq(accountExtension.lastActionTimestamp(), time);
    }

    function testFuzz_Success_skim_Type3_NothingToSkim(uint256 depositAmount, uint32 time) public {
        // Deposit ERC1155.
        depositAmount = bound(depositAmount, 1, type(uint112).max - 1);

        address[] memory assetAddresses = new address[](1);
        assetAddresses[0] = address(mockERC1155.sft1);

        uint256[] memory assetIds = new uint256[](1);
        assetIds[0] = 1;

        uint256[] memory assetAmounts = new uint256[](1);
        assetAmounts[0] = depositAmount;

        mockERC1155.sft1.mint(users.accountOwner, 1, depositAmount);
        vm.startPrank(users.accountOwner);
        mockERC1155.sft1.setApprovalForAll(address(accountExtension), true);
        accountExtension.deposit(assetAddresses, assetIds, assetAmounts);
        vm.stopPrank();

        vm.warp(time);

        vm.recordLogs();
        vm.prank(users.accountOwner);
        accountExtension.skim(address(mockERC1155.sft1), 1, 3);
        assertEq(vm.getRecordedLogs().length, 0);

        (,,, uint256 erc1155Length) = accountExtension.getLengths();
        assertEq(erc1155Length, 1);
        assertEq(
            accountExtension.getERC1155Balances(address(mockERC1155.sft1), 1),
            mockERC1155.sft1.balanceOf(address(accountExtension), 1)
        );
        assertEq(accountExtension.getERC1155Balances(address(mockERC1155.sft1), 1), depositAmount);
        assertEq(mockERC1155.sft1.balanceOf(address(users.accountOwner), 1), 0);

        assertEq(accountExtension.lastActionTimestamp(), time);
    }

    function testFuzz_Success_skim_Ether_NonZeroSkim(uint256 transferAmount, uint32 time, uint256 type_) public {
        uint256 balancePre = users.accountOwner.balance;

        // No overflow.
        transferAmount = bound(transferAmount, 1, type(uint256).max - balancePre);

        vm.deal(address(accountExtension), transferAmount);

        vm.warp(time);

        vm.expectEmit(address(accountExtension));
        emit AccountV5.Skim(address(accountExtension), users.accountOwner, address(0), 0, transferAmount, type_);
        vm.prank(users.accountOwner);
        accountExtension.skim(address(0), 0, type_);

        uint256 balancePost = users.accountOwner.balance;

        assertEq(balancePost, balancePre + transferAmount);

        assertEq(accountExtension.lastActionTimestamp(), time);
    }

    function testFuzz_Success_skim_Ether_NothingToSkim(uint32 time, uint256 type_) public {
        uint256 balancePre = users.accountOwner.balance;

        vm.warp(time);

        vm.recordLogs();
        vm.prank(users.accountOwner);
        accountExtension.skim(address(0), 0, type_);
        assertEq(vm.getRecordedLogs().length, 0);

        uint256 balancePost = users.accountOwner.balance;
        assertEq(balancePost, balancePre);

        assertEq(accountExtension.lastActionTimestamp(), time);
    }
}
