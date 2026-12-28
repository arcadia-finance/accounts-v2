/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { AccountErrors } from "../../../../src/libraries/Errors.sol";
import { AccountsGuard } from "../../../../src/accounts/helpers/AccountsGuard.sol";
import { AccountV4 } from "../../../../src/accounts/AccountV4.sol";
import { AccountV4_Fuzz_Test } from "./_AccountV4.fuzz.t.sol";
import { RevertingReceive } from "../../../utils/mocks/RevertingReceive.sol";
import { stdError } from "../../../../lib/forge-std/src/StdError.sol";

/**
 * @notice Fuzz tests for the function "withdraw" of contract "AccountV4".
 */
// forge-lint: disable-next-item(unsafe-typecast)
contract Withdraw_AccountV4_Fuzz_Test is AccountV4_Fuzz_Test {
    /* ///////////////////////////////////////////////////////////////
                              SETUP
    /////////////////////////////////////////////////////////////// */

    function setUp() public override {
        AccountV4_Fuzz_Test.setUp();
    }

    /*//////////////////////////////////////////////////////////////
                              TESTS
    //////////////////////////////////////////////////////////////*/
    function testFuzz_Revert_withdraw_NonOwner(
        address nonOwner,
        address[] calldata assetAddresses,
        uint256[] calldata assetIds,
        uint256[] calldata assetAmounts,
        uint256[] calldata assetTypes
    ) public {
        vm.assume(nonOwner != users.accountOwner);

        vm.prank(nonOwner);
        vm.expectRevert(AccountErrors.OnlyOwner.selector);
        accountSpot.withdraw(assetAddresses, assetIds, assetAmounts, assetTypes);
    }

    function testFuzz_Revert_withdraw_Reentered(
        address[] calldata assetAddresses,
        uint256[] calldata assetIds,
        uint256[] calldata assetAmounts,
        uint256[] calldata assetTypes
    ) public {
        // Reentrancy guard is in locked state.
        accountsGuard.setAccount(address(1));

        // Should revert if the Account is reentered.
        vm.startPrank(users.accountOwner);
        vm.expectRevert(AccountsGuard.Reentered.selector);
        accountSpot.withdraw(assetAddresses, assetIds, assetAmounts, assetTypes);
        vm.stopPrank();
    }

    function testFuzz_Revert_withdraw_NativeTokenRefused(
        uint256 initialBalance,
        uint256 withdrawAmount,
        uint256 assetType
    ) public {
        // Given: The owner of the Account refuses the native token.
        address owner = address(new RevertingReceive());
        accountSpot.setOwner(owner);

        // And: An Account with a balance of the native token.
        initialBalance = bound(initialBalance, 1, type(uint256).max);
        vm.deal(address(accountSpot), initialBalance);
        address[] memory assetAddresses = new address[](1);
        uint256[] memory assetIds = new uint256[](1);
        uint256[] memory assetAmounts = new uint256[](1);
        assetAmounts[0] = bound(withdrawAmount, 1, initialBalance);
        uint256[] memory assetTypes = new uint256[](1);
        assetTypes[0] = assetType;

        // When: The owner withdraws the native token.
        // Then: It reverts.
        vm.prank(owner);
        vm.expectRevert(RevertingReceive.TestError.selector);
        accountSpot.withdraw(assetAddresses, assetIds, assetAmounts, assetTypes);
    }

    function testFuzz_Revert_withdraw_UnknownAssetType(uint96 assetType) public {
        assetType = uint96(bound(assetType, 3 + 1, type(uint96).max));

        address[] memory assetAddresses = new address[](1);
        assetAddresses[0] = address(mockERC20.token1);

        uint256[] memory assetIds = new uint256[](1);
        assetIds[0] = 0;

        uint256[] memory assetAmounts = new uint256[](1);
        assetAmounts[0] = 1;

        uint256[] memory assetTypes = new uint256[](1);
        assetTypes[0] = assetType;

        vm.startPrank(users.accountOwner);
        vm.expectRevert(AccountErrors.UnknownAssetType.selector);
        accountSpot.withdraw(assetAddresses, assetIds, assetAmounts, assetTypes);
        vm.stopPrank();
    }

    function testFuzz_Revert_withdraw_ArraysTooShort(uint8 erc721Id, uint256 shortArray, uint256[3] memory lengths)
        public
    {
        // Given: An Account with an ERC20, an ERC721 and an ERC1155.
        mintDepositAssets(1, erc721Id, 1, address(accountSpot));
        address[] memory assetAddresses = new address[](3);
        assetAddresses[0] = address(mockERC20.token1);
        assetAddresses[1] = address(mockERC721.nft1);
        assetAddresses[2] = address(mockERC1155.sft1);

        // And: Fewer asset ids, asset amounts or asset types than assets.
        shortArray = bound(shortArray, 0, 2);
        for (uint256 i; i < 3; ++i) {
            lengths[i] = bound(lengths[i], 0, i == shortArray ? 2 : 3);
        }
        uint256[] memory assetIds = new uint256[](lengths[0]);
        if (lengths[0] > 1) assetIds[1] = erc721Id;
        if (lengths[0] > 2) assetIds[2] = 1;
        uint256[] memory assetAmounts = new uint256[](lengths[1]);
        for (uint256 i; i < lengths[1]; ++i) {
            assetAmounts[i] = 1;
        }
        uint256[] memory assetTypes = new uint256[](lengths[2]);
        for (uint256 i; i < lengths[2]; ++i) {
            assetTypes[i] = i + 1;
        }

        // When: accountOwner calls "withdraw" on the Account.
        // Then: It reverts.
        vm.prank(users.accountOwner);
        vm.expectRevert(stdError.indexOOBError);
        accountSpot.withdraw(assetAddresses, assetIds, assetAmounts, assetTypes);
    }

    function testFuzz_Success_withdraw_Paused(uint256 initialAmount, uint256 withdrawAmount) public {
        // Given: An Account with an ERC20.
        initialAmount = bound(initialAmount, 1, type(uint256).max);
        mockERC20.token1.mint(address(accountSpot), initialAmount);
        address[] memory assetAddresses = new address[](1);
        assetAddresses[0] = address(mockERC20.token1);
        uint256[] memory assetIds = new uint256[](1);
        uint256[] memory assetAmounts = new uint256[](1);
        assetAmounts[0] = bound(withdrawAmount, 1, initialAmount);
        uint256[] memory assetTypes = new uint256[](1);
        assetTypes[0] = 1;

        // And: The Accounts Guard is paused.
        vm.prank(users.owner);
        accountsGuard.setPauseFlag(true);

        // When: accountOwner withdraws the asset.
        vm.prank(users.accountOwner);
        accountSpot.withdraw(assetAddresses, assetIds, assetAmounts, assetTypes);

        // Then: The asset is transferred.
        assertEq(mockERC20.token1.balanceOf(users.accountOwner), assetAmounts[0]);
        assertEq(mockERC20.token1.balanceOf(address(accountSpot)), initialAmount - assetAmounts[0]);
    }

    function testFuzz_Success_withdraw_EmptyArrays(
        uint256 initialAmount,
        uint256[] calldata assetIds,
        uint256[] calldata assetAmounts,
        uint256[] calldata assetTypes,
        uint32 time
    ) public {
        // Given: An Account with an ERC20.
        mockERC20.token1.mint(address(accountSpot), initialAmount);
        vm.warp(time);

        // When: accountOwner withdraws no assets.
        vm.recordLogs();
        vm.prank(users.accountOwner);
        accountSpot.withdraw(new address[](0), assetIds, assetAmounts, assetTypes);

        // Then: No events are emitted.
        assertEq(vm.getRecordedLogs().length, 0);

        // And: No assets are transferred.
        assertEq(mockERC20.token1.balanceOf(address(accountSpot)), initialAmount);

        // And: lastActionTimestamp is updated.
        assertEq(accountSpot.lastActionTimestamp(), time);
    }

    function testFuzz_Success_withdraw(uint112 erc20Amount, uint8 erc721Id, uint112 erc1155Amount, uint32 time) public {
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
        assetAmounts[0] = erc20Amount;
        assetAmounts[1] = 1;
        assetAmounts[2] = erc1155Amount;

        uint256[] memory assetTypes = new uint256[](3);
        assetTypes[0] = 1;
        assetTypes[1] = 2;
        assetTypes[2] = 3;

        mintDepositAssets(erc20Amount, erc721Id, erc1155Amount, address(accountSpot));

        vm.warp(time);

        // When: A user Fully withdraws assets.
        // Then: Correct events are emitted.
        vm.expectEmit(address(accountSpot));
        emit AccountV4.Transfers(
            address(accountSpot), users.accountOwner, assetAddresses, assetIds, assetAmounts, assetTypes
        );
        vm.prank(users.accountOwner);
        accountSpot.withdraw(assetAddresses, assetIds, assetAmounts, assetTypes);

        assertEq(mockERC20.token1.balanceOf(address(users.accountOwner)), erc20Amount);
        assertEq(mockERC721.nft1.ownerOf(erc721Id), users.accountOwner);
        assertEq(mockERC1155.sft1.balanceOf(address(users.accountOwner), 1), erc1155Amount);
        assertEq(accountSpot.lastActionTimestamp(), time);
    }

    function testFuzz_Success_withdraw_ETH(uint112 ethAmount) public {
        // Given : Initial amount of ETH sent to the Spot Account
        // forge-lint: disable-next-item(unsafe-typecast)
        ethAmount = uint112(bound(ethAmount, 1, 100 ether));
        vm.prank(users.accountOwner);
        // forge-lint: disable-next-item(arbitrary-send-eth)
        (bool success,) = payable(address(accountSpot)).call{ value: ethAmount }("");
        assertEq(success, true);
        assertEq(address(accountSpot).balance, ethAmount);

        address[] memory assets = new address[](1);
        assets[0] = address(0);

        uint256[] memory assetIds = new uint256[](1);
        assetIds[0] = 0;

        uint256[] memory assetAmounts = new uint256[](1);
        assetAmounts[0] = ethAmount;

        uint256[] memory assetTypes = new uint256[](3);
        assetTypes[0] = 0;

        uint256 initEthBalance = users.accountOwner.balance;

        // When : Trying to withdraw ETH
        vm.prank(users.accountOwner);
        accountSpot.withdraw(assets, assetIds, assetAmounts, assetTypes);

        // Then : ETH should have been received by the accountOwner
        assertEq(users.accountOwner.balance, initEthBalance + ethAmount);
    }

    function testFuzz_Success_withdraw_ZeroAmounts(
        uint112 erc20Amount,
        uint8 erc721Id,
        uint112 erc1155Amount,
        uint256 nativeAmount,
        uint256[4] memory assetTypes
    ) public {
        // Given: An Account with an ERC20, an ERC721, an ERC1155 and the native token.
        mintDepositAssets(erc20Amount, erc721Id, erc1155Amount, address(accountSpot));
        vm.deal(address(accountSpot), nativeAmount);
        address[] memory assetAddresses = new address[](4);
        assetAddresses[0] = address(mockERC20.token1);
        assetAddresses[1] = address(mockERC721.nft1);
        assetAddresses[2] = address(mockERC1155.sft1);
        uint256[] memory assetIds = new uint256[](4);
        assetIds[1] = erc721Id;
        assetIds[2] = 1;
        uint256[] memory assetTypes_ = new uint256[](4);
        for (uint256 i; i < 4; ++i) {
            assetTypes_[i] = assetTypes[i];
        }

        // When: accountOwner withdraws zero amounts.
        vm.prank(users.accountOwner);
        accountSpot.withdraw(assetAddresses, assetIds, new uint256[](4), assetTypes_);

        // Then: No assets are transferred.
        assertEq(mockERC20.token1.balanceOf(address(accountSpot)), erc20Amount);
        assertEq(mockERC721.nft1.ownerOf(erc721Id), address(accountSpot));
        assertEq(mockERC1155.sft1.balanceOf(address(accountSpot), 1), erc1155Amount);
        assertEq(address(accountSpot).balance, nativeAmount);
    }
}
