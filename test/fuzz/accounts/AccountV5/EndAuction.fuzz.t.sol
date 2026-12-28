/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { AccountErrors } from "../../../../src/libraries/Errors.sol";
import { AccountsGuard } from "../../../../src/accounts/helpers/AccountsGuard.sol";
import { AccountV5_Fuzz_Test } from "./_AccountV5.fuzz.t.sol";

/**
 * @notice Fuzz tests for the function "endAuction" of contract "AccountV5".
 */
contract endAuction_AccountV5_Fuzz_Test is AccountV5_Fuzz_Test {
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

    function testFuzz_Revert_endAuction(address nonLiquidator) public {
        vm.assume(nonLiquidator != accountExtension.liquidator());

        vm.prank(nonLiquidator);
        vm.expectRevert(AccountErrors.OnlyLiquidator.selector);
        accountExtension.endAuction();
    }

    function testFuzz_Revert_AuctionBuy_Reentered() public {
        // Reentrancy guard is in locked state.
        accountsGuard.setAccount(address(1));

        vm.prank(accountExtension.liquidator());
        vm.expectRevert(AccountsGuard.Reentered.selector);
        accountExtension.endAuction();
    }

    function testFuzz_Success_endAuction_Paused(uint112 exposure) public {
        // Given: An Account with an ERC20 that is in an auction.
        exposure = uint112(bound(exposure, 0, type(uint112).max - 1));
        depositErc20InAccount(mockERC20.stable1, exposure, users.accountOwner, address(accountExtension));
        accountExtension.setInAuction();

        // And: The Accounts Guard is paused.
        vm.prank(users.owner);
        accountsGuard.setPauseFlag(true);

        // When: The Liquidator calls "endAuction" on the Account.
        vm.prank(accountExtension.liquidator());
        accountExtension.endAuction();

        // Then: The Account is not in an auction.
        assertFalse(accountExtension.inAuction());
    }

    function testFuzz_Success_endAuction() public {
        // Set "inAuction" to true;
        accountExtension.setInAuction();
        assertEq(accountExtension.inAuction(), true);

        // Calling endAuction() should set "inAuction" to false.
        vm.prank(accountExtension.liquidator());
        accountExtension.endAuction();

        assertEq(accountExtension.inAuction(), false);
    }
}
