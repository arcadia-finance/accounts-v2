/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: MIT
 */
pragma solidity ^0.8.4;

import { Answers } from "../../DefaultUniswapV4AM/summaries/Answers.sol";

/// @notice Arithmetic library with operations for fixed-point numbers.
library FixedPointMathLib {
    function cbrtWad(uint256 x) internal pure returns (uint256 z) {
        // forge-lint: disable-next-line(unsafe-typecast)
        z = uint128(Answers.answerOf(keccak256(abi.encode("cbrtWad", x))));
    }
}
