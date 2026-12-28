/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { Scenario_Test } from "./_Scenario.t.sol";

/**
 * @notice Scenario tests for the function "auctionBid" of contract "AccountV5".
 */
abstract contract AuctionBid_Scenario_Test is Scenario_Test {
    /*//////////////////////////////////////////////////////////////
                              TESTS
    //////////////////////////////////////////////////////////////*/

    function testScenario_Success_auctionBid_AssetBoughtFirst(
        uint256[SEED_LENGTH] memory seed,
        uint112 erc20Amount,
        uint112 erc20FirstBid,
        uint256 openPosition,
        address bidder
    ) public {
        // Given: An Account with the asset and an ERC20.
        depositAsset(seed);
        erc20Amount = uint112(bound(erc20Amount, 1, type(uint112).max - 1));
        depositErc20(erc20Amount);

        // And: The liquidation started.
        startLiquidation(openPosition);

        // And: A bidder without the asset or the ERC20.
        vm.assume(bidder != address(0) && bidder.code.length == 0);
        vm.assume(balanceOf(bidder) == 0 && mockERC20.stable2.balanceOf(bidder) == 0);

        // And: A first bid bought the asset and part of the ERC20.
        erc20FirstBid = uint112(bound(erc20FirstBid, 0, erc20Amount - 1));
        bid(assetAmount, erc20FirstBid, bidder);

        // And: The bidder disposed of the asset.
        disposeAsset(bidder);

        // When: A second bid buys the remaining ERC20 with a zero amount for the bought asset.
        bid(0, erc20Amount - erc20FirstBid, bidder);

        // Then: The bidder holds all the ERC20.
        assertEq(mockERC20.stable2.balanceOf(bidder), erc20Amount);

        // And: The Account holds no assets.
        (address[] memory heldAddresses,,) = marginAccount.generateAssetData();
        assertEq(heldAddresses.length, 0);
    }

    function testScenario_Success_auctionBid_AssetBoughtLast(
        uint256[SEED_LENGTH] memory seed,
        uint112 erc20Amount,
        uint112 erc20FirstBid,
        uint256 openPosition,
        address bidder
    ) public {
        // Given: An Account with the asset and an ERC20.
        depositAsset(seed);
        erc20Amount = uint112(bound(erc20Amount, 1, type(uint112).max - 1));
        depositErc20(erc20Amount);

        // And: The liquidation started.
        startLiquidation(openPosition);

        // And: A bidder without the asset or the ERC20.
        vm.assume(bidder != address(0) && bidder.code.length == 0);
        vm.assume(balanceOf(bidder) == 0 && mockERC20.stable2.balanceOf(bidder) == 0);

        // And: A first bid bought part of the ERC20 with a zero amount for the asset.
        erc20FirstBid = uint112(bound(erc20FirstBid, 1, erc20Amount));
        bid(0, erc20FirstBid, bidder);

        // When: A second bid buys the asset and the remaining ERC20.
        bid(assetAmount, erc20Amount - erc20FirstBid, bidder);

        // Then: The bidder holds the asset.
        assertEq(balanceOf(bidder), assetAmount);

        // And: The bidder holds all the ERC20.
        assertEq(mockERC20.stable2.balanceOf(bidder), erc20Amount);

        // And: The Account holds no assets.
        (address[] memory heldAddresses,,) = marginAccount.generateAssetData();
        assertEq(heldAddresses.length, 0);
    }
}
