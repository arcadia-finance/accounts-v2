/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: MIT
 */
pragma solidity ^0.8.0;

import { Answers } from "./Answers.sol";
import { Vm } from "../../../../../lib/forge-std/src/Vm.sol";

/// @title Math library for computing sqrt prices from ticks and vice versa
library TickMath {
    Vm private constant VM = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));

    error InvalidTick(int24 tick);

    int24 internal constant MIN_TICK = -887_272;
    int24 internal constant MAX_TICK = 887_272;

    uint160 internal constant MIN_SQRT_PRICE = 4_295_128_739;
    uint160 internal constant MAX_SQRT_PRICE = 1_461_446_703_485_210_103_287_273_052_203_988_822_378_723_970_342;

    function getSqrtPriceAtTick(int24 tick) internal pure returns (uint160 sqrtPriceX96) {
        if (tick < MIN_TICK || tick > MAX_TICK) revert InvalidTick(tick);
        uint256 answer = Answers.answerOf(keccak256(abi.encode("getSqrtPriceAtTick", tick)));
        VM.assume(answer >= MIN_SQRT_PRICE && answer <= MAX_SQRT_PRICE);
        // forge-lint: disable-next-line(unsafe-typecast)
        sqrtPriceX96 = uint160(answer);
    }
}
