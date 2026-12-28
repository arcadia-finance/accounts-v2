/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { Fuzz_Test } from "../../Fuzz.t.sol";
import { RedStonePushOM } from "../../../../src/oracle-modules/RedStonePushOM.sol";

/**
 * @notice Fuzz tests for the function "constructor" of contract "RedStonePushOM".
 */
contract Constructor_RedStonePushOM_Fuzz_Test is Fuzz_Test {
    /* ///////////////////////////////////////////////////////////////
                              SETUP
    /////////////////////////////////////////////////////////////// */

    // forge-lint: disable-next-item(empty-block)
    function setUp() public override { }

    /*//////////////////////////////////////////////////////////////
                              TESTS
    //////////////////////////////////////////////////////////////*/
    function testFuzz_Success_constructor(address owner_, address registry_) public {
        RedStonePushOM redStonePushOM = new RedStonePushOM(owner_, registry_);

        assertEq(redStonePushOM.owner(), owner_);
        assertEq(redStonePushOM.REGISTRY(), registry_);
    }
}
