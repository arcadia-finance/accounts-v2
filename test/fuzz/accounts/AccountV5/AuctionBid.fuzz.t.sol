/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { AccountErrors } from "../../../../src/libraries/Errors.sol";
import { AccountsGuard } from "../../../../src/accounts/helpers/AccountsGuard.sol";
import { AccountV5_Fuzz_Test } from "./_AccountV5.fuzz.t.sol";
import { AssetModuleMock } from "../../../utils/mocks/asset-modules/AssetModuleMock.sol";
import { BitPackingLib } from "../../../../src/libraries/BitPackingLib.sol";
import { GuardianErrors } from "../../../../src/libraries/Errors.sol";
import { RegistryErrors } from "../../../../src/libraries/Errors.sol";
import { stdError } from "../../../../lib/forge-std/src/StdError.sol";

/**
 * @notice Fuzz tests for the "auctionBid" of contract "AccountV5".
 */
// forge-lint: disable-next-item(unsafe-typecast)
contract AuctionBid_AccountV5_Fuzz_Test is AccountV5_Fuzz_Test {
    /* ///////////////////////////////////////////////////////////////
                              SETUP
    /////////////////////////////////////////////////////////////// */

    function setUp() public override {
        AccountV5_Fuzz_Test.setUp();
    }

    /*//////////////////////////////////////////////////////////////
                              TESTS
    //////////////////////////////////////////////////////////////*/

    function testFuzz_Revert_auctionBid_NonLiquidator(
        address nonLiquidator,
        address bidder,
        address[] calldata assetAddresses,
        uint256[] calldata assetIds,
        uint256[] calldata assetAmounts
    ) public {
        vm.assume(nonLiquidator != accountExtension.liquidator());

        vm.prank(nonLiquidator);
        vm.expectRevert(AccountErrors.OnlyLiquidator.selector);
        accountExtension.auctionBid(assetAddresses, assetIds, assetAmounts, bidder);
    }

    function testFuzz_Revert_auctionBid_Reentered(
        address bidder,
        address[] calldata assetAddresses,
        uint256[] calldata assetIds,
        uint256[] calldata assetAmounts
    ) public {
        // Reentrancy guard is in locked state.
        accountsGuard.setAccount(address(1));

        vm.prank(accountExtension.liquidator());
        vm.expectRevert(AccountsGuard.Reentered.selector);
        accountExtension.auctionBid(assetAddresses, assetIds, assetAmounts, bidder);
    }

    function testFuzz_Revert_auctionBid_LengthMismatch_AssetAmounts(address bidder, uint8 amountsLength) public {
        // Given: The asset amounts have a different length than the asset addresses.
        vm.assume(amountsLength != 2);
        address[] memory assetAddresses = new address[](2);
        assetAddresses[0] = address(mockERC20.token1);
        assetAddresses[1] = address(mockERC20.token2);
        uint256[] memory assetIds = new uint256[](2);
        uint256[] memory assetAmounts = new uint256[](amountsLength);

        // When: Calling auctionBid().
        // Then: It reverts.
        vm.prank(accountExtension.liquidator());
        vm.expectRevert(AccountErrors.LengthMismatch.selector);
        accountExtension.auctionBid(assetAddresses, assetIds, assetAmounts, bidder);
    }

    function testFuzz_Revert_auctionBid_LengthMismatch_AssetIds(address bidder, uint8 idsLength) public {
        // Given: The asset ids have a different length than the asset addresses.
        vm.assume(idsLength != 2);
        address[] memory assetAddresses = new address[](2);
        assetAddresses[0] = address(mockERC20.token1);
        assetAddresses[1] = address(mockERC20.token2);
        uint256[] memory assetIds = new uint256[](idsLength);
        uint256[] memory assetAmounts = new uint256[](2);

        // When: Calling auctionBid().
        // Then: It reverts.
        vm.prank(accountExtension.liquidator());
        vm.expectRevert(AccountErrors.LengthMismatch.selector);
        accountExtension.auctionBid(assetAddresses, assetIds, assetAmounts, bidder);
    }

    function testFuzz_Revert_auctionBid_UnknownAsset(
        address bidder,
        address asset,
        uint256 assetId,
        uint256 assetAmount
    ) public {
        vm.assume(!registry.inRegistry(asset));

        // Given: An initial state of the account with assets.
        address[] memory assetAddresses = new address[](1);
        assetAddresses[0] = asset;

        uint256[] memory assetIds = new uint256[](1);
        assetIds[0] = assetId;

        uint256[] memory assetAmounts = new uint256[](1);
        assetAmounts[0] = assetAmount;

        vm.prank(accountExtension.liquidator());
        vm.expectRevert(RegistryErrors.UnknownAsset.selector);
        accountExtension.auctionBid(assetAddresses, assetIds, assetAmounts, bidder);
    }

    function testFuzz_Revert_auctionBid_UnknownAssetType(address bidder, uint96 assetType) public {
        assetType = uint96(bound(assetType, 3 + 1, type(uint96).max));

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

        vm.prank(accountExtension.liquidator());
        vm.expectRevert(AccountErrors.UnknownAssetType.selector);
        accountExtension.auctionBid(assetAddresses, assetIds, assetAmounts, bidder);
    }

    function testFuzz_Revert_auctionBid_Paused(
        address bidder,
        uint112 erc20Amount,
        uint8 erc721Id,
        uint112 erc1155Amount,
        uint256[3] memory bidAmounts
    ) public {
        // Given: An Account with an ERC20, an ERC721 and an ERC1155.
        erc20Amount = uint112(bound(erc20Amount, 1, type(uint112).max - 1));
        erc1155Amount = uint112(bound(erc1155Amount, 1, type(uint112).max - 1));
        (address[] memory assetAddresses, uint256[] memory assetIds, uint256[] memory assetAmounts) =
            depositAllAssetTypes(erc20Amount, erc721Id, erc1155Amount);
        assetAmounts[0] = bidAmounts[0];
        assetAmounts[1] = bidAmounts[1];
        assetAmounts[2] = bidAmounts[2];

        // And: Withdrawals are paused in the Registry.
        vm.warp(35 days);
        vm.prank(users.guardian);
        registry.pause();

        // When: Calling auctionBid().
        // Then: It reverts.
        vm.prank(accountExtension.liquidator());
        vm.expectRevert(GuardianErrors.FunctionIsPaused.selector);
        accountExtension.auctionBid(assetAddresses, assetIds, assetAmounts, bidder);
    }

    function testFuzz_Revert_auctionBid_InvalidERC20Id(
        address bidder,
        uint112 erc20Amount,
        uint256 bidAmount,
        uint256 assetId
    ) public {
        // Given: An Account with an ERC20.
        erc20Amount = uint112(bound(erc20Amount, 1, type(uint112).max - 1));
        (address[] memory assetAddresses, uint256[] memory assetIds, uint256[] memory assetAmounts) =
            depositErc20InAccount(mockERC20.token1, erc20Amount, users.accountOwner, address(accountExtension));

        // And: The bid has a non-zero amount and a non-zero id for the ERC20.
        assetAmounts[0] = bound(bidAmount, 1, type(uint256).max);
        assetIds[0] = bound(assetId, 1, type(uint256).max);

        // When: Calling auctionBid().
        // Then: It reverts.
        vm.prank(accountExtension.liquidator());
        vm.expectRevert(AccountErrors.InvalidERC20Id.selector);
        accountExtension.auctionBid(assetAddresses, assetIds, assetAmounts, bidder);
    }

    function testFuzz_Revert_auctionBid_NonDepositedErc721(address bidder, uint8 erc721Id) public {
        // Mint nft directly to account without proper deposit.
        mockERC721.nft1.mint(address(accountExtension), erc721Id);

        address[] memory assetAddresses = new address[](1);
        assetAddresses[0] = address(mockERC721.nft1);

        uint256[] memory assetIds = new uint256[](1);
        assetIds[0] = erc721Id;

        uint256[] memory assetAmounts = new uint256[](1);
        assetAmounts[0] = 1;

        vm.prank(accountExtension.liquidator());
        vm.expectRevert(AccountErrors.UnknownAsset.selector);
        accountExtension.auctionBid(assetAddresses, assetIds, assetAmounts, bidder);
    }

    function testFuzz_Revert_auctionBid_DuplicateAsset_AboveBalance(
        uint112 erc20Amount,
        uint8 erc721Id,
        uint112 erc1155Amount,
        uint256 index,
        uint256[2] memory bidAmounts
    ) public {
        // Given: An Account with an ERC20, an ERC721 and an ERC1155.
        erc20Amount = uint112(bound(erc20Amount, 1, type(uint112).max - 1));
        erc1155Amount = uint112(bound(erc1155Amount, 1, type(uint112).max - 1));
        (address[] memory assetAddresses, uint256[] memory assetIds, uint256[] memory assetAmounts) =
            depositAllAssetTypes(erc20Amount, erc721Id, erc1155Amount);

        // And: A bid that lists one of the assets twice, with a total amount above the balance.
        index = bound(index, 0, 2);
        address[] memory bidAddresses = new address[](2);
        bidAddresses[0] = assetAddresses[index];
        bidAddresses[1] = assetAddresses[index];
        uint256[] memory bidIds = new uint256[](2);
        bidIds[0] = assetIds[index];
        bidIds[1] = assetIds[index];
        uint256[] memory bidAmounts_ = new uint256[](2);
        bidAmounts_[0] = bound(bidAmounts[0], 1, type(uint256).max);
        bidAmounts_[1] = bidAmounts_[0] >= assetAmounts[index]
            ? bound(bidAmounts[1], 1, type(uint256).max)
            : bound(bidAmounts[1], assetAmounts[index] - bidAmounts_[0] + 1, type(uint256).max);

        // When: The Liquidator calls "auctionBid" on the Account.
        // Then: It reverts.
        vm.prank(accountExtension.liquidator());
        vm.expectRevert(index == 1 ? abi.encodePacked(AccountErrors.UnknownAsset.selector) : stdError.arithmeticError);
        accountExtension.auctionBid(bidAddresses, bidIds, bidAmounts_, address(978_534_679));
    }

    function testFuzz_Success_auctionBid_Paused(address bidder, uint112 initialAmount, uint112 bidAmount) public {
        // Given: An Account with an ERC20.
        vm.assume(bidder != address(accountExtension));
        initialAmount = uint112(bound(initialAmount, 1, type(uint112).max - 1));
        (address[] memory assetAddresses, uint256[] memory assetIds, uint256[] memory assetAmounts) =
            depositErc20InAccount(mockERC20.token1, initialAmount, users.accountOwner, address(accountExtension));

        // And: The Accounts Guard is paused.
        vm.prank(users.owner);
        accountsGuard.setPauseFlag(true);

        // When: The Liquidator calls "auctionBid" on the Account.
        assetAmounts[0] = bound(bidAmount, 1, initialAmount);
        vm.prank(accountExtension.liquidator());
        accountExtension.auctionBid(assetAddresses, assetIds, assetAmounts, bidder);

        // Then: The asset is transferred to the bidder.
        assertEq(mockERC20.token1.balanceOf(bidder), assetAmounts[0]);
        assertEq(accountExtension.getERC20Balances(address(mockERC20.token1)), initialAmount - assetAmounts[0]);
    }

    function testFuzz_Success_auctionBid_PartialBuy(
        uint112 erc20InitialAmount,
        uint112 erc20WithdrawAmount,
        uint8 erc721Id,
        uint112 erc1155InitialAmount,
        uint112 erc1155WithdrawAmount
    ) public {
        // Cannot fuzz "bidder", since contracts, since it reverts when fuzzed to a contract that does not have "onERC1155Received" implemented.
        address bidder = address(978_534_679);

        // Given: total deposit amounts are bigger than zero.
        // And: "exposure" is strictly smaller than "maxExposure".
        erc20InitialAmount = uint112(bound(erc20InitialAmount, 1, type(uint112).max - 1));
        erc1155InitialAmount = uint112(bound(erc1155InitialAmount, 1, type(uint112).max - 1));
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

        // When: "Liquidator" partially withdraws assets.
        assetAddresses = new address[](2);
        assetAddresses[0] = address(mockERC20.token1);
        assetAddresses[1] = address(mockERC1155.sft1);

        assetIds = new uint256[](2);
        assetIds[0] = 0;
        assetIds[1] = 1;

        assetAmounts = new uint256[](2);
        assetAmounts[0] = erc20WithdrawAmount;
        assetAmounts[1] = erc1155WithdrawAmount;

        {
            vm.prank(accountExtension.liquidator());
            uint256[] memory actualAmounts = accountExtension.auctionBid(assetAddresses, assetIds, assetAmounts, bidder);
            assertEq(actualAmounts[0], erc20WithdrawAmount);
            assertEq(actualAmounts[1], erc1155WithdrawAmount);
        }

        // Then: Asset arrays are properly updated.
        (uint256 erc20Length, uint256 erc721Length,, uint256 erc1155Length) = accountExtension.getLengths();

        assertEq(erc20Length, 1);

        assertEq(accountExtension.getERC20Balances(address(mockERC20.token1)), erc20InitialAmount - erc20WithdrawAmount);
        assertEq(mockERC20.token1.balanceOf(bidder), erc20WithdrawAmount);

        assertEq(erc721Length, 1);
        assertEq(accountExtension.getERC721Stored(0), address(mockERC721.nft1));
        assertEq(accountExtension.getERC721TokenIds(0), erc721Id);
        assertEq(mockERC721.nft1.ownerOf(erc721Id), address(accountExtension));

        assertEq(erc1155Length, 1);
        assertEq(accountExtension.getERC1155Stored(0), address(mockERC1155.sft1));
        assertEq(accountExtension.getERC1155TokenIds(0), 1);

        assertEq(
            accountExtension.getERC1155Balances(address(mockERC1155.sft1), 1),
            erc1155InitialAmount - erc1155WithdrawAmount
        );
        assertEq(mockERC1155.sft1.balanceOf(bidder, 1), erc1155WithdrawAmount);
    }

    function testFuzz_Success_auctionBid_FullAmountOfOneAsset(
        uint256 length,
        uint256 offset,
        uint256 index,
        uint256[4] memory erc20Amounts,
        uint256[4] memory erc1155Amounts,
        address bidder
    ) public {
        // Given: An Account with one or more ERC20, ERC721 and ERC1155 assets.
        length = bound(length, 1, 4);
        (address[] memory assetAddresses, uint256[] memory assetIds, uint256[] memory assetAmounts) =
            depositMultipleAssets(offset, erc20Amounts, erc1155Amounts, length);

        // And: A bidder that can receive ERC721 and ERC1155 tokens.
        vm.assume(bidder != address(0));
        vm.assume(bidder.code.length == 0);

        // When: The Liquidator calls "auctionBid" with the full amount of one asset.
        index = bound(index, 0, assetAddresses.length - 1);
        {
            address[] memory bidAddresses = new address[](1);
            bidAddresses[0] = assetAddresses[index];
            uint256[] memory bidIds = new uint256[](1);
            bidIds[0] = assetIds[index];
            uint256[] memory bidAmounts = new uint256[](1);
            bidAmounts[0] = assetAmounts[index];
            vm.prank(accountExtension.liquidator());
            accountExtension.auctionBid(bidAddresses, bidIds, bidAmounts, bidder);
        }

        // Then: Only the bought asset is removed from the Account.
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

    function testFuzz_Success_auctionBid_buyFullAccount_ExactBidAmounts(
        uint112 erc20Amount,
        uint8 erc721Id,
        uint112 erc1155Amount
    ) public {
        // Cannot fuzz "bidder", since contracts, since it reverts when fuzzed to a contract that does not have "onERC1155Received" implemented.
        address bidder = address(978_534_679);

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
        {
            vm.prank(accountExtension.liquidator());
            uint256[] memory actualAmounts = accountExtension.auctionBid(assetAddresses, assetIds, assetAmounts, bidder);
            assertEq(actualAmounts[0], erc20Amount);
            assertEq(actualAmounts[1], 1);
            assertEq(actualAmounts[2], erc1155Amount);
        }

        // Then: Asset arrays are properly updated.
        (uint256 erc20Length, uint256 erc721Length,, uint256 erc1155Length) = accountExtension.getLengths();

        assertEq(erc20Length, 0);
        assertEq(
            accountExtension.getERC20Balances(address(mockERC20.token1)),
            mockERC20.token1.balanceOf(address(accountExtension))
        );
        assertEq(accountExtension.getERC20Balances(address(mockERC20.token1)), 0);
        assertEq(mockERC20.token1.balanceOf(bidder), erc20Amount);

        assertEq(erc721Length, 0);
        assertEq(mockERC721.nft1.ownerOf(erc721Id), bidder);

        assertEq(erc1155Length, 0);
        assertEq(
            accountExtension.getERC1155Balances(address(mockERC1155.sft1), 1),
            mockERC1155.sft1.balanceOf(address(accountExtension), 1)
        );
        assertEq(accountExtension.getERC1155Balances(address(mockERC1155.sft1), 1), 0);
        assertEq(mockERC1155.sft1.balanceOf(bidder, 1), erc1155Amount);
    }

    function testFuzz_Success_auctionBid_ExceedingBidAmounts(
        uint112 erc20Amount,
        uint112 bidErc20Amount,
        uint8 erc721Id,
        uint8 bidErc721Id,
        uint112 bidErc721Amount,
        uint112 erc1155Amount,
        uint112 bidErc1155Amount,
        uint8 bidErc1155Id
    ) public {
        {
            // Add Chainlink Oracles to the Chainlink Oracles Module.
            vm.startPrank(users.owner);
            chainlinkOM.addOracle(address(mockOracles.nft2ToUsd), "NFT2", "USD", 2 days);
            chainlinkOM.addOracle(address(mockOracles.sft2ToUsd), "SFT2", "USD", 2 days);
            vm.stopPrank();

            vm.startPrank(registry.owner());
            // Add NFT2 to the floorERC721AM.
            uint80[] memory oracleNft2ToUsd = new uint80[](1);
            oracleNft2ToUsd[0] = uint80(chainlinkOM.oracleToOracleId(address(mockOracles.nft2ToUsd)));
            floorERC721AM.addAsset(
                address(mockERC721.nft2), 0, 999, BitPackingLib.pack(BA_TO_QA_SINGLE, oracleNft2ToUsd)
            );

            // Add ERC1155 contract to the floorERC1155AM
            uint80[] memory oracleSft2ToUsd = new uint80[](1);
            oracleSft2ToUsd[0] = uint80(chainlinkOM.oracleToOracleId(address(mockOracles.sft2ToUsd)));
            floorERC1155AM.addAsset(address(mockERC1155.sft2), 1, BitPackingLib.pack(BA_TO_QA_SINGLE, oracleSft2ToUsd));
            vm.stopPrank();
        }

        // Cannot fuzz "bidder", since contracts, since it reverts when fuzzed to a contract that does not have "onERC1155Received" implemented.
        address bidder = address(978_534_679);

        // Given: "exposure" is strictly smaller than "maxExposure".
        erc20Amount = uint112(bound(erc20Amount, 0, type(uint112).max - 1));
        erc1155Amount = uint112(bound(erc1155Amount, 0, type(uint112).max - 1));

        // And: BidAmounts are greater than actual balances.
        bidErc20Amount = uint112(bound(bidErc20Amount, erc20Amount + 1, type(uint112).max));
        bidErc721Amount = uint112(bound(bidErc721Amount, 1, type(uint112).max));
        vm.assume(erc721Id != bidErc721Id);
        bidErc1155Amount = uint112(bound(bidErc1155Amount, erc1155Amount + 1, type(uint112).max));
        vm.assume(bidErc1155Id != 1);

        {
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

            address[] memory bidAssetAddresses = new address[](7);
            bidAssetAddresses[0] = address(mockERC20.token2);
            bidAssetAddresses[1] = address(mockERC20.token1);
            bidAssetAddresses[2] = address(mockERC721.nft1);
            bidAssetAddresses[3] = address(mockERC721.nft2);
            bidAssetAddresses[4] = address(mockERC1155.sft1);
            bidAssetAddresses[5] = address(mockERC1155.sft1);
            bidAssetAddresses[6] = address(mockERC1155.sft2);

            uint256[] memory bidAssetIds = new uint256[](7);
            bidAssetIds[0] = 0;
            bidAssetIds[1] = 0;
            bidAssetIds[2] = bidErc721Id;
            bidAssetIds[3] = bidErc721Id;
            bidAssetIds[4] = 1;
            bidAssetIds[5] = bidErc1155Id;
            bidAssetIds[6] = bidErc1155Id;

            uint256[] memory bidAssetAmounts = new uint256[](7);
            bidAssetAmounts[0] = bidErc20Amount;
            bidAssetAmounts[1] = bidErc20Amount;
            bidAssetAmounts[2] = bidErc721Amount;
            bidAssetAmounts[3] = bidErc721Amount;
            bidAssetAmounts[4] = bidErc1155Amount;
            bidAssetAmounts[5] = bidErc1155Amount;
            bidAssetAmounts[6] = bidErc1155Amount;

            // Mint ERC721, not deposited in Account.
            vm.startPrank(users.tokenCreator);
            mockERC721.nft1.mint(users.tokenCreator, bidErc721Id);
            mockERC721.nft2.mint(users.tokenCreator, bidErc721Id);
            vm.stopPrank();

            // When: A user Fully withdraws assets.
            {
                vm.prank(accountExtension.liquidator());
                uint256[] memory actualAmounts =
                    accountExtension.auctionBid(bidAssetAddresses, bidAssetIds, bidAssetAmounts, bidder);
                assertEq(actualAmounts[0], 0);
                assertEq(actualAmounts[1], assetAmounts[0]);
                assertEq(actualAmounts[3], 0);
                assertEq(actualAmounts[4], assetAmounts[2]);
                assertEq(actualAmounts[5], 0);
                assertEq(actualAmounts[6], 0);
            }
        }

        // Then: Asset arrays are properly updated.
        (uint256 erc20Length, uint256 erc721Length,, uint256 erc1155Length) = accountExtension.getLengths();

        assertEq(erc20Length, 0);
        assertEq(
            accountExtension.getERC20Balances(address(mockERC20.token1)),
            mockERC20.token1.balanceOf(address(accountExtension))
        );
        assertEq(accountExtension.getERC20Balances(address(mockERC20.token1)), 0);
        assertEq(mockERC20.token1.balanceOf(bidder), erc20Amount);

        assertEq(erc721Length, 1);
        assertEq(mockERC721.nft1.ownerOf(erc721Id), address(accountExtension));

        assertEq(erc1155Length, 0);
        assertEq(
            accountExtension.getERC1155Balances(address(mockERC1155.sft1), 1),
            mockERC1155.sft1.balanceOf(address(accountExtension), 1)
        );
        assertEq(accountExtension.getERC1155Balances(address(mockERC1155.sft1), 1), 0);
        assertEq(mockERC1155.sft1.balanceOf(bidder, 1), erc1155Amount);
    }

    function testFuzz_Success_auctionBid_ZeroAmounts(
        uint112 erc20Amount,
        uint112 erc20BidAmount,
        uint8 erc721Id,
        uint112 erc1155Amount,
        uint112 erc1155BidAmount,
        uint8 zeroAmounts
    ) public {
        // Given: An Account with an ERC20, an ERC721 and an ERC1155.
        erc20Amount = uint112(bound(erc20Amount, 1, type(uint112).max - 1));
        erc1155Amount = uint112(bound(erc1155Amount, 1, type(uint112).max - 1));
        (address[] memory assetAddresses, uint256[] memory assetIds, uint256[] memory assetAmounts) =
            depositAllAssetTypes(erc20Amount, erc721Id, erc1155Amount);

        // And: A fuzzed subset of the bid amounts is zero, the others are at most the balance.
        assetAmounts[0] = zeroAmounts & 1 == 0 ? bound(erc20BidAmount, 1, erc20Amount) : 0;
        assetAmounts[1] = zeroAmounts & 2 == 0 ? 1 : 0;
        assetAmounts[2] = zeroAmounts & 4 == 0 ? bound(erc1155BidAmount, 1, erc1155Amount) : 0;

        // And: A bidder that can receive ERC1155 tokens.
        address bidder = address(978_534_679);

        // When: Calling auctionBid().
        expectNoZeroAmountWithdrawal(address(erc20AM), address(mockERC20.token1), 0);
        expectNoZeroAmountWithdrawal(address(floorERC721AM), address(mockERC721.nft1), erc721Id);
        expectNoZeroAmountWithdrawal(address(floorERC1155AM), address(mockERC1155.sft1), 1);
        vm.prank(accountExtension.liquidator());
        uint256[] memory actualAmounts = accountExtension.auctionBid(assetAddresses, assetIds, assetAmounts, bidder);

        // Then: The bid amounts are returned.
        assertEq(actualAmounts, assetAmounts);

        // And: Only the assets with a non-zero amount are transferred.
        assertEq(mockERC20.token1.balanceOf(bidder), assetAmounts[0]);
        assertEq(mockERC721.nft1.ownerOf(erc721Id), assetAmounts[1] == 1 ? bidder : address(accountExtension));
        assertEq(mockERC1155.sft1.balanceOf(bidder, 1), assetAmounts[2]);

        // And: The Account's asset accounting is updated.
        (, uint256 erc721Length,,) = accountExtension.getLengths();
        assertEq(accountExtension.getERC20Balances(address(mockERC20.token1)), erc20Amount - assetAmounts[0]);
        assertEq(erc721Length, 1 - assetAmounts[1]);
        assertEq(accountExtension.getERC1155Balances(address(mockERC1155.sft1), 1), erc1155Amount - assetAmounts[2]);
    }

    function testFuzz_Success_auctionBid_AssetsNotHeld(
        uint112 erc20Amount,
        uint8 erc721Id,
        uint112 erc1155Amount,
        uint256 bidErc20Amount,
        uint8 bidErc721Id,
        uint256 bidErc1155Amount,
        uint8 bidErc1155Id
    ) public {
        // Given: An Account with an ERC20, an ERC721 and an ERC1155.
        erc20Amount = uint112(bound(erc20Amount, 1, type(uint112).max - 1));
        erc1155Amount = uint112(bound(erc1155Amount, 1, type(uint112).max - 1));
        depositAllAssetTypes(erc20Amount, erc721Id, erc1155Amount);

        // And: A bid with non-zero amounts on an ERC20, an ERC721 and an ERC1155 the Account does not hold.
        vm.assume(bidErc721Id != erc721Id);
        vm.assume(bidErc1155Id != 1);
        vm.prank(users.tokenCreator);
        mockERC721.nft1.mint(users.tokenCreator, bidErc721Id);
        address[] memory assetAddresses = new address[](3);
        assetAddresses[0] = address(mockERC20.token2);
        assetAddresses[1] = address(mockERC721.nft1);
        assetAddresses[2] = address(mockERC1155.sft1);
        uint256[] memory assetIds = new uint256[](3);
        assetIds[1] = bidErc721Id;
        assetIds[2] = bidErc1155Id;
        uint256[] memory assetAmounts = new uint256[](3);
        vm.assume(bidErc20Amount > 0 && bidErc1155Amount > 0);
        assetAmounts[0] = bidErc20Amount;
        assetAmounts[1] = 1;
        assetAmounts[2] = bidErc1155Amount;

        // And: A bidder that can receive ERC1155 tokens.
        address bidder = address(978_534_679);

        // When: Calling auctionBid().
        expectNoZeroAmountWithdrawal(address(erc20AM), address(mockERC20.token2), 0);
        expectNoZeroAmountWithdrawal(address(floorERC721AM), address(mockERC721.nft1), bidErc721Id);
        expectNoZeroAmountWithdrawal(address(floorERC1155AM), address(mockERC1155.sft1), bidErc1155Id);
        vm.prank(accountExtension.liquidator());
        uint256[] memory actualAmounts = accountExtension.auctionBid(assetAddresses, assetIds, assetAmounts, bidder);

        // Then: Zero amounts are returned.
        assertEq(actualAmounts, new uint256[](3));

        // And: The bidder receives nothing.
        assertEq(mockERC20.token2.balanceOf(bidder), 0);
        assertEq(mockERC721.nft1.ownerOf(bidErc721Id), users.tokenCreator);
        assertEq(mockERC1155.sft1.balanceOf(bidder, bidErc1155Id), 0);

        // And: The Account keeps its assets.
        assertEq(accountExtension.getERC20Balances(address(mockERC20.token1)), erc20Amount);
        assertEq(mockERC721.nft1.ownerOf(erc721Id), address(accountExtension));
        assertEq(accountExtension.getERC1155Balances(address(mockERC1155.sft1), 1), erc1155Amount);
    }

    function testFuzz_Success_auctionBid_ERC721AmountAboveOne(uint8 erc721Id, uint256 bidAmount) public {
        // Given: An Account with an ERC721.
        depositAllAssetTypes(0, erc721Id, 0);

        // And: A bid with an amount above one for the ERC721.
        address[] memory assetAddresses = new address[](1);
        assetAddresses[0] = address(mockERC721.nft1);
        uint256[] memory assetIds = new uint256[](1);
        assetIds[0] = erc721Id;
        uint256[] memory assetAmounts = new uint256[](1);
        assetAmounts[0] = bound(bidAmount, 2, type(uint256).max);

        // When: The Liquidator calls "auctionBid" on the Account.
        address bidder = address(978_534_679);
        vm.prank(accountExtension.liquidator());
        uint256[] memory actualAmounts = accountExtension.auctionBid(assetAddresses, assetIds, assetAmounts, bidder);

        // Then: The amount is capped to one and the ERC721 is transferred.
        assertEq(actualAmounts[0], 1);
        assertEq(mockERC721.nft1.ownerOf(erc721Id), bidder);
        assertExposures(address(creditorStable1), 0, 0, 0);
    }

    function testFuzz_Success_auctionBid_ERC721NotHeld(
        address bidder,
        address holder,
        uint256 erc721Id,
        uint256 bidAmount
    ) public {
        // Given: An ERC721 that is not held by the Account.
        vm.assume(holder != address(0));
        vm.assume(holder != address(accountExtension));
        mockERC721.nft1.mint(holder, erc721Id);
        address[] memory assetAddresses = new address[](1);
        assetAddresses[0] = address(mockERC721.nft1);
        uint256[] memory assetIds = new uint256[](1);
        assetIds[0] = erc721Id;
        uint256[] memory assetAmounts = new uint256[](1);
        assetAmounts[0] = bidAmount;

        // When: The Liquidator calls "auctionBid" on the Account.
        vm.prank(accountExtension.liquidator());
        uint256[] memory actualAmounts = accountExtension.auctionBid(assetAddresses, assetIds, assetAmounts, bidder);

        // Then: The amount is zero and the ERC721 is not transferred.
        assertEq(actualAmounts[0], 0);
        assertEq(mockERC721.nft1.ownerOf(erc721Id), holder);
    }
}
