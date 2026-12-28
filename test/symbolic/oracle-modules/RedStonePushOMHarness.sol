/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { RedStonePushOM } from "../../../src/oracle-modules/RedStonePushOM.sol";

contract RedStonePushOMHarness is RedStonePushOM {
    /* //////////////////////////////////////////////////////////////
                                CONSTRUCTOR
    ////////////////////////////////////////////////////////////// */

    constructor(address owner_, address registry_) RedStonePushOM(owner_, registry_) { }

    /* //////////////////////////////////////////////////////////////
                                LOGIC
    ////////////////////////////////////////////////////////////// */

    function getInOracleModule(address oracle) public view returns (bool) {
        return inOracleModule[oracle];
    }
}
