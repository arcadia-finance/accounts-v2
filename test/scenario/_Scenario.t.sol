/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { AccountV5 } from "../../src/accounts/AccountV5.sol";
import { Constants } from "../utils/Constants.sol";
import { Fuzz_Test } from "../fuzz/Fuzz.t.sol";

/**
 * @notice Common logic needed by all scenario tests.
 */
abstract contract Scenario_Test is Fuzz_Test {
    /* ///////////////////////////////////////////////////////////////
                              CONSTANTS
    /////////////////////////////////////////////////////////////// */

    uint256 internal constant SEED_LENGTH = 10;

    /* ///////////////////////////////////////////////////////////////
                              VARIABLES
    /////////////////////////////////////////////////////////////// */

    address internal asset;
    uint256 internal assetId;
    uint256 internal assetAmount;
    address[] internal auctionAssetAddresses;
    uint256[] internal auctionAssetIds;

    /* ///////////////////////////////////////////////////////////////
                            TEST CONTRACTS
    /////////////////////////////////////////////////////////////// */

    AccountV5 internal marginAccount;

    /* ///////////////////////////////////////////////////////////////
                         ASSET MODULE STEPS
    /////////////////////////////////////////////////////////////// */

    function mintAsset(uint256[SEED_LENGTH] memory seed) internal virtual;

    function allowAsset(uint256[SEED_LENGTH] memory seed) internal virtual;

    function approveAsset() internal virtual;

    function disposeAsset(address holder) internal virtual;

    function balanceOf(address holder) internal view virtual returns (uint256 balance);

    /* ///////////////////////////////////////////////////////////////
                            ACCOUNT STEPS
    /////////////////////////////////////////////////////////////// */

    function deployMarginAccount() internal {
        creditorUsd.setLiquidator(Constants.LIQUIDATOR);

        vm.prank(users.accountOwner);
        marginAccount = AccountV5(factory.createAccount(1, 5, address(creditorUsd)));
    }

    function depositAsset(uint256[SEED_LENGTH] memory seed) internal {
        mintAsset(seed);
        allowAsset(seed);
        approveAsset();

        vm.prank(users.accountOwner);
        marginAccount.deposit(toArray(asset), toArray(assetId), toArray(assetAmount));
    }

    function depositErc20(uint256 amount) internal {
        vm.prank(users.tokenCreator);
        mockERC20.stable2.mint(users.accountOwner, amount);

        vm.startPrank(users.accountOwner);
        mockERC20.stable2.approve(address(marginAccount), amount);
        marginAccount.deposit(toArray(address(mockERC20.stable2)), toArray(uint256(0)), toArray(amount));
        vm.stopPrank();
    }

    function withdrawAsset(uint256 amount) internal {
        vm.prank(users.accountOwner);
        marginAccount.withdraw(toArray(asset), toArray(assetId), toArray(amount));
    }

    function startLiquidation(uint256 openPosition) internal {
        uint256 liquidationValue = marginAccount.getLiquidationValue();
        uint256 minimumMargin = marginAccount.minimumMargin();
        openPosition = bound(
            openPosition,
            liquidationValue >= minimumMargin ? liquidationValue - minimumMargin + 1 : 1,
            type(uint256).max - minimumMargin
        );
        creditorUsd.setOpenPosition(address(marginAccount), openPosition);

        vm.prank(Constants.LIQUIDATOR);
        (auctionAssetAddresses, auctionAssetIds,,,,,) = marginAccount.startLiquidation(users.liquidityProvider);
    }

    function bid(uint256 assetBid, uint256 erc20Bid, address bidder) internal {
        uint256[] memory assetAmounts = new uint256[](auctionAssetAddresses.length);
        for (uint256 i; i < auctionAssetAddresses.length; ++i) {
            if (auctionAssetAddresses[i] == asset && auctionAssetIds[i] == assetId) assetAmounts[i] = assetBid;
            else if (auctionAssetAddresses[i] == address(mockERC20.stable2)) assetAmounts[i] = erc20Bid;
        }

        vm.prank(Constants.LIQUIDATOR);
        marginAccount.auctionBid(auctionAssetAddresses, auctionAssetIds, assetAmounts, bidder);
    }

    function toArray(address element) internal pure returns (address[] memory array) {
        array = new address[](1);
        array[0] = element;
    }

    function toArray(uint256 element) internal pure returns (uint256[] memory array) {
        array = new uint256[](1);
        array[0] = element;
    }
}
