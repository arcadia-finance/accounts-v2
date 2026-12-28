/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { AccountV5_Fuzz_Test } from "./_AccountV5.fuzz.t.sol";
import { AccountV5Extension } from "../../../utils/extensions/AccountV5Extension.sol";

/**
 * @notice Fuzz tests for the function "constructor" of contract "AccountV5".
 */
contract Constructor_AccountV5_Fuzz_Test is AccountV5_Fuzz_Test {
    /* ///////////////////////////////////////////////////////////////
                              SETUP
    /////////////////////////////////////////////////////////////// */

    // forge-lint: disable-next-item(empty-block)
    function setUp() public override { }

    /*//////////////////////////////////////////////////////////////
                              TESTS
    //////////////////////////////////////////////////////////////*/
    function testFuzz_Success_constructor(address factory_, address merklDistributor) public {
        vm.prank(users.owner);
        AccountV5Extension account_ = new AccountV5Extension(factory_, address(accountsGuard), merklDistributor);

        assertEq(account_.FACTORY(), factory_);
        assertEq(address(account_.MERKL_DISTRIBUTOR()), merklDistributor);
        assertEq(account_.getCoolDownPeriod(), 5 minutes);
    }
}
