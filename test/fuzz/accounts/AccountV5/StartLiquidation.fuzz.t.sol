/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { AccountErrors } from "../../../../src/libraries/Errors.sol";
import { AccountsGuard } from "../../../../src/accounts/helpers/AccountsGuard.sol";
import { AccountV5Extension } from "../../../utils/extensions/AccountV5Extension.sol";
import { AccountV5_Fuzz_Test } from "./_AccountV5.fuzz.t.sol";
import { AssetValueAndRiskFactors } from "../../../../src/libraries/AssetValuationLib.sol";
import { AssetValuationLibExtension } from "../../../utils/extensions/AssetValuationLibExtension.sol";
import { ICreditor } from "../../../../src/interfaces/ICreditor.sol";
import { OracleModule } from "../../../../src/oracle-modules/abstracts/AbstractOM.sol";
import { StdStorage, stdStorage } from "../../../../lib/forge-std/src/Test.sol";

/**
 * @notice Fuzz tests for the "startLiquidation" of contract "AccountV5".
 */
// forge-lint: disable-next-item(unsafe-typecast)
contract startLiquidation_AccountV5_Fuzz_Test is AccountV5_Fuzz_Test {
    using stdStorage for StdStorage;
    /* ///////////////////////////////////////////////////////////////
                             VARIABLES
    /////////////////////////////////////////////////////////////// */

    AccountV5Extension internal accountExtension2;
    AssetValuationLibExtension internal assetValuationLib;

    /* ///////////////////////////////////////////////////////////////
                              SETUP
    /////////////////////////////////////////////////////////////// */

    function setUp() public override {
        AccountV5_Fuzz_Test.setUp();

        vm.prank(users.accountOwner);
        accountExtension2 = new AccountV5Extension(address(factory), address(accountsGuard), address(0));
        stdstore.target(address(factory))
            .sig(factory.isAccount.selector)
            .with_key(address(accountExtension2))
            .checked_write(true);

        assetValuationLib = new AssetValuationLibExtension();
    }

    /*//////////////////////////////////////////////////////////////
                              TESTS
    //////////////////////////////////////////////////////////////*/

    function testFuzz_Revert_startLiquidation_NonLiquidator(address nonLiquidator, address liquidationInitiator)
        public
    {
        // Given: Caller is not the Liquidator.
        vm.assume(nonLiquidator != accountExtension.liquidator());

        // When: Caller calls "startLiquidation" on the Account.
        // Then: It reverts.
        vm.prank(nonLiquidator);
        vm.expectRevert(AccountErrors.OnlyLiquidator.selector);
        accountExtension.startLiquidation(liquidationInitiator);
    }

    function testFuzz_Revert_startLiquidation_Reentered(address liquidationInitiator) public {
        // Reentrancy guard is in locked state.
        accountsGuard.setAccount(address(1));

        // Should revert if the reentrancy guard is locked.
        vm.startPrank(accountExtension.liquidator());
        vm.expectRevert(AccountsGuard.Reentered.selector);
        accountExtension.startLiquidation(liquidationInitiator);
        vm.stopPrank();
    }

    function testFuzz_Revert_startLiquidation_InactiveOracle(
        uint112 depositAmount,
        uint256 openDebt,
        uint32 time,
        address liquidationInitiator
    ) public {
        // Given: An Account with an ERC20 and an open position.
        depositAmount = uint112(bound(depositAmount, 1, type(uint112).max - 1));
        depositErc20InAccount(mockERC20.token1, depositAmount, users.accountOwner, address(accountExtension));
        creditorStable1.setOpenPosition(address(accountExtension), openDebt);

        // And: The last update of the oracle is at least the cutoff time ago.
        time = uint32(bound(time, block.timestamp + 2 days, type(uint32).max));
        vm.warp(time);

        // When: The Liquidator calls "startLiquidation" on the Account.
        // Then: It reverts.
        vm.prank(accountExtension.liquidator());
        vm.expectRevert(OracleModule.InactiveOracle.selector);
        accountExtension.startLiquidation(liquidationInitiator);
    }

    function testFuzz_Revert_startLiquidation_CreditorReverts(
        uint112 depositAmount,
        bytes4 selector,
        address liquidationInitiator
    ) public {
        // Given: An Account with an ERC20.
        depositAmount = uint112(bound(depositAmount, 1, type(uint112).max - 1));
        depositErc20InAccount(mockERC20.token1, depositAmount, users.accountOwner, address(accountExtension));

        // And: The Creditor reverts on "startLiquidation".
        vm.mockCallRevert(
            address(creditorStable1),
            abi.encodeCall(ICreditor.startLiquidation, (liquidationInitiator, accountExtension.minimumMargin())),
            abi.encodePacked(selector)
        );

        // When: The Liquidator calls "startLiquidation" on the Account.
        // Then: It reverts.
        vm.prank(accountExtension.liquidator());
        vm.expectRevert(selector);
        accountExtension.startLiquidation(liquidationInitiator);
    }

    function testFuzz_Revert_startLiquidation_notLiquidatable_usedMarginSmallerThanLiquidationValue(
        uint96 minimumMargin,
        uint256 openDebt,
        uint112 depositAmountToken1,
        address liquidationInitiator
    ) public {
        // "exposure" is strictly smaller than "maxExposure".
        depositAmountToken1 = uint112(bound(depositAmountToken1, 1, type(uint112).max - 1));

        address[] memory assetAddresses = new address[](1);
        assetAddresses[0] = address(mockERC20.token1);

        uint256[] memory assetIds = new uint256[](1);
        assetIds[0] = 0;

        uint256[] memory assetAmounts = new uint256[](1);
        assetAmounts[0] = depositAmountToken1;

        // Initialize Account and set open position on creditor
        vm.prank(address(factory));
        accountExtension2.initialize(users.accountOwner, address(registry), address(creditorToken1));
        accountExtension2.setMinimumMargin(minimumMargin);
        stdstore.target(address(factory))
            .sig(factory.isAccount.selector)
            .with_key(address(accountExtension2))
            .checked_write(true);

        AssetValueAndRiskFactors[] memory assetAndRiskValues = registry.getValuesInNumeraire(
            accountExtension2.numeraire(), accountExtension2.creditor(), assetAddresses, assetIds, assetAmounts
        );

        // Given : openDebt > 0 and the liquidation value is greater than or equal to used margin.
        uint256 liquidationValue = assetValuationLib.calculateLiquidationValue(assetAndRiskValues);
        vm.assume(liquidationValue > minimumMargin);
        uint256 maxOpenDebt = type(uint112).max - minimumMargin;
        if (liquidationValue - minimumMargin < maxOpenDebt) maxOpenDebt = liquidationValue - minimumMargin;
        openDebt = bound(openDebt, 1, maxOpenDebt);
        creditorToken1.setOpenPosition(address(accountExtension2), openDebt);

        // Mint and approve token1 tokens
        vm.startPrank(users.tokenCreator);
        mockERC20.token1.mint(users.accountOwner, depositAmountToken1);
        vm.startPrank(users.accountOwner);
        mockERC20.token1.approve(address(accountExtension2), type(uint256).max);

        // Deposit stable1 token in account
        accountExtension2.deposit(assetAddresses, assetIds, assetAmounts);

        // Then : Account should not be liquidatable as openDebt > 0 and liquidationValue > usedMargin
        vm.startPrank(accountExtension2.liquidator());
        vm.expectRevert(AccountErrors.AccountNotLiquidatable.selector);
        accountExtension2.startLiquidation(liquidationInitiator);
        vm.stopPrank();
    }

    function testFuzz_Revert_startLiquidation_notLiquidatable_zeroOpenDebt(
        uint96 minimumMargin,
        address liquidationInitiator
    ) public {
        // Given : openDebt = 0
        uint256 openDebt = 0;

        // Initialize Account and set open position on creditor
        vm.prank(address(factory));
        accountExtension2.initialize(users.accountOwner, address(registry), address(creditorToken1));
        accountExtension2.setMinimumMargin(minimumMargin);
        creditorToken1.setOpenPosition(address(accountExtension2), openDebt);
        stdstore.target(address(factory))
            .sig(factory.isAccount.selector)
            .with_key(address(accountExtension2))
            .checked_write(true);

        // Assert openDebt of Account == 0
        assert(creditorToken1.getOpenPosition(address(accountExtension2)) == 0);

        // Then : Account should not be liquidatable as openDebt == 0
        vm.startPrank(accountExtension2.liquidator());
        vm.expectRevert(AccountErrors.AccountNotLiquidatable.selector);
        accountExtension2.startLiquidation(liquidationInitiator);
        vm.stopPrank();
    }

    function testFuzz_Success_startLiquidation_Paused(uint256 openDebt, address liquidationInitiator) public {
        // Given: An Account with an open position and without assets.
        openDebt = bound(openDebt, 1, type(uint256).max - accountExtension.minimumMargin());
        creditorStable1.setOpenPosition(address(accountExtension), openDebt);

        // And: The Accounts Guard is paused.
        vm.prank(users.owner);
        accountsGuard.setPauseFlag(true);

        // When: The Liquidator calls "startLiquidation" on the Account.
        vm.prank(accountExtension.liquidator());
        accountExtension.startLiquidation(liquidationInitiator);

        // Then: The Account is in an auction.
        assertTrue(accountExtension.inAuction());
    }

    function testFuzz_Success_startLiquidation(
        uint96 minimumMargin,
        uint256 openDebt,
        uint112 depositAmountToken1,
        address liquidationInitiator,
        uint32 time
    ) public {
        // "exposure" is strictly smaller than "maxExposure".
        depositAmountToken1 = uint112(bound(depositAmountToken1, 1, type(uint112).max - 1));

        AssetValueAndRiskFactors[] memory assetAndRiskValues;
        {
            address[] memory assetAddresses = new address[](1);
            assetAddresses[0] = address(mockERC20.token1);

            uint256[] memory assetIds = new uint256[](1);
            assetIds[0] = 0;

            uint256[] memory assetAmounts = new uint256[](1);
            assetAmounts[0] = depositAmountToken1;

            // Given: Account is initialized and an open position is set on creditor
            vm.prank(address(factory));
            accountExtension2.initialize(users.accountOwner, address(registry), address(creditorToken1));
            accountExtension2.setMinimumMargin(minimumMargin);
            stdstore.target(address(factory))
                .sig(factory.isAccount.selector)
                .with_key(address(accountExtension2))
                .checked_write(true);

            assetAndRiskValues = registry.getValuesInNumeraire(
                accountExtension2.numeraire(), accountExtension2.creditor(), assetAddresses, assetIds, assetAmounts
            );

            // Given : openDebt > 0 and the liquidation value is smaller than used margin.
            uint256 liquidationValue = assetValuationLib.calculateLiquidationValue(assetAndRiskValues);
            vm.assume(liquidationValue < type(uint112).max);
            openDebt = bound(
                openDebt,
                liquidationValue > minimumMargin ? liquidationValue - minimumMargin + 1 : 1,
                type(uint112).max - minimumMargin
            );
            creditorToken1.setOpenPosition(address(accountExtension2), openDebt);

            // Mint and approve stable1 tokens
            vm.prank(users.tokenCreator);
            mockERC20.token1.mint(users.accountOwner, depositAmountToken1);
            vm.startPrank(users.accountOwner);
            mockERC20.token1.approve(address(accountExtension2), type(uint256).max);

            // Deposit stable1 token in account
            accountExtension2.deposit(assetAddresses, assetIds, assetAmounts);
            vm.stopPrank();
        }

        // Warp time
        time = uint32(bound(time, 2 days, type(uint32).max));
        vm.warp(time);
        // Update updatedAt to avoid InactiveOracle() reverts.
        vm.prank(users.transmitter);
        mockOracles.token1ToUsd.transmit(int256(rates.token1ToUsd));

        // When: The liquidator initiates a liquidation
        vm.startPrank(accountExtension2.liquidator());
        (
            address[] memory assetAddresses_,
            uint256[] memory assetIds_,
            uint256[] memory assetAmounts_,
            address creditor_,
            uint96 minimumMargin_,
            uint256 totalOpenDebt,
            AssetValueAndRiskFactors[] memory assetAndRiskValues_
        ) = accountExtension2.startLiquidation(liquidationInitiator);
        vm.stopPrank();

        // Then: Account should be liquidatable and return specific values.
        assertEq(accountExtension2.inAuction(), true);
        assertEq(assetAddresses_[0], address(mockERC20.token1));
        assertEq(assetIds_[0], 0);
        assertEq(assetAmounts_[0], mockERC20.token1.balanceOf(address(accountExtension2)));
        assertEq(creditor_, accountExtension2.creditor());
        assertEq(minimumMargin_, minimumMargin);
        assertEq(totalOpenDebt, ICreditor(accountExtension2.creditor()).getOpenPosition(address(accountExtension2)));
        assertEq(assetAndRiskValues_[0].assetValue, assetAndRiskValues[0].assetValue);
        assertEq(assetAndRiskValues_[0].collateralFactor, assetAndRiskValues[0].collateralFactor);
        assertEq(assetAndRiskValues_[0].liquidationFactor, assetAndRiskValues[0].liquidationFactor);

        // And: lastActionTimestamp is updated.
        assertEq(accountExtension2.lastActionTimestamp(), time);
    }

    function testFuzz_Success_startLiquidation_AllAssetTypes(
        uint112 erc20Amount,
        uint8 erc721Id,
        uint112 erc1155Amount,
        uint256 openDebt,
        address liquidationInitiator
    ) public {
        // Given: An Account with an ERC20, an ERC721 and an ERC1155.
        erc20Amount = uint112(bound(erc20Amount, 1, type(uint112).max - 1));
        erc1155Amount = uint112(bound(erc1155Amount, 1, type(uint112).max - 1));
        (address[] memory assetAddresses, uint256[] memory assetIds, uint256[] memory assetAmounts) =
            depositAllAssetTypes(erc20Amount, erc721Id, erc1155Amount);

        // And: The Account is liquidatable.
        openDebt = bound(
            openDebt, accountExtension.getLiquidationValue() + 1, type(uint256).max - accountExtension.minimumMargin()
        );
        creditorStable1.setOpenPosition(address(accountExtension), openDebt);

        // When: The Liquidator calls "startLiquidation" on the Account.
        vm.prank(accountExtension.liquidator());
        (
            address[] memory assetAddresses_,
            uint256[] memory assetIds_,
            uint256[] memory assetAmounts_,,,,
            AssetValueAndRiskFactors[] memory assetAndRiskValues
        ) = accountExtension.startLiquidation(liquidationInitiator);

        // Then: All assets are returned.
        assertEq(assetAddresses_, assetAddresses);
        assertEq(assetIds_, assetIds);
        assertEq(assetAmounts_, assetAmounts);
        assertEq(assetAndRiskValues.length, 3);
    }
}
