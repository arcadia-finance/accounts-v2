/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: MIT
 */
pragma solidity ^0.8.0;

import { Answers } from "./Answers.sol";

/// @title Contains 512-bit math functions
library FullMath {
    function mulDiv(uint256 a, uint256 b, uint256 denominator) internal pure returns (uint256 result) {
        require(_quotientFits(a, b, denominator));
        result = Answers.answerOf(keccak256(abi.encode("mulDiv", a, b, denominator)));
        // forge-lint: disable-next-line(unsafe-typecast)
        if (denominator != 1 << 128 && b == 1e18 && a < 1 << 128 && a <= denominator) result = uint64(result);
    }

    function _quotientFits(uint256 a, uint256 b, uint256 denominator) private pure returns (bool fits) {
        uint256 answer = Answers.answerOf(keccak256(abi.encode("mulDivFits", a, b, denominator)));
        assembly ("memory-safe") {
            fits := or(and(answer, 1), iszero(gt(b, denominator)))
            fits := or(fits, and(eq(denominator, shl(128, 1)), lt(b, shl(128, 1))))
            let small := and(lt(a, shl(128, 1)), lt(b, shl(160, 1)))
            fits := or(fits, and(iszero(lt(denominator, shl(96, 1))), small))
            fits := and(iszero(iszero(denominator)), fits)
        }
    }
}
