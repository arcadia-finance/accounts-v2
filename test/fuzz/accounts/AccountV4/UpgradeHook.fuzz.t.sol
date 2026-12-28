/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { AccountErrors } from "../../../../src/libraries/Errors.sol";
import { AccountV5 } from "../../../../src/accounts/AccountV5.sol";
import { AccountV4_Fuzz_Test } from "./_AccountV4.fuzz.t.sol";
import { AccountV4Extension } from "../../../utils/extensions/AccountV4Extension.sol";
import { BitPackingLib } from "../../../../src/libraries/BitPackingLib.sol";
import { Factory } from "../../../../src/Factory.sol";
import { StdStorage, stdStorage } from "../../../../lib/forge-std/src/Test.sol";

/**
 * @notice Fuzz tests for the function "upgradeHook" of contract "AccountV4".
 */
// forge-lint: disable-next-item(unsafe-typecast)
contract UpgradeHook_AccountV4_Fuzz_Test is AccountV4_Fuzz_Test {
    using stdStorage for StdStorage;
    /* ///////////////////////////////////////////////////////////////
                             VARIABLES
    /////////////////////////////////////////////////////////////// */

    AccountV5 internal accountV5;

    /* ///////////////////////////////////////////////////////////////
                              SETUP
    /////////////////////////////////////////////////////////////// */

    function setUp() public override(AccountV4_Fuzz_Test) {
        AccountV4_Fuzz_Test.setUp();
    }

    /*//////////////////////////////////////////////////////////////
                              TESTS
    //////////////////////////////////////////////////////////////*/
    function testFuzz_Revert_upgradeHook_NonSelf(
        address caller,
        address oldImplementation,
        address oldRegistry,
        uint256 oldVersion,
        bytes calldata data
    ) public {
        // Given: Caller is not the account.
        vm.assume(caller != address(accountSpot));

        // When: Caller calls upgradeHook.
        // Then: It should revert.
        vm.prank(caller);
        vm.expectRevert(AccountErrors.OnlySelf.selector);
        accountSpot.upgradeHook(oldImplementation, oldRegistry, oldVersion, data);
    }

    function testFuzz_Revert_upgradeHook_InvalidRegistry(
        address oldImplementation,
        address oldRegistry,
        uint256 oldVersion,
        bytes calldata data
    ) public {
        // Given: Registry is zero address.
        stdstore.target(address(accountSpotLogic)).sig(accountSpotLogic.registry.selector).checked_write(address(0));

        // When: Account calls upgradeHook.
        // Then: It should revert.
        vm.prank(address(accountSpotLogic));
        vm.expectRevert(AccountErrors.InvalidRegistry.selector);
        accountSpotLogic.upgradeHook(oldImplementation, oldRegistry, oldVersion, data);
    }

    function testFuzz_Revert_upgradeHook_CreditorSet(
        address creditor,
        bool inAuction,
        address oldImplementation,
        address oldRegistry,
        uint256 oldVersion,
        bytes calldata data
    ) public {
        // Given: Creditor is set.
        vm.assume(creditor != address(0));
        stdstore.target(address(accountSpotLogic)).sig(accountSpotLogic.creditor.selector).checked_write(creditor);

        // And: An auction can be ongoing.
        stdstore.target(address(accountSpotLogic)).sig(accountSpotLogic.inAuction.selector).checked_write(inAuction);

        // And: Registry is not zero address.
        accountSpotLogic.setRegistry(address(registry));

        // When: Account calls upgradeHook.
        // Then: It should revert.
        vm.prank(address(accountSpotLogic));
        vm.expectRevert(AccountErrors.InvalidUpgrade.selector);
        accountSpotLogic.upgradeHook(oldImplementation, oldRegistry, oldVersion, data);
    }

    function testFuzz_Revert_upgradeHook_AuctionOngoing(
        address oldImplementation,
        address oldRegistry,
        uint256 oldVersion,
        bytes calldata data
    ) public {
        // Given: Auction is ongoing.
        stdstore.target(address(accountSpotLogic)).sig(accountSpotLogic.inAuction.selector).checked_write(true);

        // And: Registry is not zero address.
        accountSpotLogic.setRegistry(address(registry));

        // When: Account calls upgradeHook.
        // Then: It should revert.
        vm.prank(address(accountSpotLogic));
        vm.expectRevert(AccountErrors.InvalidUpgrade.selector);
        accountSpotLogic.upgradeHook(oldImplementation, oldRegistry, oldVersion, data);
    }

    function testFuzz_Success_upgradeHook_MarginAccountState(
        address liquidator,
        uint96 minimumMargin,
        address numeraire,
        address oldImplementation,
        address oldRegistry,
        uint256 oldVersion,
        bytes calldata data
    ) public {
        // Given: State of a margin account is left without a creditor.
        accountSpotLogic.setRegistry(address(registry));
        accountSpotLogic.setLiquidator(liquidator);
        accountSpotLogic.setMinimumMargin(minimumMargin);
        accountSpotLogic.setNumeraire(numeraire);

        // When: Account calls upgradeHook.
        vm.prank(address(accountSpotLogic));
        accountSpotLogic.upgradeHook(oldImplementation, oldRegistry, oldVersion, data);

        // Then: The state is deleted.
        assertEq(accountSpotLogic.liquidator(), address(0));
        assertEq(accountSpotLogic.minimumMargin(), 0);
        assertEq(accountSpotLogic.numeraire(), address(0));

        // And: The registry is unchanged.
        assertEq(accountSpotLogic.registry(), address(registry));
    }

    function testFuzz_Success_upgradeHook(uint112 erc20Amount, uint8 erc721Id, uint112 erc1155Amount) public {
        // Given: Initial V5 Account.
        vm.prank(users.accountOwner);
        address payable proxyAddress = payable(factory.createAccount(1001, 5, address(0)));
        accountV5 = AccountV5(proxyAddress);

        // And: Accounts can be upgraded from V5 to V4.
        stdstore.target(address(factory))
            .sig(factory.versionRoot.selector)
            .checked_write(keccak256(abi.encodePacked(uint256(5), uint256(4))));

        // And: "exposure" is strictly smaller than "maxExposure".
        erc20Amount = uint112(bound(erc20Amount, 0, type(uint112).max - 1));
        erc1155Amount = uint112(bound(erc1155Amount, 0, type(uint112).max - 1));

        // And: Account has assets.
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

        mockERC20.token1.mint(users.accountOwner, erc20Amount);
        mockERC721.nft1.mint(users.accountOwner, erc721Id);
        mockERC1155.sft1.mint(users.accountOwner, 1, erc1155Amount);
        vm.startPrank(users.accountOwner);
        mockERC20.token1.approve(address(accountV5), type(uint256).max);
        mockERC721.nft1.setApprovalForAll(address(accountV5), true);
        mockERC1155.sft1.setApprovalForAll(address(accountV5), true);
        vm.stopPrank();

        vm.prank(users.accountOwner);
        accountV5.deposit(assetAddresses, assetIds, assetAmounts);

        // When: "users.accountOwner" Upgrade the account to SpotAccount.
        bytes32[] memory proofs = new bytes32[](0);
        vm.startPrank(users.accountOwner);
        vm.expectEmit();
        emit Factory.AccountUpgraded(address(accountV5), 4);
        factory.upgradeAccountVersion(address(accountV5), 4, proofs);
        vm.stopPrank();

        accountSpot = AccountV4Extension(proxyAddress);

        // And: The Account version is updated.
        assertEq(accountSpot.ACCOUNT_VERSION(), 4);

        // And: registry is valid
        assertEq(accountSpot.registry(), address(registry));

        // And: Deprecated storage variables are zeroed.
        assertEq(accountSpot.liquidator(), address(0));
        assertEq(accountSpot.minimumMargin(), 0);
        assertEq(accountSpot.numeraire(), address(0));
        assertEq(accountSpot.erc20Balances(address(mockERC20.token1)), 0);
        assertEq(accountSpot.erc1155Balances(address(mockERC1155.sft1), 1), 0);
        (uint256 erc20s, uint256 erc721s, uint256 erc721TokenIds, uint256 erc1155s, uint256 erc1155TokenIds) =
            accountSpot.getLengths();
        assertEq(erc20s, 0);
        assertEq(erc721s, 0);
        assertEq(erc721TokenIds, 0);
        assertEq(erc1155s, 0);
        assertEq(erc1155TokenIds, 0);
    }

    function testFuzz_Success_upgradeHook_MultipleAssets(
        uint256[2] memory erc20Amounts,
        uint8[2] memory erc721Ids,
        uint256[2] memory erc1155Amounts
    ) public {
        // Given: An Account of version 5.
        vm.prank(users.accountOwner);
        address payable proxyAddress = payable(factory.createAccount(1001, 5, address(0)));
        accountV5 = AccountV5(proxyAddress);

        // And: Accounts can be upgraded from V5 to V4.
        stdstore.target(address(factory))
            .sig(factory.versionRoot.selector)
            .checked_write(keccak256(abi.encodePacked(uint256(5), uint256(4))));

        // And: The Account has two ERC20s, two ERC721s and two ERC1155s.
        vm.assume(erc721Ids[0] != erc721Ids[1]);
        vm.prank(users.owner);
        floorERC1155AM.addAsset(address(mockERC1155.sft1), 2, BitPackingLib.pack(BA_TO_QA_SINGLE, oracleToken1ToUsdArr));
        address[2] memory tokens = [address(mockERC20.token1), address(mockERC20.token2)];
        address[] memory assetAddresses = new address[](6);
        uint256[] memory assetIds = new uint256[](6);
        uint256[] memory assetAmounts = new uint256[](6);
        for (uint256 i; i < 2; ++i) {
            assetAddresses[i] = tokens[i];
            assetAmounts[i] = bound(erc20Amounts[i], 1, type(uint112).max - 1);
            deal(tokens[i], users.accountOwner, assetAmounts[i]);

            assetAddresses[2 + i] = address(mockERC721.nft1);
            assetIds[2 + i] = erc721Ids[i];
            assetAmounts[2 + i] = 1;
            mockERC721.nft1.mint(users.accountOwner, erc721Ids[i]);

            assetAddresses[4 + i] = address(mockERC1155.sft1);
            assetIds[4 + i] = 1 + i;
            assetAmounts[4 + i] = bound(erc1155Amounts[i], 1, type(uint112).max - 1);
            mockERC1155.sft1.mint(users.accountOwner, 1 + i, assetAmounts[4 + i]);
        }
        vm.startPrank(users.accountOwner);
        mockERC20.token1.approve(address(accountV5), type(uint256).max);
        mockERC20.token2.approve(address(accountV5), type(uint256).max);
        mockERC721.nft1.setApprovalForAll(address(accountV5), true);
        mockERC1155.sft1.setApprovalForAll(address(accountV5), true);
        accountV5.deposit(assetAddresses, assetIds, assetAmounts);

        // When: accountOwner upgrades the Account to version 4.
        factory.upgradeAccountVersion(address(accountV5), 4, new bytes32[](0));
        vm.stopPrank();

        // Then: The balances of all assets are deleted.
        accountSpot = AccountV4Extension(proxyAddress);
        for (uint256 i; i < 2; ++i) {
            assertEq(accountSpot.erc20Balances(tokens[i]), 0);
            assertEq(accountSpot.erc1155Balances(address(mockERC1155.sft1), 1 + i), 0);
        }
        (uint256 erc20s, uint256 erc721s, uint256 erc721TokenIds, uint256 erc1155s, uint256 erc1155TokenIds) =
            accountSpot.getLengths();
        assertEq(erc20s + erc721s + erc721TokenIds + erc1155s + erc1155TokenIds, 0);
    }
}
