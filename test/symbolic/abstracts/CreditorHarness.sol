/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { CallsMock } from "../registries/CallsMock.sol";
import { CreditorExtension } from "../../utils/extensions/CreditorExtension.sol";

contract CreditorHarness is CreditorExtension {
    /* //////////////////////////////////////////////////////////////
                                CONSTANTS
    ////////////////////////////////////////////////////////////// */

    CallsMock public immutable CALLS;

    /* //////////////////////////////////////////////////////////////
                                CONSTRUCTOR
    ////////////////////////////////////////////////////////////// */

    constructor(address riskManager_, CallsMock calls) CreditorExtension(riskManager_) {
        CALLS = calls;
    }

    /* //////////////////////////////////////////////////////////////
                                LOGIC
    ////////////////////////////////////////////////////////////// */

    function setRiskManager(address riskManager_) external {
        _setRiskManager(riskManager_);
    }

    function _flashActionCallback(address account, bytes calldata callbackData) internal override {
        (uint256 word0, uint256 word1, bool reverts) =
            CALLS.answerCall(keccak256(abi.encode(callbackAccount, account, callbackData)));
        if (!reverts) return;
        assembly ("memory-safe") {
            mstore(0, word0)
            mstore(32, word1)
            revert(0, 64)
        }
    }
}
