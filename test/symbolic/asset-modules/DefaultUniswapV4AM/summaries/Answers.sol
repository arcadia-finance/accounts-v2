/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { Vm } from "../../../../../lib/forge-std/src/Vm.sol";

/**
 * @notice Answers a summarised function with the same symbolic word for the same inputs.
 */
library Answers {
    Vm private constant VM = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));
    address internal constant ANSWERS = address(uint160(uint256(keccak256("summaries.answers"))));

    function answerOf(bytes32 inputs) internal pure returns (uint256 answer) {
        function(bytes32) internal view returns (uint256) load = _load;
        function(bytes32) internal pure returns (uint256) loadPure;
        assembly ("memory-safe") {
            loadPure := load
        }
        answer = loadPure(inputs);
    }

    function _load(bytes32 inputs) private view returns (uint256 answer) {
        answer = uint256(VM.load(ANSWERS, inputs));
    }
}
