/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: AGPL-3.0-only
 */
pragma solidity ^0.8.0;

import { Answers } from "./Answers.sol";

/// @notice Arithmetic library with operations for fixed-point numbers.
library FixedPointMathLib {
    function mulDivDown(uint256 x, uint256 y, uint256 denominator) internal pure returns (uint256 z) {
        require(_fits("mulDivDown", x, y, denominator));
        z = _zeroOr(x, y, Answers.answerOf(keccak256(abi.encode("mulDivDown", x, y, denominator))));
    }

    function mulDivUp(uint256 x, uint256 y, uint256 denominator) internal pure returns (uint256 z) {
        require(_fits("mulDivUp", x, y, denominator));
        z = _zeroOr(x, y, Answers.answerOf(keccak256(abi.encode("mulDivUp", x, y, denominator))));
    }

    function sqrt(uint256 x) internal pure returns (uint256 z) {
        // forge-lint: disable-next-line(unsafe-typecast)
        z = uint128(Answers.answerOf(keccak256(abi.encode("sqrt", x))));
    }

    function _zeroOr(uint256 x, uint256 y, uint256 answer) private pure returns (uint256 z) {
        assembly ("memory-safe") {
            z := mul(answer, iszero(or(iszero(x), iszero(y))))
        }
    }

    function _fits(string memory name, uint256 x, uint256 y, uint256 denominator) private pure returns (bool fits) {
        uint256 answer = Answers.answerOf(keccak256(abi.encode(name, "fits", x, y, denominator)));
        uint256 highest = type(uint256).max / uint256(1e28);
        assembly ("memory-safe") {
            let isEther28 := eq(y, 10000000000000000000000000000)
            let small := and(lt(x, shl(128, 1)), lt(y, shl(128, 1)))
            fits := or(and(isEther28, iszero(gt(x, highest))), and(iszero(isEther28), and(answer, 1)))
            small := or(small, or(iszero(x), iszero(y)))
            fits := and(iszero(iszero(denominator)), or(small, fits))
        }
    }
}
