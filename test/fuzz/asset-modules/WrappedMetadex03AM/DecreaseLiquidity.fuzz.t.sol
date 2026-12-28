/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { ERC20 } from "../../../../lib/solmate/src/tokens/ERC20.sol";
import { FixedPointMathLib } from "../../../../lib/solmate/src/utils/FixedPointMathLib.sol";
import { stdError } from "../../../../lib/forge-std/src/StdError.sol";
import { WrappedAerodromeAM } from "../../../../src/asset-modules/Aerodrome-Finance/WrappedAerodromeAM.sol";
import { WrappedMetadex03AM_Fuzz_Test } from "./_WrappedMetadex03AM.fuzz.t.sol";

/**
 * @notice Fuzz tests for the function "decreaseLiquidity" of contract "WrappedMetadex03AM".
 */
// forge-lint: disable-next-item(unsafe-typecast)
contract DecreaseLiquidity_WrappedMetadex03AM_Fuzz_Test is WrappedMetadex03AM_Fuzz_Test {
    using FixedPointMathLib for uint256;

    /* ///////////////////////////////////////////////////////////////
                              SETUP
    /////////////////////////////////////////////////////////////// */

    function setUp() public virtual override {
        WrappedMetadex03AM_Fuzz_Test.setUp();
    }

    /*//////////////////////////////////////////////////////////////
                              TESTS
    //////////////////////////////////////////////////////////////*/

    function testFuzz_Revert_decreaseLiquidity_ZeroAmount(uint256 positionId) public {
        // Given: An arbitrary position.

        // When: The liquidity of the position is decreased by a zero amount.
        // Then: It reverts.
        vm.expectRevert(WrappedAerodromeAM.ZeroAmount.selector);
        wrappedMetadex03AM.decreaseLiquidity(positionId, 0);
    }

    function testFuzz_Revert_decreaseLiquidity_NotOwner(
        address owner,
        address randomAddress,
        uint128 amount,
        uint96 positionId
    ) public {
        // Given: The amount to unwrap is non-zero.
        vm.assume(amount != 0);

        // And: A position owned by the owner.
        wrappedMetadex03AM.setOwnerOf(owner, positionId);

        // And: The random address does not own the position.
        vm.assume(owner != randomAddress);

        // When: The liquidity of the position is decreased.
        // Then: It reverts.
        vm.startPrank(randomAddress);
        vm.expectRevert(WrappedAerodromeAM.NotOwner.selector);
        wrappedMetadex03AM.decreaseLiquidity(positionId, amount);
        vm.stopPrank();
    }

    function testFuzz_Revert_decreaseLiquidity_RemainingBalanceTooLow(
        bool stable,
        address owner,
        uint96 positionId,
        uint256 fee0,
        uint256 fee1,
        WrappedAerodromeAM.PositionState memory positionState,
        WrappedAerodromeAM.PoolState memory poolState,
        uint128 amount
    ) public canReceiveERC721(owner) {
        // Given: A pool with a valid wrapped state.
        metadex03Pool = createPoolMetadex03(address(asset0), address(asset1), stable);
        (poolState, positionState, fee0, fee1) = givenValidAMState(poolState, positionState, fee0, fee1);

        // And: The position leaves room for an amount above its wrapped balance.
        vm.assume(positionState.amountWrapped < type(uint128).max);
        // forge-lint: disable-next-item(unsafe-typecast)
        amount = uint128(bound(amount, positionState.amountWrapped + 1, type(uint128).max));

        // And: That state is persisted and the pool holds claimable fees.
        setAMState(metadex03Pool, positionId, poolState, positionState);
        setClaimables(metadex03Pool, address(wrappedMetadex03AM), fee0, fee1);
        deal(metadex03Pool.token0(), metadex03Pool.poolFees(), fee0, true);
        deal(metadex03Pool.token1(), metadex03Pool.poolFees(), fee1, true);
        wrappedMetadex03AM.setOwnerOf(owner, positionId);

        // And: The owner holds the unwrapped liquidity.
        vm.assume(owner != address(metadex03Pool));
        vm.assume(owner != metadex03Pool.poolFees());
        deal(address(metadex03Pool), owner, amount, true);

        // When: The liquidity of the position is decreased.
        // Then: It reverts on the underflow of the wrapped amount of the position.
        vm.startPrank(owner);
        vm.expectRevert(stdError.arithmeticError);
        wrappedMetadex03AM.decreaseLiquidity(positionId, amount);
        vm.stopPrank();
    }

    function testFuzz_Success_decreaseLiquidity_NoFeesOwedForToken(
        uint256 reserve,
        uint128 amountWrapped,
        uint128 amount,
        uint256 fee,
        bool token0Owed
    ) public {
        // Given: A position that is only owed fees of one token.
        uint256 positionId;
        (positionId, amountWrapped,,) = stageWrappedPosition(reserve, amountWrapped, 0, 0);
        fee = bound(fee, 0, uint256(type(uint128).max) * amountWrapped / 1e18);
        fee = bound(fee, 0, type(uint128).max);
        _accrueFees(metadex03Pool, token0Owed ? fee : 0, token0Owed ? 0 : fee);
        (address tokenOwed, address tokenNotOwed) = token0Owed
            ? (metadex03Pool.token0(), metadex03Pool.token1())
            : (metadex03Pool.token1(), metadex03Pool.token0());

        // And: At most the wrapped amount is withdrawn.
        amount = uint128(bound(amount, 1, amountWrapped));

        // When: The owner decreases the liquidity of the position.
        // Then: There is no transfer of the token without fees.
        vm.expectCall(tokenNotOwed, abi.encodeWithSelector(ERC20.transfer.selector), 0);
        vm.prank(users.accountOwner);
        (uint256 fee0Position, uint256 fee1Position) = wrappedMetadex03AM.decreaseLiquidity(positionId, amount);

        // And: Only the fees of the other token are paid.
        uint256 feeOwed = fee.mulDivDown(1e18, amountWrapped).mulDivDown(amountWrapped, 1e18);
        assertEq(fee0Position, token0Owed ? feeOwed : 0);
        assertEq(fee1Position, token0Owed ? 0 : feeOwed);
        assertEq(ERC20(tokenOwed).balanceOf(users.accountOwner), feeOwed);
        assertEq(ERC20(tokenNotOwed).balanceOf(users.accountOwner), 0);
    }

    function testFuzz_Success_decreaseLiquidity_PartialWithdraw(
        bool stable,
        address owner,
        uint96 positionId,
        uint256 fee0,
        uint256 fee1,
        WrappedAerodromeAM.PositionState memory positionState,
        WrappedAerodromeAM.PoolState memory poolState,
        uint128 amount
    ) public canReceiveERC721(owner) {
        // Given: A pool with a valid wrapped state.
        metadex03Pool = createPoolMetadex03(address(asset0), address(asset1), stable);
        vm.assume(owner != address(metadex03Pool));
        vm.assume(owner != metadex03Pool.poolFees());
        vm.assume(owner.code.length == 0);
        (poolState, positionState, fee0, fee1) = givenValidAMState(poolState, positionState, fee0, fee1);

        // And: The position keeps a non-zero balance after the withdrawal.
        vm.assume(positionState.amountWrapped > 1);
        // forge-lint: disable-next-item(unsafe-typecast)
        amount = uint128(bound(amount, 1, positionState.amountWrapped - 1));

        // And: That state is persisted and the pool holds claimable fees.
        setAMState(metadex03Pool, positionId, poolState, positionState);
        setClaimables(metadex03Pool, address(wrappedMetadex03AM), fee0, fee1);
        deal(metadex03Pool.token0(), metadex03Pool.poolFees(), fee0, true);
        deal(metadex03Pool.token1(), metadex03Pool.poolFees(), fee1, true);
        wrappedMetadex03AM.mintIdTo(owner, positionId);

        {
            // And: The Asset Module holds the fees owed to the position.
            (uint256 feeOwed0, uint256 feeOwed1) = wrappedMetadex03AM.feesOf(positionId);
            deal(metadex03Pool.token0(), address(wrappedMetadex03AM), feeOwed0, true);
            deal(metadex03Pool.token1(), address(wrappedMetadex03AM), feeOwed1, true);

            // When: The owner decreases the liquidity of the position.
            // Then: A FeesPaid and a LiquidityDecreased event are emitted.
            vm.startPrank(owner);
            vm.expectEmit();
            // forge-lint: disable-next-item(unsafe-typecast)
            emit WrappedAerodromeAM.FeesPaid(positionId, uint128(feeOwed0), uint128(feeOwed1));
            vm.expectEmit();
            emit WrappedAerodromeAM.LiquidityDecreased(positionId, address(metadex03Pool), amount);
            (uint256 feeReturned0, uint256 feeReturned1) = wrappedMetadex03AM.decreaseLiquidity(positionId, amount);
            vm.stopPrank();

            // And: The fees owed to the position are returned.
            assertEq(feeOwed0, feeReturned0);
            assertEq(feeOwed1, feeReturned1);

            // And: The owner receives the unwrapped liquidity and both fees.
            assertEq(metadex03Pool.balanceOf(owner), amount);
            assertEq(ERC20(metadex03Pool.token0()).balanceOf(owner), feeOwed0);
            assertEq(ERC20(metadex03Pool.token1()).balanceOf(owner), feeOwed1);

            // And: The Asset Module keeps the liquidity that stays wrapped.
            assertEq(metadex03Pool.balanceOf(address(wrappedMetadex03AM)), poolState.totalWrapped - amount);

            // And: The position is not burned.
            assertEq(wrappedMetadex03AM.balanceOf(owner), 1);
        }

        // And: The position advanced to the new accumulators with a zero fee balance.
        WrappedAerodromeAM.PositionState memory positionState_;
        (
            positionState_.fee0PerLiquidity,
            positionState_.fee1PerLiquidity,
            positionState_.fee0,
            positionState_.fee1,
            positionState_.amountWrapped,
            positionState_.pool
        ) = wrappedMetadex03AM.positionState(positionId);

        uint128 fee0PerLiquidity;
        uint128 fee1PerLiquidity;
        unchecked {
            // forge-lint: disable-next-item(unsafe-typecast)
            fee0PerLiquidity = poolState.fee0PerLiquidity + uint128(fee0.mulDivDown(1e18, poolState.totalWrapped));
            // forge-lint: disable-next-item(unsafe-typecast)
            fee1PerLiquidity = poolState.fee1PerLiquidity + uint128(fee1.mulDivDown(1e18, poolState.totalWrapped));
        }
        assertEq(positionState_.fee0PerLiquidity, fee0PerLiquidity);
        assertEq(positionState_.fee1PerLiquidity, fee1PerLiquidity);
        assertEq(positionState_.fee0, 0);
        assertEq(positionState_.fee1, 0);
        assertEq(positionState_.amountWrapped, positionState.amountWrapped - amount);
        assertEq(positionState_.pool, address(metadex03Pool));

        // And: The pool accumulators advanced and the wrapped total shrank by the amount.
        WrappedAerodromeAM.PoolState memory poolState_;
        (poolState_.fee0PerLiquidity, poolState_.fee1PerLiquidity, poolState_.totalWrapped) =
            wrappedMetadex03AM.poolState(address(metadex03Pool));

        assertEq(poolState_.fee0PerLiquidity, fee0PerLiquidity);
        assertEq(poolState_.fee1PerLiquidity, fee1PerLiquidity);
        assertEq(poolState_.totalWrapped, poolState.totalWrapped - amount);
    }

    function testFuzz_Success_decreaseLiquidity_FullWithdraw(
        bool stable,
        address owner,
        uint96 positionId,
        uint256 fee0,
        uint256 fee1,
        WrappedAerodromeAM.PositionState memory positionState,
        WrappedAerodromeAM.PoolState memory poolState
    ) public canReceiveERC721(owner) {
        // Given: A pool with a valid wrapped state.
        metadex03Pool = createPoolMetadex03(address(asset0), address(asset1), stable);
        vm.assume(owner != address(metadex03Pool));
        vm.assume(owner != metadex03Pool.poolFees());
        vm.assume(owner.code.length == 0);
        (poolState, positionState, fee0, fee1) = givenValidAMState(poolState, positionState, fee0, fee1);

        // And: That state is persisted and the pool holds claimable fees.
        setAMState(metadex03Pool, positionId, poolState, positionState);
        setClaimables(metadex03Pool, address(wrappedMetadex03AM), fee0, fee1);
        deal(metadex03Pool.token0(), metadex03Pool.poolFees(), fee0, true);
        deal(metadex03Pool.token1(), metadex03Pool.poolFees(), fee1, true);
        wrappedMetadex03AM.mintIdTo(owner, positionId);

        {
            // And: The Asset Module holds the fees owed to the position.
            (uint256 feeOwed0, uint256 feeOwed1) = wrappedMetadex03AM.feesOf(positionId);
            deal(metadex03Pool.token0(), address(wrappedMetadex03AM), feeOwed0, true);
            deal(metadex03Pool.token1(), address(wrappedMetadex03AM), feeOwed1, true);

            // When: The owner unwraps the full balance of the position.
            // Then: A FeesPaid and a LiquidityDecreased event are emitted.
            vm.startPrank(owner);
            vm.expectEmit();
            // forge-lint: disable-next-item(unsafe-typecast)
            emit WrappedAerodromeAM.FeesPaid(positionId, uint128(feeOwed0), uint128(feeOwed1));
            vm.expectEmit();
            emit WrappedAerodromeAM.LiquidityDecreased(positionId, address(metadex03Pool), positionState.amountWrapped);
            (uint256 feeReturned0, uint256 feeReturned1) =
                wrappedMetadex03AM.decreaseLiquidity(positionId, positionState.amountWrapped);
            vm.stopPrank();

            // And: The fees owed to the position are returned.
            assertEq(feeOwed0, feeReturned0);
            assertEq(feeOwed1, feeReturned1);

            // And: The owner receives the unwrapped liquidity and both fees.
            assertEq(metadex03Pool.balanceOf(owner), positionState.amountWrapped);
            assertEq(ERC20(metadex03Pool.token0()).balanceOf(owner), feeOwed0);
            assertEq(ERC20(metadex03Pool.token1()).balanceOf(owner), feeOwed1);

            // And: The Asset Module keeps the liquidity wrapped by other positions.
            assertEq(
                metadex03Pool.balanceOf(address(wrappedMetadex03AM)),
                poolState.totalWrapped - positionState.amountWrapped
            );
        }

        // And: The position is burned.
        assertEq(wrappedMetadex03AM.balanceOf(owner), 0);

        // And: The position state is deleted.
        WrappedAerodromeAM.PositionState memory positionState_;
        (
            positionState_.fee0PerLiquidity,
            positionState_.fee1PerLiquidity,
            positionState_.fee0,
            positionState_.fee1,
            positionState_.amountWrapped,
            positionState_.pool
        ) = wrappedMetadex03AM.positionState(positionId);

        assertEq(positionState_.fee0PerLiquidity, 0);
        assertEq(positionState_.fee1PerLiquidity, 0);
        assertEq(positionState_.fee0, 0);
        assertEq(positionState_.fee1, 0);
        assertEq(positionState_.amountWrapped, 0);
        assertEq(positionState_.pool, address(0));

        // And: The pool accumulators advanced and the wrapped total shrank by the position balance.
        WrappedAerodromeAM.PoolState memory poolState_;
        (poolState_.fee0PerLiquidity, poolState_.fee1PerLiquidity, poolState_.totalWrapped) =
            wrappedMetadex03AM.poolState(address(metadex03Pool));

        uint128 fee0PerLiquidity;
        uint128 fee1PerLiquidity;
        unchecked {
            // forge-lint: disable-next-item(unsafe-typecast)
            fee0PerLiquidity = poolState.fee0PerLiquidity + uint128(fee0.mulDivDown(1e18, poolState.totalWrapped));
            // forge-lint: disable-next-item(unsafe-typecast)
            fee1PerLiquidity = poolState.fee1PerLiquidity + uint128(fee1.mulDivDown(1e18, poolState.totalWrapped));
        }
        assertEq(poolState_.fee0PerLiquidity, fee0PerLiquidity);
        assertEq(poolState_.fee1PerLiquidity, fee1PerLiquidity);
        assertEq(poolState_.totalWrapped, poolState.totalWrapped - positionState.amountWrapped);
    }
}
