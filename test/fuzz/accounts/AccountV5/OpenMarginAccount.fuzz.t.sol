/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { AccountErrors } from "../../../../src/libraries/Errors.sol";
import { AccountsGuard } from "../../../../src/accounts/helpers/AccountsGuard.sol";
import { AccountV5 } from "../../../../src/accounts/AccountV5.sol";
import { AccountV5_Fuzz_Test } from "./_AccountV5.fuzz.t.sol";
import { AssetModule } from "../../../../src/asset-modules/abstracts/AbstractAM.sol";
import { Constants } from "../../../utils/Constants.sol";
import { CreditorMock } from "../../../utils/mocks/creditors/CreditorMock.sol";

/**
 * @notice Fuzz tests for the function "openMarginAccount" of contract "AccountV5".
 */
// forge-lint: disable-next-item(unsafe-typecast)
contract OpenMarginAccount_AccountV5_Fuzz_Test is AccountV5_Fuzz_Test {
    /* ///////////////////////////////////////////////////////////////
                              SETUP
    /////////////////////////////////////////////////////////////// */

    function setUp() public override {
        AccountV5_Fuzz_Test.setUp();
    }

    /*//////////////////////////////////////////////////////////////
                              TESTS
    //////////////////////////////////////////////////////////////*/
    function testFuzz_Revert_openMarginAccount_NotOwner() public {
        // Should revert if not called by the owner
        vm.expectRevert(AccountErrors.OnlyOwner.selector);
        account.openMarginAccount(address(creditorStable1));
    }

    function testFuzz_Revert_openMarginAccount_Paused(address newCreditor) public {
        // Given: The Accounts Guard is paused.
        vm.prank(users.owner);
        accountsGuard.setPauseFlag(true);

        // When: accountOwner calls "openMarginAccount" on the Account.
        // Then: It reverts.
        vm.prank(users.accountOwner);
        vm.expectRevert(AccountsGuard.Paused.selector);
        accountExtension.openMarginAccount(newCreditor);
    }

    function testFuzz_Revert_openeMarginAccount_Reentered() public {
        // Reentrancy guard is in locked state.
        accountsGuard.setAccount(address(1));

        vm.startPrank(users.accountOwner);
        vm.expectRevert(AccountsGuard.Reentered.selector);
        accountExtension.openMarginAccount(address(creditorStable1));
        vm.stopPrank();
    }

    function testFuzz_Revert_openeMarginAccount_NotDuringAuction() public {
        // Set "inAuction" to true.
        accountExtension.setInAuction();

        vm.startPrank(users.accountOwner);
        vm.expectRevert(AccountErrors.AccountInAuction.selector);
        accountExtension.openMarginAccount(address(creditorStable1));
        vm.stopPrank();
    }

    function testFuzz_Revert_openMarginAccount_AlreadySet() public {
        // Open a margin account => will set a creditor
        vm.startPrank(users.accountOwner);
        account.openMarginAccount(address(creditorStable1));

        // Should revert if the creditor is already set
        vm.expectRevert(AccountErrors.CreditorAlreadySet.selector);
        account.openMarginAccount(address(creditorStable1));
    }

    function testFuzz_Revert_openMarginAccount_AlreadySet_NoCreditor(uint112 exposure) public {
        // Given: An Account with assets and without Creditor.
        depositErc20InAccount(account, mockERC20.stable1, exposure);

        // When: accountOwner opens a margin account for the zero address.
        // Then: It reverts.
        vm.prank(users.accountOwner);
        vm.expectRevert(AccountErrors.CreditorAlreadySet.selector);
        account.openMarginAccount(address(0));
    }

    function testFuzz_Revert_openMarginAccount_ExposureNotInLimits(uint112 exposure, uint112 maxExposure) public {
        // Given: "exposure" is equal or bigger than "maxExposure".
        exposure = uint112(bound(exposure, 1, type(uint112).max - 1));
        maxExposure = uint112(bound(maxExposure, 0, exposure));

        // And: MaxExposure is set for both creditors.
        vm.startPrank(users.riskManager);
        registry.setRiskParametersOfPrimaryAsset(
            address(creditorUsd), address(mockERC20.stable1), 0, type(uint112).max, 0, 0
        );
        registry.setRiskParametersOfPrimaryAsset(
            address(creditorStable1), address(mockERC20.stable1), 0, maxExposure, 0, 0
        );
        vm.stopPrank();

        // And: The account has a different Creditor set.
        vm.prank(users.accountOwner);
        account.openMarginAccount(address(creditorUsd));

        // And: The account has assets deposited.
        depositErc20InAccount(account, mockERC20.stable1, exposure);

        // Assert old creditor has been set.
        assertEq(account.creditor(), address(creditorUsd));
        assertEq(account.liquidator(), address(0));
        assertEq(account.minimumMargin(), 0);
        assertEq(account.numeraire(), address(0)); // USD

        // Assert old creditor has exposure.
        bytes32 assetKey = bytes32(abi.encodePacked(uint96(0), address(mockERC20.stable1)));
        (uint128 actualExposure,,,) = erc20AM.riskParams(address(creditorUsd), assetKey);
        assertEq(actualExposure, exposure);

        // When: Open a margin account with a new creditor.
        // Then: Should revert if the creditor is already set
        vm.prank(users.accountOwner);
        vm.expectRevert(AssetModule.ExposureNotInLimits.selector);
        account.openMarginAccount(address(creditorStable1));
    }

    function testFuzz_Revert_openMarginAccount_InvalidAccountVersion() public {
        // set a different Account version on the creditor
        creditorStable1.setCallResult(false);
        vm.startPrank(users.accountOwner);
        vm.expectRevert(AccountErrors.InvalidAccountVersion.selector);
        account.openMarginAccount((address(creditorStable1)));
        vm.stopPrank();
    }

    function testFuzz_Revert_openMarginAccount_NumeraireNotFound(address numeraire) public {
        // Given: The numeraire of the new Creditor is not in the Registry.
        vm.assume(numeraire != address(0));
        vm.assume(!registry.inRegistry(numeraire));
        creditorStable1.setNumeraire(numeraire);

        // When: accountOwner opens a margin account for the new Creditor.
        // Then: It reverts.
        vm.prank(users.accountOwner);
        vm.expectRevert(AccountErrors.NumeraireNotFound.selector);
        account.openMarginAccount(address(creditorStable1));
    }

    function testFuzz_Revert_openMarginAccount_NumeraireNotFound_Usd(uint112 exposure) public {
        // Given: An Account with a token as numeraire and assets.
        exposure = uint112(bound(exposure, 0, type(uint112).max - 1));
        assertEq(accountExtension.numeraire(), address(mockERC20.stable1));
        depositErc20InAccount(accountExtension, mockERC20.stable1, exposure);

        // When: accountOwner opens a margin account for a Creditor with USD as numeraire.
        // Then: It reverts.
        vm.prank(users.accountOwner);
        vm.expectRevert(AccountErrors.NumeraireNotFound.selector);
        accountExtension.openMarginAccount(address(creditorUsd));
    }

    function testFuzz_Revert_openMarginAccount_ZeroCreditor(uint112 exposure) public {
        // Given: An Account with a Creditor and assets.
        exposure = uint112(bound(exposure, 0, type(uint112).max - 1));
        depositErc20InAccount(accountExtension, mockERC20.stable1, exposure);

        // When: accountOwner opens a margin account for the zero address.
        // Then: It reverts.
        vm.prank(users.accountOwner);
        vm.expectRevert(bytes(""));
        accountExtension.openMarginAccount(address(0));
    }

    function testFuzz_Revert_openMarginAccount_OpenPosition(uint112 exposure, uint256 openPosition) public {
        // Given: An Account with a Creditor and assets.
        exposure = uint112(bound(exposure, 0, type(uint112).max - 1));
        vm.prank(users.accountOwner);
        account.openMarginAccount(address(creditorUsd));
        depositErc20InAccount(account, mockERC20.stable1, exposure);

        // And: The Account has an open position at the Creditor.
        openPosition = bound(openPosition, 1, type(uint256).max);
        creditorUsd.setOpenPosition(address(account), openPosition);

        // When: accountOwner opens a margin account for a new Creditor.
        // Then: It reverts.
        vm.prank(users.accountOwner);
        vm.expectRevert(CreditorMock.OpenPositionNonZero.selector);
        account.openMarginAccount(address(creditorStable1));
    }

    function testFuzz_Success_openMarginAccount_FromNoCreditor(uint112 exposure, uint112 maxExposure, uint32 time)
        public
    {
        // Given: "exposure" is strictly smaller than "maxExposure".
        exposure = uint112(bound(exposure, 0, type(uint112).max - 1));
        maxExposure = uint112(bound(maxExposure, exposure + 1, type(uint112).max));

        // And: MaxExposure is set for creditor.
        vm.prank(users.riskManager);
        registry.setRiskParametersOfPrimaryAsset(
            address(creditorStable1), address(mockERC20.stable1), 0, maxExposure, 0, 0
        );

        // And: The account has assets deposited.
        depositErc20InAccount(account, mockERC20.stable1, exposure);

        // Assert no creditor has been set on deployment
        assertEq(account.creditor(), address(0));
        // Assert no liquidator, numeraire and liquidation costs have been defined on deployment
        assertEq(account.liquidator(), address(0));
        assertEq(account.minimumMargin(), 0);
        assertEq(account.numeraire(), address(0));

        vm.warp(time);

        // Open a margin account
        vm.startPrank(users.accountOwner);
        vm.expectEmit();
        emit AccountV5.MarginAccountChanged(address(creditorStable1), Constants.LIQUIDATOR);
        account.openMarginAccount(address(creditorStable1));
        vm.stopPrank();

        // Assert a creditor has been set and other variables updated
        assertEq(account.creditor(), address(creditorStable1));
        assertEq(account.liquidator(), Constants.LIQUIDATOR);
        assertEq(account.minimumMargin(), Constants.MINIMUM_MARGIN);
        assertEq(account.numeraire(), address(mockERC20.stable1));
        assertEq(account.lastActionTimestamp(), time);

        // And: the exposure of the Creditors is updated.
        bytes32 assetKey = bytes32(abi.encodePacked(uint96(0), address(mockERC20.stable1)));
        (uint128 actualExposure,,,) = erc20AM.riskParams(address(creditorStable1), assetKey);
        assertEq(actualExposure, exposure);
    }

    function testFuzz_Success_openMarginAccount_FromNoCreditor_WithdrawalsPaused(uint112 exposure) public {
        // Given: An Account with assets and without Creditor.
        exposure = uint112(bound(exposure, 0, type(uint112).max - 1));
        depositErc20InAccount(account, mockERC20.stable1, exposure);

        // And: Only withdrawals are paused in the Registry.
        vm.warp(35 days);
        vm.prank(users.guardian);
        registry.pause();
        vm.prank(users.owner);
        registry.unpause(true, false);

        // When: accountOwner opens a margin account.
        vm.prank(users.accountOwner);
        account.openMarginAccount(address(creditorStable1));

        // Then: The Creditor is set.
        assertEq(account.creditor(), address(creditorStable1));
    }

    function testFuzz_Success_openMarginAccount_FromDifferentCreditor(
        uint112 exposure,
        uint112 maxExposure,
        uint32 time
    ) public {
        // Given: "exposure" is strictly smaller than "maxExposure".
        exposure = uint112(bound(exposure, 0, type(uint112).max - 1));
        maxExposure = uint112(bound(maxExposure, exposure + 1, type(uint112).max));

        // And: MaxExposure is set for both creditors.
        vm.startPrank(users.riskManager);
        registry.setRiskParametersOfPrimaryAsset(address(creditorUsd), address(mockERC20.stable1), 0, maxExposure, 0, 0);
        registry.setRiskParametersOfPrimaryAsset(
            address(creditorStable1), address(mockERC20.stable1), 0, maxExposure, 0, 0
        );
        vm.stopPrank();

        // And: The account has a different Creditor set.
        vm.prank(users.accountOwner);
        account.openMarginAccount(address(creditorUsd));

        // And: The account has assets deposited.
        depositErc20InAccount(account, mockERC20.stable1, exposure);

        // Assert old creditor has been set.
        assertEq(account.creditor(), address(creditorUsd));
        assertEq(account.liquidator(), address(0));
        assertEq(account.minimumMargin(), 0);
        assertEq(account.numeraire(), address(0)); // USD

        // Assert old creditor has exposure.
        bytes32 assetKey = bytes32(abi.encodePacked(uint96(0), address(mockERC20.stable1)));
        (uint128 actualExposure,,,) = erc20AM.riskParams(address(creditorUsd), assetKey);
        assertEq(actualExposure, exposure);

        vm.warp(time);

        // When: Open a margin account with a new creditor.
        vm.startPrank(users.accountOwner);
        vm.expectEmit();
        emit AccountV5.MarginAccountChanged(address(creditorStable1), Constants.LIQUIDATOR);
        account.openMarginAccount(address(creditorStable1));
        vm.stopPrank();

        // Then: A creditor has been set and other variables updated
        assertEq(account.creditor(), address(creditorStable1));
        assertEq(account.liquidator(), Constants.LIQUIDATOR);
        assertEq(account.minimumMargin(), Constants.MINIMUM_MARGIN);
        assertEq(account.numeraire(), address(mockERC20.stable1));
        assertEq(account.lastActionTimestamp(), time);

        // And: the exposure of the Creditors is updated.
        (actualExposure,,,) = erc20AM.riskParams(address(creditorUsd), assetKey);
        assertEq(actualExposure, 0);
        (actualExposure,,,) = erc20AM.riskParams(address(creditorStable1), assetKey);
        assertEq(actualExposure, exposure);
    }

    function testFuzz_Success_openMarginAccount_DifferentNumeraire(
        address liquidator,
        uint96 minimumMargin,
        uint32 time
    ) public {
        // Confirm initial numeraire is not set for the Account
        assertEq(account.numeraire(), address(0));

        // Update numeraire of the creditor to TOKEN1
        creditorStable1.setNumeraire(address(mockERC20.token1));
        // Update liquidation costs in creditor
        creditorStable1.setMinimumMargin(minimumMargin);
        // Update liquidator in creditor
        creditorStable1.setLiquidator(liquidator);

        vm.warp(time);

        vm.startPrank(users.accountOwner);
        vm.expectEmit();
        emit AccountV5.NumeraireSet(address(mockERC20.token1));
        vm.expectEmit();
        emit AccountV5.MarginAccountChanged(address(creditorStable1), liquidator);
        account.openMarginAccount(address(creditorStable1));
        vm.stopPrank();

        assertEq(account.creditor(), address(creditorStable1));
        assertEq(account.liquidator(), liquidator);
        assertEq(account.numeraire(), address(mockERC20.token1));
        assertEq(account.minimumMargin(), minimumMargin);
        assertEq(account.lastActionTimestamp(), time);
    }

    function testFuzz_Success_openMarginAccount_SameNumeraire(uint32 time) public {
        // Deploy an Account with numeraire set to STABLE1
        address deployedAccount = factory.createAccount(1111, 5, address(0));
        AccountV5(deployedAccount).setNumeraire(address(mockERC20.stable1));
        assertEq(AccountV5(deployedAccount).numeraire(), address(mockERC20.stable1));
        assertEq(creditorStable1.numeraire(), address(mockERC20.stable1));

        vm.warp(time);

        vm.expectEmit();
        emit AccountV5.MarginAccountChanged(address(creditorStable1), Constants.LIQUIDATOR);
        AccountV5(deployedAccount).openMarginAccount(address(creditorStable1));

        assertEq(AccountV5(deployedAccount).liquidator(), Constants.LIQUIDATOR);
        assertEq(AccountV5(deployedAccount).creditor(), address(creditorStable1));
        assertEq(AccountV5(deployedAccount).numeraire(), address(mockERC20.stable1));
        assertEq(AccountV5(deployedAccount).minimumMargin(), Constants.MINIMUM_MARGIN);
        assertEq(AccountV5(deployedAccount).lastActionTimestamp(), time);
    }

    function testFuzz_Success_openMarginAccount_AllAssetTypes(
        uint112 erc20Amount,
        uint8 erc721Id,
        uint112 erc1155Amount
    ) public {
        // Given: An Account with a Creditor and an ERC20, an ERC721 and an ERC1155.
        erc20Amount = uint112(bound(erc20Amount, 1, type(uint112).max - 1));
        erc1155Amount = uint112(bound(erc1155Amount, 1, type(uint112).max - 1));
        depositAllAssetTypes(erc20Amount, erc721Id, erc1155Amount);
        assertExposures(address(creditorStable1), erc20Amount, 1, erc1155Amount);

        // When: accountOwner opens a margin account for a new Creditor.
        vm.prank(users.accountOwner);
        accountExtension.openMarginAccount(address(creditorToken1));

        // Then: All exposures are moved to the new Creditor.
        assertExposures(address(creditorStable1), 0, 0, 0);
        assertExposures(address(creditorToken1), erc20Amount, 1, erc1155Amount);
    }
}
