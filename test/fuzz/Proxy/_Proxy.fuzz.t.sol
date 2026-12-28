/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { Fuzz_Test } from "../Fuzz.t.sol";

import { Proxy } from "../../../src/Proxy.sol";
import { WETH } from "../../../lib/solmate/src/tokens/WETH.sol";

/**
 * @notice Common logic needed by all "Proxy" fuzz tests.
 */
abstract contract Proxy_Fuzz_Test is Fuzz_Test {
    /* ///////////////////////////////////////////////////////////////
                            TEST CONTRACTS
    /////////////////////////////////////////////////////////////// */

    WETH internal implementation;
    WETH internal proxy;

    /* ///////////////////////////////////////////////////////////////
                              SETUP
    /////////////////////////////////////////////////////////////// */

    function setUp() public virtual override(Fuzz_Test) {
        implementation = new WETH();
        proxy = WETH(payable(address(new Proxy(address(implementation)))));
    }
}
