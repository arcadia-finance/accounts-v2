/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { Fuzz_Test } from "../Fuzz.t.sol";

/**
 * @notice Common logic needed by all "Factory" fuzz tests.
 */
abstract contract Factory_Fuzz_Test is Fuzz_Test {
    /* ///////////////////////////////////////////////////////////////
                             VARIABLES
    /////////////////////////////////////////////////////////////// */

    /* ///////////////////////////////////////////////////////////////
                              SETUP
    /////////////////////////////////////////////////////////////// */

    function setUp() public virtual override(Fuzz_Test) {
        Fuzz_Test.setUp();
    }

    /* ///////////////////////////////////////////////////////////////
                          HELPER FUNCTIONS
    /////////////////////////////////////////////////////////////// */

    function transferAccount(uint8 method, address from, address to, address account_, uint256 id, bytes memory data)
        internal
    {
        if (method % 4 == 0) factory.safeTransferFrom(from, to, account_);
        else if (method % 4 == 1) factory.safeTransferFrom(from, to, id);
        else if (method % 4 == 2) factory.safeTransferFrom(from, to, id, data);
        // forge-lint: disable-next-line(erc20-unchecked-transfer)
        else factory.transferFrom(from, to, id);
    }
}
