/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { ReentrancyGuard } from "../../../lib/solmate/src/utils/ReentrancyGuard.sol";

contract ReentrancyGuardHarness is ReentrancyGuard {
    /* //////////////////////////////////////////////////////////////
                                LOGIC
    ////////////////////////////////////////////////////////////// */

    function callTarget(address target, bytes calldata data) external nonReentrant returns (bytes memory result) {
        bool success;
        (success, result) = target.call(data);
        if (success) return result;
        assembly ("memory-safe") {
            revert(add(result, 32), mload(result))
        }
    }
}
