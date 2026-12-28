/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { Metadex03Staker_Fuzz_Test } from "../../asset-modules/Metadex03Staker/_Metadex03Staker.fuzz.t.sol";
import { PenaltyWindowsExtension } from "../../../utils/extensions/PenaltyWindowsExtension.sol";

/**
 * @notice Common logic needed by all "PenaltyWindows" fuzz tests.
 */
abstract contract PenaltyWindows_Fuzz_Test is Metadex03Staker_Fuzz_Test {
    /*////////////////////////////////////////////////////////////////
                            TEST CONTRACTS
    /////////////////////////////////////////////////////////////// */

    PenaltyWindowsExtension internal penaltyWindows;

    /* ///////////////////////////////////////////////////////////////
                              SETUP
    /////////////////////////////////////////////////////////////// */

    function setUp() public virtual override {
        Metadex03Staker_Fuzz_Test.setUp();

        penaltyWindows = new PenaltyWindowsExtension();
    }
}
