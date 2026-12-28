/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { ERC20 } from "../../../../lib/solmate/src/tokens/ERC20.sol";
import { ERC20Mock } from "../../../utils/mocks/tokens/ERC20Mock.sol";
import { FixedPointMathLib } from "../../../../lib/solmate/src/utils/FixedPointMathLib.sol";
import { IMetadex03V2Pool } from "../../../utils/fixtures/metadex03/interfaces/IMetadex03V2Pool.sol";
import { WrappedAerodromeAM } from "../../../../src/asset-modules/Aerodrome-Finance/WrappedAerodromeAM.sol";
import { WrappedMetadex03AM_Fuzz_Test } from "./_WrappedMetadex03AM.fuzz.t.sol";

/**
 * @notice Fuzz tests for the function "claimFees" of contract "WrappedMetadex03AM".
 */
contract ClaimFees_WrappedMetadex03AM_Fuzz_Test is WrappedMetadex03AM_Fuzz_Test {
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

    function testFuzz_Revert_claimFees_NonExistingPosition(uint256 positionId, address randomAddress) public {
        // Given: A position that was never minted.
        vm.assume(randomAddress != address(0));

        // When: The fees of the position are claimed.
        // Then: It reverts.
        vm.prank(randomAddress);
        vm.expectRevert(WrappedAerodromeAM.NotOwner.selector);
        wrappedMetadex03AM.claimFees(positionId);
    }

    function testFuzz_Revert_claimFees_NotOwner(
        bool stable,
        address owner,
        address randomAddress,
        uint96 positionId,
        WrappedAerodromeAM.PositionState memory positionState,
        WrappedAerodromeAM.PoolState memory poolState
    ) public canReceiveERC721(owner) {
        // Given: A pool that is added as an asset.
        metadex03Pool = createPoolMetadex03(address(asset0), address(asset1), stable);
        vm.assume(owner != address(metadex03Pool));
        vm.assume(owner != metadex03Pool.poolFees());

        // And: A position of the owner.
        setAMState(metadex03Pool, positionId, poolState, positionState);
        wrappedMetadex03AM.mintIdTo(owner, positionId);

        // And: The random address does not own the position.
        vm.assume(owner != randomAddress);

        // When: The fees of the position are claimed.
        // Then: It reverts.
        vm.prank(randomAddress);
        vm.expectRevert(WrappedAerodromeAM.NotOwner.selector);
        wrappedMetadex03AM.claimFees(positionId);
    }

    function testFuzz_Success_claimFees_NoFeesOwedForToken(
        uint256 reserve,
        uint128 amountWrapped,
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

        // When: The owner claims the fees of the position.
        // Then: There is no transfer of the token without fees.
        vm.expectCall(tokenNotOwed, abi.encodeWithSelector(ERC20.transfer.selector), 0);
        vm.prank(users.accountOwner);
        (uint256 fee0Position, uint256 fee1Position) = wrappedMetadex03AM.claimFees(positionId);

        // And: Only the fees of the other token are paid.
        uint256 feeOwed = fee.mulDivDown(1e18, amountWrapped).mulDivDown(amountWrapped, 1e18);
        assertEq(fee0Position, token0Owed ? feeOwed : 0);
        assertEq(fee1Position, token0Owed ? 0 : feeOwed);
        assertEq(ERC20(tokenOwed).balanceOf(users.accountOwner), feeOwed);
        assertEq(ERC20(tokenNotOwed).balanceOf(users.accountOwner), 0);
    }

    function testFuzz_Success_claimFees(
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

            // When: The owner claims the fees of the position.
            // Then: A FeesPaid event is emitted.
            vm.startPrank(owner);
            vm.expectEmit();
            // forge-lint: disable-next-item(unsafe-typecast)
            emit WrappedAerodromeAM.FeesPaid(positionId, uint128(feeOwed0), uint128(feeOwed1));
            (uint256 feeReturned0, uint256 feeReturned1) = wrappedMetadex03AM.claimFees(positionId);
            vm.stopPrank();

            // And: The fees owed to the position are returned.
            assertEq(feeOwed0, feeReturned0);
            assertEq(feeOwed1, feeReturned1);

            // And: The owner receives both fees but no pool tokens.
            assertEq(metadex03Pool.balanceOf(owner), 0);
            assertEq(ERC20(metadex03Pool.token0()).balanceOf(owner), feeOwed0);
            assertEq(ERC20(metadex03Pool.token1()).balanceOf(owner), feeOwed1);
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
        assertEq(positionState_.amountWrapped, positionState.amountWrapped);
        assertEq(positionState_.pool, address(metadex03Pool));

        // And: The pool accumulators advanced and the wrapped total is unchanged.
        WrappedAerodromeAM.PoolState memory poolState_;
        (poolState_.fee0PerLiquidity, poolState_.fee1PerLiquidity, poolState_.totalWrapped) =
            wrappedMetadex03AM.poolState(address(metadex03Pool));

        assertEq(poolState_.fee0PerLiquidity, fee0PerLiquidity);
        assertEq(poolState_.fee1PerLiquidity, fee1PerLiquidity);
        assertEq(poolState_.totalWrapped, poolState.totalWrapped);
    }

    // forge-lint: disable-next-item(unsafe-typecast)
    function testFuzz_Success_claimFees_TwoPoolsSharedToken(
        uint256 fee0,
        uint256 fee1,
        uint256 fee0Other,
        uint256 fee1Other,
        uint128 amount,
        uint128 amountOther
    ) public {
        // Given: Two pools that share a token.
        metadex03Pool = _addPool(address(asset0), address(asset1));
        IMetadex03V2Pool poolOther;
        {
            ERC20Mock asset2 = new ERC20Mock("Asset 2", "ASSET2", 18);
            addAssetToArcadia(address(asset2), 1e18);
            poolOther = _addPool(address(asset0), address(asset2));
        }

        // And: Two users each wrap the liquidity of one pool.
        amount = uint128(bound(amount, 1, type(uint128).max));
        amountOther = uint128(bound(amountOther, 1, type(uint128).max));
        deal(address(metadex03Pool), users.accountOwner, amount, true);
        deal(address(poolOther), users.liquidityProvider, amountOther, true);
        uint256 positionId = _mintPosition(metadex03Pool, users.accountOwner, amount);
        uint256 positionIdOther = _mintPosition(poolOther, users.liquidityProvider, amountOther);

        // And: Both pools accrued fees, within the uint128 of their accumulators and positions.
        fee0 = bound(fee0, 0, uint256(type(uint128).max) * amount / 1e18);
        fee0 = bound(fee0, 0, type(uint128).max);
        fee1 = bound(fee1, 0, uint256(type(uint128).max) * amount / 1e18);
        fee1 = bound(fee1, 0, type(uint128).max);
        fee0Other = bound(fee0Other, 0, uint256(type(uint128).max) * amountOther / 1e18);
        fee0Other = bound(fee0Other, 0, type(uint128).max);
        fee1Other = bound(fee1Other, 0, uint256(type(uint128).max) * amountOther / 1e18);
        fee1Other = bound(fee1Other, 0, type(uint128).max);
        _accrueFees(metadex03Pool, fee0, fee1);
        _accrueFees(poolOther, fee0Other, fee1Other);

        // And: The fees of the other pool are already held by the Asset Module.
        vm.prank(users.owner);
        wrappedMetadex03AM.skim(address(poolOther));

        // When: The owner claims the fees of the position.
        vm.prank(users.accountOwner);
        wrappedMetadex03AM.claimFees(positionId);

        // Then: Only the fees of its own pool are paid.
        {
            uint256 feeOwed0 = fee0.mulDivDown(1e18, amount).mulDivDown(amount, 1e18);
            uint256 feeOwed1 = fee1.mulDivDown(1e18, amount).mulDivDown(amount, 1e18);
            assertEq(ERC20(metadex03Pool.token0()).balanceOf(users.accountOwner), feeOwed0);
            assertEq(ERC20(metadex03Pool.token1()).balanceOf(users.accountOwner), feeOwed1);
        }

        // When: The other owner claims the fees of the other position.
        vm.prank(users.liquidityProvider);
        wrappedMetadex03AM.claimFees(positionIdOther);

        // Then: All fees of the other pool are still paid.
        {
            uint256 feeOwed0 = fee0Other.mulDivDown(1e18, amountOther).mulDivDown(amountOther, 1e18);
            uint256 feeOwed1 = fee1Other.mulDivDown(1e18, amountOther).mulDivDown(amountOther, 1e18);
            assertEq(ERC20(poolOther.token0()).balanceOf(users.liquidityProvider), feeOwed0);
            assertEq(ERC20(poolOther.token1()).balanceOf(users.liquidityProvider), feeOwed1);
        }
    }
}
