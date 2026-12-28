/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { TickMath } from "../../../../lib/v4-periphery/lib/v4-core/src/libraries/TickMath.sol";
import { TickMath_Fuzz_Test } from "./_TickMath.fuzz.t.sol";

/**
 * @notice Fuzz tests for the function "getSqrtRatioAtTick" of library "TickMath".
 */
// forge-lint: disable-next-item(unsafe-typecast)
contract GetSqrtRatioAtTick_TickMath_Fuzz_Test is TickMath_Fuzz_Test {
    /* ///////////////////////////////////////////////////////////////
                              SETUP
    /////////////////////////////////////////////////////////////// */

    function setUp() public override {
        TickMath_Fuzz_Test.setUp();
    }

    /*//////////////////////////////////////////////////////////////
                              TESTS
    //////////////////////////////////////////////////////////////*/
    function testFuzz_Revert_getSqrtRatioAtTick_AboveMaximum(int24 tick) public {
        // Given: The tick is above the maximum.
        tick = int24(bound(tick, TickMath.MAX_TICK + 1, type(int24).max));

        // When: The price is calculated.
        // Then: It should revert.
        vm.expectRevert(bytes("T"));
        tickMath.getSqrtRatioAtTick(tick);
    }

    function testFuzz_Revert_getSqrtRatioAtTick_BelowMinimum(int24 tick) public {
        // Given: The tick is below the minimum.
        tick = int24(bound(tick, type(int24).min, TickMath.MIN_TICK - 1));

        // When: The price is calculated.
        // Then: It should revert.
        vm.expectRevert(bytes("T"));
        tickMath.getSqrtRatioAtTick(tick);
    }

    function testFuzz_Revert_getSqrtRatioAtTick_JustOutsideTheLimits(bool above) public {
        // Given: The tick is one step outside its limits.
        int24 tick = above ? TickMath.MAX_TICK + 1 : TickMath.MIN_TICK - 1;

        // When: The price is calculated.
        // Then: It should revert.
        vm.expectRevert(bytes("T"));
        tickMath.getSqrtRatioAtTick(tick);
    }

    function testFuzz_Success_getSqrtRatioAtTick(int24 tick) public view {
        // Given: The tick is within its limits.
        tick = int24(bound(tick, TickMath.MIN_TICK, TickMath.MAX_TICK));

        // When: The price is calculated.
        // Then: It is the price of the library of Uniswap V4.
        assertEq(tickMath.getSqrtRatioAtTick(tick), TickMath.getSqrtPriceAtTick(tick));
    }
}
