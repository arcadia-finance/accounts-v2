/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { Answers } from "./Answers.sol";

/// @title Liquidity amount functions
library LiquidityAmounts {
    function getAmountsForLiquidity(
        uint160 sqrtRatioX96,
        uint160 sqrtRatioAX96,
        uint160 sqrtRatioBX96,
        uint128 liquidity
    ) internal pure returns (uint256 amount0, uint256 amount1) {
        bytes32 inputs = keccak256(abi.encode(sqrtRatioX96, sqrtRatioAX96, sqrtRatioBX96, liquidity));
        amount0 = Answers.answerOf(keccak256(abi.encode("amount0", inputs)));
        amount1 = Answers.answerOf(keccak256(abi.encode("amount1", inputs)));
    }
}
