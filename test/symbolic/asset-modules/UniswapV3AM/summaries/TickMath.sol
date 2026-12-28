/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: GPL-2.0-or-later
 */
pragma solidity ^0.8.0;

import { Answers } from "../../DefaultUniswapV4AM/summaries/Answers.sol";
import { Vm } from "../../../../../lib/forge-std/src/Vm.sol";

/// @title Math library for computing sqrt prices from ticks and vice versa
library TickMath {
    Vm private constant VM = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));

    int24 internal constant MIN_TICK = -887_272;
    int24 internal constant MAX_TICK = 887_272;

    uint160 internal constant MIN_SQRT_RATIO = 4_295_128_739;
    uint160 internal constant MAX_SQRT_RATIO = 1_461_446_703_485_210_103_287_273_052_203_988_822_378_723_970_342;

    function getSqrtRatioAtTick(int24 tick) internal pure returns (uint160 sqrtPriceX96) {
        require(tick >= MIN_TICK && tick <= MAX_TICK, "T");
        uint256 answer = Answers.answerOf(keccak256(abi.encode("getSqrtRatioAtTick", tick)));
        VM.assume(answer >= MIN_SQRT_RATIO && answer <= MAX_SQRT_RATIO);
        // forge-lint: disable-next-line(unsafe-typecast)
        sqrtPriceX96 = uint160(answer);
    }
}
