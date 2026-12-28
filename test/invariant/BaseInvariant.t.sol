/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { BaseHandler } from "./handlers/BaseHandler.sol";
import { Fuzz_Test } from "../fuzz/Fuzz.t.sol";

/**
 * @notice Common logic needed by all invariant tests, with or without accounts.
 */
abstract contract BaseInvariant_Test is Fuzz_Test {
    /* //////////////////////////////////////////////////////////////
                             TEST CONTRACTS
    ////////////////////////////////////////////////////////////// */

    BaseHandler[] internal handlers;

    /* //////////////////////////////////////////////////////////////
                             HELPER FUNCTIONS
    ////////////////////////////////////////////////////////////// */

    function targetHandlers() internal {
        // The fuzzer calls every handler, the switch that holds the block only on the first.
        bytes4[] memory selectors = new bytes4[](1);
        selectors[0] = BaseHandler.holdTheBlock.selector;
        for (uint256 i; i < handlers.length; ++i) {
            targetContract(address(handlers[i]));
            if (i > 0) excludeSelector(FuzzSelector({ addr: address(handlers[i]), selectors: selectors }));
        }
    }

    function nextSeed(uint256 seed) internal pure returns (uint256 next) {
        next = uint256(keccak256(abi.encode(seed)));
    }

    /* //////////////////////////////////////////////////////////////
                               INVARIANTS
    ////////////////////////////////////////////////////////////// */

    function invariant_revertsOnlyForExpectedReasons() public view {
        for (uint256 i; i < handlers.length; ++i) {
            assertEq(handlers[i].ghostUnexpectedReverts(), 0);
            assertEq(handlers[i].ghostUnexpectedSuccesses(), 0);
        }
    }
}
