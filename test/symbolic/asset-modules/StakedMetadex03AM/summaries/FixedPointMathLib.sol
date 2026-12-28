/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: AGPL-3.0-only
 */
pragma solidity ^0.8.0;

import { Answers } from "../../DefaultUniswapV4AM/summaries/Answers.sol";

/// @notice Arithmetic library with operations for fixed-point numbers.
library FixedPointMathLib {
    function mulDivDown(uint256 x, uint256 y, uint256 denominator) internal pure returns (uint256 z) {
        bytes memory inputs = abi.encode("mulDivDown", x, y, denominator);
        if (denominator != 10_000) _requireFits(inputs);
        z = Answers.answerOf(keccak256(inputs));
    }

    function mulDivUp(uint256 x, uint256 y, uint256 denominator) internal pure returns (uint256 z) {
        bytes memory inputs = abi.encode("mulDivUp", x, y, denominator);
        _requireFits(inputs);
        z = Answers.answerOf(keccak256(inputs));
    }

    function sqrt(uint256 x) internal pure returns (uint256 z) {
        z = Answers.answerOf(keccak256(abi.encode("sqrt", x)));
    }

    function _requireFits(bytes memory inputs) private pure {
        require(Answers.answerOf(keccak256(abi.encode("reverts", inputs))) == 0);
    }
}
