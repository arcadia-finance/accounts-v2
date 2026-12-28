/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { CalleeMock } from "../../accounts/CalleeMock.sol";
import { ERC20 } from "../../../../lib/solmate/src/tokens/ERC20.sol";
import { ERC721, ERC721TokenReceiver } from "../../../../lib/solmate/src/tokens/ERC721.sol";
import { ExternalCalls_Symbolic_Test } from "../../accounts/ExternalCalls.symbolic.t.sol";
import { ExternalCallsMock } from "../../accounts/ExternalCallsMock.sol";
import { FixedPointMathLib } from "../../../../lib/solmate/src/utils/FixedPointMathLib.sol";
import { IAeroPool } from "../../../../src/asset-modules/Aerodrome-Finance/interfaces/IAeroPool.sol";
import { IMetadex03Pool } from "../../../../src/asset-modules/Metadex03/interfaces/IMetadex03Pool.sol";
import { stdError } from "../../../../lib/forge-std/src/StdError.sol";
import { Vm } from "../../../../lib/forge-std/src/Vm.sol";
import { WrappedAerodromeAM } from "../../../../src/asset-modules/Aerodrome-Finance/WrappedAerodromeAM.sol";
import { WrappedMetadex03AMExtension } from "../../../utils/extensions/WrappedMetadex03AMExtension.sol";

/**
 * @notice Symbolic tests for the positions and the fees of the contract "WrappedMetadex03AM".
 */
// forge-lint: disable-next-item(unsafe-typecast)
contract WrappedMetadex03AM_Symbolic_Test is ExternalCalls_Symbolic_Test {
    using FixedPointMathLib for uint256;

    /* //////////////////////////////////////////////////////////////
                                 STRUCTS
    ////////////////////////////////////////////////////////////// */

    struct Position {
        address caller;
        bool isContract;
        uint256 id;
        address owner;
        uint256 balance;
        WrappedAerodromeAM.PoolState poolState;
        WrappedAerodromeAM.PositionState positionState;
    }

    struct Fees {
        Revert answer;
        uint256 fee0;
        uint256 fee1;
    }

    struct TransferAnswer {
        bool reverts;
        uint256 word;
    }

    /* //////////////////////////////////////////////////////////////
                             TEST CONTRACTS
    ////////////////////////////////////////////////////////////// */

    address internal pool;
    address internal receiver;
    address internal token0;
    address internal token1;
    WrappedMetadex03AMExtension internal wrappedAM;

    /* //////////////////////////////////////////////////////////////
                                VARIABLES
    ////////////////////////////////////////////////////////////// */

    uint256 internal balanceOfSlot = 8;
    bytes internal claimFeesCall;
    uint256 internal getApprovedSlot = 9;
    bytes32 internal lastPositionIdSlot = bytes32(uint256(12));
    bytes32 internal lockedSlot = bytes32(uint256(11));
    uint256 internal ownerOfSlot = 7;
    bytes32 internal ownerSlot = 0;
    uint256 internal poolStateSlot = 16;
    uint256 internal positionStateSlot = 17;
    WrappedAerodromeAM.PoolState internal expectedPoolState;
    WrappedAerodromeAM.PositionState internal expectedPositionState;

    /* //////////////////////////////////////////////////////////////
                                  SETUP
    ////////////////////////////////////////////////////////////// */

    function setUp() public virtual override {
        calls = ExternalCallsMock(deployCode("ExternalCallsMock.sol:ExternalCallsMock"));
        pool = address(new CalleeMock(address(calls)));
        receiver = address(new CalleeMock(address(calls)));
        token0 = address(new CalleeMock(address(calls)));
        token1 = address(new CalleeMock(address(calls)));
        wrappedAM = new WrappedMetadex03AMExtension(address(this), address(0));
        wrappedAM.setTokens(pool, token0, token1);
        claimFeesCall = abi.encodeCall(IMetadex03Pool.claimFees, (address(wrappedAM)));
    }

    /* //////////////////////////////////////////////////////////////
                              HELPER FUNCTIONS
    ////////////////////////////////////////////////////////////// */

    function getEarnedFees(
        uint256 fee,
        uint128 totalWrapped,
        uint128 feePerLiquidityPool,
        uint128 feePerLiquidityPosition,
        uint128 amountWrapped
    ) internal pure returns (uint128 newFeePerLiquidity, uint256 earned) {
        uint256 delta = fee.mulDivDown(1e18, totalWrapped);
        if (delta > type(uint128).max) delta = type(uint128).max;
        unchecked {
            newFeePerLiquidity = feePerLiquidityPool + uint128(delta);
            earned = uint256(newFeePerLiquidity - feePerLiquidityPosition) * amountWrapped / 1e18;
        }
    }

    function getFeeBalances(
        WrappedAerodromeAM.PoolState memory poolState,
        WrappedAerodromeAM.PositionState memory positionState,
        uint256 fee0,
        uint256 fee1
    ) internal view returns (bool success, bytes memory result) {
        (success, result) = address(wrappedAM)
            .staticcall(
                abi.encodeCall(WrappedMetadex03AMExtension.getFeeBalances, (poolState, positionState, fee0, fee1))
            );
    }

    function setPoolAnswers(uint256[6] memory answers) internal {
        // Stages any claimable fees and indexes of the pool.
        vm.mockCall(pool, abi.encodeCall(IAeroPool.claimable0, (address(wrappedAM))), abi.encode(answers[0]));
        vm.mockCall(pool, abi.encodeCall(IAeroPool.index0, ()), abi.encode(answers[1]));
        vm.mockCall(pool, abi.encodeCall(IAeroPool.supplyIndex0, (address(wrappedAM))), abi.encode(answers[2]));
        vm.mockCall(pool, abi.encodeCall(IAeroPool.claimable1, (address(wrappedAM))), abi.encode(answers[3]));
        vm.mockCall(pool, abi.encodeCall(IAeroPool.index1, ()), abi.encode(answers[4]));
        vm.mockCall(pool, abi.encodeCall(IAeroPool.supplyIndex1, (address(wrappedAM))), abi.encode(answers[5]));
    }

    function getExpectedCurrentFees(uint256 totalWrapped, uint256[6] memory answers)
        external
        pure
        returns (uint256 fee0, uint256 fee1)
    {
        if (totalWrapped == 0) return (0, 0);
        fee0 = answers[0] + totalWrapped.mulDivDown(answers[1] - answers[2], 1e18);
        fee1 = answers[3] + totalWrapped.mulDivDown(answers[4] - answers[5], 1e18);
    }

    function getExpectedFees(
        WrappedAerodromeAM.PoolState memory poolState,
        WrappedAerodromeAM.PositionState memory positionState
    ) external view returns (uint256, uint256) {
        (uint256 fee0, uint256 fee1) = wrappedAM.getCurrentFees(pool);
        (, positionState) = wrappedAM.getFeeBalances(poolState, positionState, fee0, fee1);
        return (positionState.fee0, positionState.fee1);
    }

    function setPosition(Position memory position) internal {
        // Stages any states of a position and its pool, and any caller.
        if (position.isContract) position.caller = receiver;
        else vm.assume(position.caller.code.length == 0);
        position.positionState.pool = pool;
        wrappedAM.setPoolState(pool, position.poolState);
        for (uint256 i; i < 4; ++i) {
            vm.store(address(wrappedAM), addToSlot(toSlot(position.id, positionStateSlot), i), 0);
        }
        wrappedAM.setPositionState(position.id, position.positionState);
        vm.store(address(wrappedAM), toSlot(position.id, ownerOfSlot), toWord(position.owner));
        vm.store(address(wrappedAM), toSlot(position.id, getApprovedSlot), toWord(position.owner));
        vm.store(address(wrappedAM), toSlot(uint160(position.caller), balanceOfSlot), bytes32(position.balance));
    }

    function expectPoolAdded(Expected memory expected, bool isAdded) internal virtual {
        // Stages the check of a pool that may not be added.
        expectRevertWhen(expected, !isAdded, abi.encodeWithSelector(WrappedAerodromeAM.PoolNotAllowed.selector));
    }

    function expectFees(Expected memory expected, Position memory position, Fees memory fees) internal {
        // Stages the claim of the fees of the pool, and adds them to the states with their formula.
        if (expected.reverts) return;
        expectCall(expected, pool, claimFeesCall, fees.answer, abi.encode(fees.fee0, fees.fee1));
        if (expected.reverts) return;
        (bool success, bytes memory result) =
            getFeeBalances(position.poolState, position.positionState, fees.fee0, fees.fee1);
        if (!success) {
            expectRevert(expected, result);
            return;
        }
        (position.poolState, position.positionState) =
            abi.decode(result, (WrappedAerodromeAM.PoolState, WrappedAerodromeAM.PositionState));
    }

    function expectTransfer(
        Expected memory expected,
        address token,
        bytes memory data,
        TransferAnswer memory answer,
        string memory reason
    ) internal {
        // Stages a transfer that passes when it returns true, and else reverts with the reason.
        if (expected.reverts) return;
        expectCall(expected, token, data, Revert({ reverts: answer.reverts, reason: 0 }), abi.encode(answer.word));
        if (!answer.reverts && answer.word == 1) return;
        expected.reverts = true;
        expected.result = toError(reason);
    }

    function expectFeePayments(Expected memory expected, Position memory position, TransferAnswer[2] memory answers)
        internal
    {
        // Stages the transfers of the fees of the position to the caller.
        if (expected.reverts) return;
        if (position.positionState.fee0 > 0) {
            bytes memory data = abi.encodeCall(ERC20.transfer, (position.caller, position.positionState.fee0));
            expectTransfer(expected, token0, data, answers[0], "TRANSFER_FAILED");
        }
        if (position.positionState.fee1 > 0) {
            bytes memory data = abi.encodeCall(ERC20.transfer, (position.caller, position.positionState.fee1));
            expectTransfer(expected, token1, data, answers[1], "TRANSFER_FAILED");
        }
    }

    function assertPoolState(WrappedAerodromeAM.PoolState memory poolState) internal {
        expectedPoolState = poolState;
        bytes32 expectedSlot;
        assembly {
            expectedSlot := expectedPoolState.slot
        }
        assertSameWords(toSlot(uint160(pool), poolStateSlot), expectedSlot, 2);
    }

    function assertPositionState(uint256 id, WrappedAerodromeAM.PositionState memory positionState) internal {
        expectedPositionState = positionState;
        bytes32 expectedSlot;
        assembly {
            expectedSlot := expectedPositionState.slot
        }
        assertSameWords(toSlot(id, positionStateSlot), expectedSlot, 4);
    }

    function assertSameWords(bytes32 slot, bytes32 expectedSlot, uint256 length) internal view {
        for (uint256 i; i < length; ++i) {
            assertEq(
                vm.load(address(wrappedAM), addToSlot(slot, i)), vm.load(address(this), addToSlot(expectedSlot, i))
            );
        }
    }

    function assertWritesOnlyStates(uint256 id, bytes32[] memory otherSlots) internal view virtual {
        bytes32[] memory slots = new bytes32[](7 + otherSlots.length);
        slots[0] = lockedSlot;
        for (uint256 i; i < 2; ++i) {
            slots[1 + i] = addToSlot(toSlot(uint160(pool), poolStateSlot), i);
        }
        for (uint256 i; i < 4; ++i) {
            slots[3 + i] = addToSlot(toSlot(id, positionStateSlot), i);
        }
        for (uint256 i; i < otherSlots.length; ++i) {
            slots[7 + i] = otherSlots[i];
        }
        assertWritesOnly(address(wrappedAM), slots);
        assertEq(uint256(vm.load(address(wrappedAM), lockedSlot)), 1);
    }

    function assertPositionLog(Vm.Log memory log, bytes32 selector, uint256 id, address topic2, bytes memory data)
        internal
        view
    {
        assertEq(log.emitter, address(wrappedAM));
        assertEq(log.topics.length, topic2 == address(0) ? 2 : 3);
        assertEq(log.topics[0], selector);
        assertEq(uint256(log.topics[1]), id);
        if (topic2 != address(0)) assertEq(log.topics[2], toWord(topic2));
        assertEq(keccak256(log.data), keccak256(data));
    }

    function assertTransferLog(Vm.Log memory log, address from, address to, uint256 id) internal view {
        assertEq(log.emitter, address(wrappedAM));
        assertEq(log.topics.length, 4);
        assertEq(log.topics[0], ERC721.Transfer.selector);
        assertEq(log.topics[1], toWord(from));
        assertEq(log.topics[2], toWord(to));
        assertEq(uint256(log.topics[3]), id);
    }

    function assertMinted(Position memory position, uint128 amount) internal {
        bytes32[] memory slots = new bytes32[](3);
        slots[0] = lastPositionIdSlot;
        slots[1] = toSlot(position.id, ownerOfSlot);
        slots[2] = toSlot(uint160(position.caller), balanceOfSlot);
        assertEq(uint256(vm.load(address(wrappedAM), slots[0])), position.id);
        assertEq(vm.load(address(wrappedAM), slots[1]), toWord(position.caller));
        unchecked {
            assertEq(uint256(vm.load(address(wrappedAM), slots[2])), position.balance + 1);
        }

        unchecked {
            position.poolState.totalWrapped += amount;
        }
        position.positionState.amountWrapped = amount;
        assertPoolState(position.poolState);
        assertPositionState(position.id, position.positionState);
        assertEq(position.positionState.fee0, 0);
        assertEq(position.positionState.fee1, 0);
        assertWritesOnlyStates(position.id, slots);

        Vm.Log[] memory logs = vm.getRecordedLogs();
        assertEq(logs.length, 2);
        assertTransferLog(logs[0], address(0), position.caller, position.id);
        assertPositionLog(
            logs[1], WrappedAerodromeAM.LiquidityIncreased.selector, position.id, pool, abi.encode(amount)
        );
    }

    function assertDecreased(Position memory position, uint128 amount, bytes memory result) internal {
        WrappedAerodromeAM.PoolState memory poolState = position.poolState;
        WrappedAerodromeAM.PositionState memory positionState = position.positionState;
        (uint128 fee0, uint128 fee1) = (positionState.fee0, positionState.fee1);
        assertEq(keccak256(result), keccak256(abi.encode(fee0, fee1)));

        bool burned = amount == positionState.amountWrapped;
        unchecked {
            poolState.totalWrapped -= amount;
            positionState.amountWrapped -= amount;
        }
        (positionState.fee0, positionState.fee1) = (0, 0);
        assertPoolState(poolState);
        bytes32[] memory slots;
        Vm.Log[] memory logs = vm.getRecordedLogs();
        uint256 index;
        if (burned) {
            WrappedAerodromeAM.PositionState memory noPosition;
            assertPositionState(position.id, noPosition);
            slots = new bytes32[](3);
            slots[0] = toSlot(position.id, ownerOfSlot);
            slots[1] = toSlot(position.id, getApprovedSlot);
            slots[2] = toSlot(uint160(position.caller), balanceOfSlot);
            assertEq(vm.load(address(wrappedAM), slots[0]), 0);
            assertEq(vm.load(address(wrappedAM), slots[1]), 0);
            unchecked {
                assertEq(uint256(vm.load(address(wrappedAM), slots[2])), position.balance - 1);
            }
            assertTransferLog(logs[index++], position.caller, address(0), position.id);
        } else {
            assertPositionState(position.id, positionState);
        }
        assertWritesOnlyStates(position.id, slots);
        assertEq(logs.length, index + 2);
        assertPositionLog(
            logs[index], WrappedAerodromeAM.FeesPaid.selector, position.id, address(0), abi.encode(fee0, fee1)
        );
        assertPositionLog(
            logs[index + 1], WrappedAerodromeAM.LiquidityDecreased.selector, position.id, pool, abi.encode(amount)
        );
    }

    function assertDecreaseLiquidity(
        Position memory position,
        uint128 amount,
        Fees memory fees,
        TransferAnswer[3] memory answers,
        bytes memory call_
    ) internal {
        setPosition(position);
        Expected memory expected = newExpected();
        expectRevertWhen(expected, amount == 0, abi.encodeWithSelector(WrappedAerodromeAM.ZeroAmount.selector));
        expectRevertWhen(
            expected, position.owner != position.caller, abi.encodeWithSelector(WrappedAerodromeAM.NotOwner.selector)
        );
        expectFees(expected, position, fees);
        expectRevertWhen(expected, amount > position.poolState.totalWrapped, stdError.arithmeticError);
        expectRevertWhen(expected, amount > position.positionState.amountWrapped, stdError.arithmeticError);
        expectRevertWhen(
            expected,
            position.owner == address(0) && amount == position.positionState.amountWrapped,
            toError("NOT_MINTED")
        );
        expectFeePayments(expected, position, [answers[0], answers[1]]);
        expectTransfer(
            expected, pool, abi.encodeCall(ERC20.transfer, (position.caller, amount)), answers[2], "TRANSFER_FAILED"
        );

        vm.record();
        vm.recordLogs();
        vm.prank(position.caller);
        (bool success, bytes memory result) = address(wrappedAM).call(call_);

        assertExpected(expected, success, result);
        if (!success) return;
        assertDecreased(position, amount, result);
    }

    function assertMint(
        Position memory position,
        uint128 amount,
        bool isAdded,
        Fees memory fees,
        TransferAnswer memory answer,
        Revert memory receiverAnswer,
        bytes32 received
    ) internal {
        WrappedAerodromeAM.PositionState memory noPosition;
        position.positionState = noPosition;
        vm.store(address(wrappedAM), lastPositionIdSlot, bytes32(position.id));
        unchecked {
            ++position.id;
        }
        setPosition(position);
        vm.store(address(wrappedAM), addToSlot(toSlot(position.id, positionStateSlot), 3), toWord(position.caller));
        if (!isAdded) wrappedAM.setTokens(pool, address(0), token1);

        Expected memory expected = newExpected();
        expectRevertWhen(expected, amount == 0, abi.encodeWithSelector(WrappedAerodromeAM.ZeroAmount.selector));
        expectPoolAdded(expected, isAdded);
        expectTransfer(
            expected,
            pool,
            abi.encodeCall(ERC20.transferFrom, (position.caller, address(wrappedAM), amount)),
            answer,
            "TRANSFER_FROM_FAILED"
        );
        expectFees(expected, position, fees);
        expectRevertWhen(
            expected, amount > type(uint128).max - position.poolState.totalWrapped, stdError.arithmeticError
        );
        expectRevertWhen(expected, position.caller == address(0), toError("INVALID_RECIPIENT"));
        expectRevertWhen(expected, position.owner != address(0), toError("ALREADY_MINTED"));
        if (position.isContract) {
            expectCall(
                expected,
                receiver,
                abi.encodeCall(ERC721TokenReceiver.onERC721Received, (receiver, address(0), position.id, "")),
                receiverAnswer,
                abi.encode(received)
            );
            expectRevertWhen(expected, uint224(uint256(received)) != 0, "");
            expectRevertWhen(
                expected,
                received != bytes32(ERC721TokenReceiver.onERC721Received.selector),
                toError("UNSAFE_RECIPIENT")
            );
        }

        vm.record();
        vm.recordLogs();
        vm.prank(position.caller);
        (bool success, bytes memory result) =
            address(wrappedAM).call(abi.encodeCall(WrappedAerodromeAM.mint, (pool, amount)));

        assertExpected(expected, success, result);
        if (!success) return;

        assertEq(abi.decode(result, (uint256)), position.id);

        assertMinted(position, amount);
    }

    function assertIncreaseLiquidity(
        Position memory position,
        uint128 amount,
        Fees memory fees,
        TransferAnswer memory answer
    ) internal {
        setPosition(position);
        Expected memory expected = newExpected();
        expectRevertWhen(expected, amount == 0, abi.encodeWithSelector(WrappedAerodromeAM.ZeroAmount.selector));
        expectRevertWhen(
            expected, position.owner != position.caller, abi.encodeWithSelector(WrappedAerodromeAM.NotOwner.selector)
        );
        expectTransfer(
            expected,
            pool,
            abi.encodeCall(ERC20.transferFrom, (position.caller, address(wrappedAM), amount)),
            answer,
            "TRANSFER_FROM_FAILED"
        );
        expectFees(expected, position, fees);
        (WrappedAerodromeAM.PoolState memory poolState, WrappedAerodromeAM.PositionState memory positionState) =
            (position.poolState, position.positionState);
        expectRevertWhen(expected, amount > type(uint128).max - poolState.totalWrapped, stdError.arithmeticError);
        expectRevertWhen(expected, amount > type(uint128).max - positionState.amountWrapped, stdError.arithmeticError);

        vm.record();
        vm.recordLogs();
        vm.prank(position.caller);
        (bool success, bytes memory result) =
            address(wrappedAM).call(abi.encodeCall(WrappedAerodromeAM.increaseLiquidity, (position.id, amount)));

        assertExpected(expected, success, result);
        if (!success) return;

        unchecked {
            poolState.totalWrapped += amount;
            positionState.amountWrapped += amount;
        }
        assertPoolState(poolState);
        assertPositionState(position.id, positionState);
        assertWritesOnlyStates(position.id, new bytes32[](0));

        Vm.Log[] memory logs = vm.getRecordedLogs();
        assertEq(logs.length, 1);
        assertPositionLog(
            logs[0], WrappedAerodromeAM.LiquidityIncreased.selector, position.id, pool, abi.encode(amount)
        );
    }

    /* //////////////////////////////////////////////////////////////
                                  TESTS
    ////////////////////////////////////////////////////////////// */

    function prove_getFeeBalances_AddsTheFeesPerLiquidityToThePoolAndToThePosition(
        WrappedAerodromeAM.PoolState memory poolState,
        WrappedAerodromeAM.PositionState memory positionState,
        uint256[2] memory fees
    ) public view {
        // Given: Any state of a pool with wrapped liquidity, and new fees that fit the position.
        vm.assume(poolState.totalWrapped > 0 && positionState.amountWrapped > 0);
        vm.assume(fees[0] <= type(uint256).max / 1e18 && fees[1] <= type(uint256).max / 1e18);
        (uint128 fee0PerLiquidity, uint256 earned0) = getEarnedFees(
            fees[0],
            poolState.totalWrapped,
            poolState.fee0PerLiquidity,
            positionState.fee0PerLiquidity,
            positionState.amountWrapped
        );
        (uint128 fee1PerLiquidity, uint256 earned1) = getEarnedFees(
            fees[1],
            poolState.totalWrapped,
            poolState.fee1PerLiquidity,
            positionState.fee1PerLiquidity,
            positionState.amountWrapped
        );
        unchecked {
            earned0 += positionState.fee0;
            earned1 += positionState.fee1;
        }
        vm.assume(earned0 < 2 ** 128);
        vm.assume(earned1 < 2 ** 128);

        // When: Getting the new fee balances.
        (bool success, bytes memory result) = getFeeBalances(poolState, positionState, fees[0], fees[1]);

        // Then: Both get the new fees per liquidity, and the position the fees it earned.
        assertTrue(success);
        (poolState.fee0PerLiquidity, poolState.fee1PerLiquidity) = (fee0PerLiquidity, fee1PerLiquidity);
        (positionState.fee0PerLiquidity, positionState.fee1PerLiquidity) = (fee0PerLiquidity, fee1PerLiquidity);
        (positionState.fee0, positionState.fee1) = (uint128(earned0), uint128(earned1));
        assertEq(keccak256(result), keccak256(abi.encode(poolState, positionState)));
    }

    function prove_getFeeBalances_RevertsWhenTheFeesOfToken0DoNotFitThePosition(
        WrappedAerodromeAM.PoolState memory poolState,
        WrappedAerodromeAM.PositionState memory positionState,
        uint256[2] memory fees
    ) public view {
        // Given: New fees of token0 with which the fees of the position do not fit a uint128.
        vm.assume(poolState.totalWrapped > 0 && positionState.amountWrapped > 0);
        vm.assume(fees[0] <= type(uint256).max / 1e18 && fees[1] <= type(uint256).max / 1e18);
        (, uint256 earned) = getEarnedFees(
            fees[0],
            poolState.totalWrapped,
            poolState.fee0PerLiquidity,
            positionState.fee0PerLiquidity,
            positionState.amountWrapped
        );
        unchecked {
            earned += positionState.fee0;
        }
        vm.assume(earned >= 2 ** 128);

        // When: Getting the new fee balances.
        (bool success, bytes memory result) = getFeeBalances(poolState, positionState, fees[0], fees[1]);

        // Then: It reverts without a reason.
        assertFalse(success);
        assertEq(result.length, 0);
    }

    function prove_getFeeBalances_RevertsWhenTheFeesOfToken1DoNotFitThePosition(
        WrappedAerodromeAM.PoolState memory poolState,
        WrappedAerodromeAM.PositionState memory positionState,
        uint256[2] memory fees
    ) public view {
        // Given: New fees of token1 with which the fees of the position do not fit a uint128.
        vm.assume(poolState.totalWrapped > 0 && positionState.amountWrapped > 0);
        vm.assume(fees[0] <= type(uint256).max / 1e18 && fees[1] <= type(uint256).max / 1e18);
        (, uint256 earned) = getEarnedFees(
            fees[1],
            poolState.totalWrapped,
            poolState.fee1PerLiquidity,
            positionState.fee1PerLiquidity,
            positionState.amountWrapped
        );
        unchecked {
            earned += positionState.fee1;
        }
        vm.assume(earned >= 2 ** 128);

        // When: Getting the new fee balances.
        (bool success, bytes memory result) = getFeeBalances(poolState, positionState, fees[0], fees[1]);

        // Then: It reverts without a reason.
        assertFalse(success);
        assertEq(result.length, 0);
    }

    function prove_getFeeBalances_RevertsForFeesFromTwoPow256Over1e18(
        WrappedAerodromeAM.PoolState memory poolState,
        WrappedAerodromeAM.PositionState memory positionState,
        uint256[2] memory fees
    ) public view {
        // Given: A pool with wrapped liquidity and new fees above the maximum word over 1e18.
        vm.assume(poolState.totalWrapped > 0);
        vm.assume(fees[0] > type(uint256).max / 1e18 || fees[1] > type(uint256).max / 1e18);

        // When: Getting the new fee balances.
        (bool success, bytes memory result) = getFeeBalances(poolState, positionState, fees[0], fees[1]);

        // Then: It reverts without a reason.
        assertFalse(success);
        assertEq(result.length, 0);
    }

    function prove_getFeeBalances_WithoutWrappedLiquidityAddsNoFeesToThePosition(
        WrappedAerodromeAM.PoolState memory poolState,
        WrappedAerodromeAM.PositionState memory positionState,
        uint256[2] memory fees
    ) public view {
        // Given: A pool without wrapped liquidity, or a position without it and fees that fit.
        vm.assume(poolState.totalWrapped == 0 || positionState.amountWrapped == 0);
        vm.assume(poolState.totalWrapped == 0 || fees[0] <= type(uint256).max / 1e18);
        vm.assume(poolState.totalWrapped == 0 || fees[1] <= type(uint256).max / 1e18);

        // When: Getting the new fee balances.
        (bool success, bytes memory result) = getFeeBalances(poolState, positionState, fees[0], fees[1]);

        // Then: The fees per liquidity of the pool grow only with wrapped liquidity.
        assertTrue(success);
        if (poolState.totalWrapped > 0) {
            (poolState.fee0PerLiquidity,) =
                getEarnedFees(fees[0], poolState.totalWrapped, poolState.fee0PerLiquidity, 0, 0);
            (poolState.fee1PerLiquidity,) =
                getEarnedFees(fees[1], poolState.totalWrapped, poolState.fee1PerLiquidity, 0, 0);
        }

        // And: The position only gets the fees per liquidity of the pool.
        (positionState.fee0PerLiquidity, positionState.fee1PerLiquidity) =
        (poolState.fee0PerLiquidity, poolState.fee1PerLiquidity);
        assertEq(keccak256(result), keccak256(abi.encode(poolState, positionState)));
    }

    function prove_getCurrentFees_AreTheClaimableFeesAndThoseOfTheWrappedLiquidity(
        uint128 totalWrapped,
        uint256[6] memory answers
    ) public {
        // Given: Any wrapped liquidity, and any claimable fees and indexes of the pool.
        WrappedAerodromeAM.PoolState memory poolState;
        poolState.totalWrapped = totalWrapped;
        wrappedAM.setPoolState(pool, poolState);
        setPoolAnswers(answers);

        // When: Getting the fees of the pool.
        (bool success, bytes memory result) =
            address(wrappedAM).staticcall(abi.encodeCall(WrappedMetadex03AMExtension.getCurrentFees, (pool)));

        // Then: They are the claimable fees and the index growth for the wrapped liquidity.
        (bool passes, bytes memory expected) =
            address(this).staticcall(abi.encodeCall(this.getExpectedCurrentFees, (totalWrapped, answers)));
        assertEq(success, passes);
        assertEq(keccak256(result), keccak256(expected));
    }

    function prove_feesOf_AreTheStoredFeesAndTheCurrentFeesOfThePool(
        Position memory position,
        uint256[6] memory answers
    ) public {
        // Given: Any states of a position and its pool, and any answers of the pool.
        setPosition(position);
        setPoolAnswers(answers);

        // When: Getting the fees of the position.
        (bool success, bytes memory result) =
            address(wrappedAM).staticcall(abi.encodeCall(WrappedAerodromeAM.feesOf, (position.id)));

        // Then: They are the fees with the current fees of the pool, or it reverts.
        (bool passes, bytes memory expected) =
            address(this).staticcall(abi.encodeCall(this.getExpectedFees, (position.poolState, position.positionState)));
        assertEq(success, passes);
        assertEq(keccak256(result), keccak256(expected));
    }

    /// forge-config: default.symbolic.max_depth = 100000
    function prove_decreaseLiquidity_OfPartOfTheLiquidity_RevertsAtItsFirstFailingCheckAndPays(
        Position memory position,
        uint128 amount,
        Fees memory fees,
        TransferAnswer[3] memory answers
    ) public {
        // Given: Any position, caller and answers, and an amount below both liquidities.
        vm.assume(amount < position.positionState.amountWrapped && amount <= position.poolState.totalWrapped);

        // When: The caller decreases the liquidity.
        // Then: It reverts at its first failing check, and else pays all fees and the amount.
        assertDecreaseLiquidity(
            position, amount, fees, answers, abi.encodeCall(WrappedAerodromeAM.decreaseLiquidity, (position.id, amount))
        );
    }

    /// forge-config: default.symbolic.max_depth = 100000
    function prove_decreaseLiquidity_OfAllLiquidity_RevertsAtItsFirstFailingCheckAndBurnsThePosition(
        Position memory position,
        Fees memory fees,
        TransferAnswer[3] memory answers
    ) public {
        // Given: Any position, caller and answers, and the liquidity of the position as amount.
        uint128 amount = position.positionState.amountWrapped;

        // When: The caller decreases the liquidity.
        // Then: It reverts at its first failing check, and else pays all and burns the position.
        assertDecreaseLiquidity(
            position, amount, fees, answers, abi.encodeCall(WrappedAerodromeAM.decreaseLiquidity, (position.id, amount))
        );
    }

    function prove_decreaseLiquidity_OfMoreThanTheLiquidityOfThePosition_Reverts(
        Position memory position,
        uint128 amount,
        Fees memory fees,
        TransferAnswer[3] memory answers
    ) public {
        // Given: Any position, caller and answers, and an amount above the liquidity of the position.
        vm.assume(amount > position.positionState.amountWrapped);

        // When: The caller decreases the liquidity.
        // Then: It reverts at its first failing check, at the latest with a panic.
        assertDecreaseLiquidity(
            position, amount, fees, answers, abi.encodeCall(WrappedAerodromeAM.decreaseLiquidity, (position.id, amount))
        );
    }

    function prove_decreaseLiquidity_OfMoreThanTheTotalLiquidity_Reverts(
        Position memory position,
        uint128 amount,
        Fees memory fees,
        TransferAnswer[3] memory answers
    ) public {
        // Given: Any position, caller and answers, and an amount above all wrapped liquidity.
        vm.assume(amount > position.poolState.totalWrapped);

        // When: The caller decreases the liquidity.
        // Then: It reverts at its first failing check, at the latest with a panic.
        assertDecreaseLiquidity(
            position, amount, fees, answers, abi.encodeCall(WrappedAerodromeAM.decreaseLiquidity, (position.id, amount))
        );
    }

    /// forge-config: default.symbolic.max_depth = 100000
    function prove_burn_RevertsAtItsFirstFailingCheckAndPaysTheFeesAndAllLiquidity(
        Position memory position,
        Fees memory fees,
        TransferAnswer[3] memory answers
    ) public {
        // Given: Any position and caller, and any answers of the pool and its tokens.
        // When: The caller burns the position.
        // Then: It reverts at its first failing check, and else pays all fees and all liquidity.
        assertDecreaseLiquidity(
            position,
            position.positionState.amountWrapped,
            fees,
            answers,
            abi.encodeCall(WrappedAerodromeAM.burn, (position.id))
        );
    }

    /// forge-config: default.symbolic.max_depth = 100000
    function prove_claimFees_RevertsAtItsFirstFailingCheckAndPaysTheFees(
        Position memory position,
        Fees memory fees,
        TransferAnswer[2] memory answers
    ) public {
        // Given: Any position and caller, and any answers of the pool and its tokens.
        setPosition(position);
        Expected memory expected = newExpected();
        expectRevertWhen(
            expected, position.owner != position.caller, abi.encodeWithSelector(WrappedAerodromeAM.NotOwner.selector)
        );
        expectFees(expected, position, fees);
        expectFeePayments(expected, position, answers);

        // When: The caller claims the fees.
        vm.record();
        vm.recordLogs();
        vm.prank(position.caller);
        (bool success, bytes memory result) =
            address(wrappedAM).call(abi.encodeWithSignature("claimFees(uint256)", position.id));

        // Then: It reverts at its first failing check, and else pays all fees.
        assertExpected(expected, success, result);
        if (!success) return;
        WrappedAerodromeAM.PositionState memory positionState = position.positionState;
        (uint128 fee0, uint128 fee1) = (positionState.fee0, positionState.fee1);
        assertEq(keccak256(result), keccak256(abi.encode(fee0, fee1)));

        // And: The position keeps its liquidity and has no fees left.
        (positionState.fee0, positionState.fee1) = (0, 0);
        assertPoolState(position.poolState);
        assertPositionState(position.id, positionState);
        assertWritesOnlyStates(position.id, new bytes32[](0));

        // And: The fees are emitted.
        Vm.Log[] memory logs = vm.getRecordedLogs();
        assertEq(logs.length, 1);
        assertPositionLog(
            logs[0], WrappedAerodromeAM.FeesPaid.selector, position.id, address(0), abi.encode(fee0, fee1)
        );
    }

    /// forge-config: default.symbolic.max_depth = 100000
    function prove_increaseLiquidity_RevertsAtItsFirstFailingCheckAndAddsTheLiquidity(
        Position memory position,
        uint128 amount,
        Fees memory fees,
        TransferAnswer memory answer
    ) public {
        // Given: Any position, caller and answers of the pool, and an amount that can be added.
        vm.assume(amount <= type(uint128).max - position.poolState.totalWrapped);
        vm.assume(amount <= type(uint128).max - position.positionState.amountWrapped);

        // When: The caller increases the liquidity.
        // Then: It reverts at its first failing check, and else adds the amount after the fees.
        assertIncreaseLiquidity(position, amount, fees, answer);
    }

    /// forge-config: default.symbolic.max_depth = 100000
    function prove_increaseLiquidity_OfAnAmountThatDoesNotFit_RevertsAtItsFirstFailingCheck(
        Position memory position,
        uint128 amount,
        Fees memory fees,
        TransferAnswer memory answer
    ) public {
        // Given: Any position, caller and answers of the pool.
        // And: An amount above what a uint128 can add to one of the liquidities.
        vm.assume(
            amount > type(uint128).max - position.poolState.totalWrapped
                || amount > type(uint128).max - position.positionState.amountWrapped
        );

        // When: The caller increases the liquidity.
        // Then: It reverts at its first failing check, at the latest with a panic.
        assertIncreaseLiquidity(position, amount, fees, answer);
    }

    /// forge-config: default.symbolic.max_depth = 100000
    function prove_mint_RevertsAtItsFirstFailingCheckAndMintsAPositionWithoutFees(
        Position memory position,
        uint128 amount,
        bool isAdded,
        Fees memory fees,
        TransferAnswer memory answer,
        Revert memory receiverAnswer,
        bytes32 received
    ) public {
        // Given: Any state of a pool and caller, a next id of any owner, and any answers.
        // And: An amount that can be added to the wrapped liquidity.
        vm.assume(amount <= type(uint128).max - position.poolState.totalWrapped);

        // When: The caller mints a position.
        // Then: It reverts at its first failing check, and else mints the next id.
        assertMint(position, amount, isAdded, fees, answer, receiverAnswer, received);
    }

    /// forge-config: default.symbolic.max_depth = 100000
    function prove_mint_OfAnAmountThatDoesNotFit_RevertsAtItsFirstFailingCheck(
        Position memory position,
        uint128 amount,
        bool isAdded,
        Fees memory fees,
        TransferAnswer memory answer
    ) public {
        // Given: Any state of a pool and caller, a next id of any owner, and any answers.
        // And: An amount above what a uint128 can add to the wrapped liquidity.
        vm.assume(amount > type(uint128).max - position.poolState.totalWrapped);

        // When: The caller mints a position.
        // Then: It reverts at its first failing check, at the latest with a panic.
        Revert memory receiverAnswer;
        assertMint(position, amount, isAdded, fees, answer, receiverAnswer, 0);
    }

    /// forge-config: default.symbolic.max_depth = 100000
    function prove_skim_RevertsAtItsFirstFailingCheckAndPaysTheLiquidityThatIsNotWrapped(
        Position memory position,
        address owner,
        bool isAdded,
        Fees memory fees,
        Revert memory balanceAnswer,
        uint256 balance,
        TransferAnswer memory answer
    ) public {
        // Given: Any owner, caller and state of a pool, and any answers of the pool.
        WrappedAerodromeAM.PositionState memory noPosition;
        position.positionState = noPosition;
        setPosition(position);
        vm.store(address(wrappedAM), ownerSlot, toWord(owner));
        if (!isAdded) wrappedAM.setTokens(pool, address(0), token1);

        // And: The first failing check.
        Expected memory expected = newExpected();
        expectRevertWhen(expected, position.caller != owner, toError("UNAUTHORIZED"));
        expectPoolAdded(expected, isAdded);
        expectFees(expected, position, fees);
        expectView(
            expected,
            pool,
            abi.encodeCall(ERC20(pool).balanceOf, (address(wrappedAM))),
            balanceAnswer,
            abi.encode(balance)
        );
        expectRevertWhen(expected, balance < position.poolState.totalWrapped, stdError.arithmeticError);
        unchecked {
            expectTransfer(
                expected,
                pool,
                abi.encodeCall(ERC20.transfer, (position.caller, balance - position.poolState.totalWrapped)),
                answer,
                "TRANSFER_FAILED"
            );
        }

        // When: The caller skims the pool.
        vm.record();
        vm.recordLogs();
        vm.prank(position.caller);
        (bool success, bytes memory result) = address(wrappedAM).call(abi.encodeCall(WrappedAerodromeAM.skim, (pool)));

        // Then: It reverts at its first failing check, else pays the balance above the wrapped.
        assertExpected(expected, success, result);
        if (!success) return;

        // And: Only the fees per liquidity of the pool change.
        assertEq(result.length, 0);
        assertPoolState(position.poolState);
        assertWritesOnlyStates(position.id, new bytes32[](0));
        WrappedAerodromeAM.PositionState memory unchanged;
        unchanged.pool = pool;
        assertPositionState(position.id, unchanged);
        assertEq(vm.getRecordedLogs().length, 0);
    }

    function prove_mint_increaseLiquidity_decreaseLiquidity_burn_claimFees_skim_RevertWhileLocked(
        address caller,
        uint256 locked,
        uint256 id,
        uint128 amount
    ) public {
        // Given: Any lock but one, and any caller, who owns the asset module.
        vm.assume(locked != 1);
        vm.store(address(wrappedAM), lockedSlot, bytes32(locked));
        vm.store(address(wrappedAM), ownerSlot, toWord(caller));
        bytes[6] memory calls_ = [
            abi.encodeCall(WrappedAerodromeAM.mint, (pool, amount)),
            abi.encodeCall(WrappedAerodromeAM.increaseLiquidity, (id, amount)),
            abi.encodeCall(WrappedAerodromeAM.decreaseLiquidity, (id, amount)),
            abi.encodeCall(WrappedAerodromeAM.burn, (id)),
            abi.encodeWithSignature("claimFees(uint256)", id),
            abi.encodeCall(WrappedAerodromeAM.skim, (pool))
        ];

        for (uint256 i; i < 6; ++i) {
            // When: The caller calls a function that writes positions or fees.
            vm.prank(caller);
            (bool success, bytes memory result) = address(wrappedAM).call(calls_[i]);

            // Then: It reverts.
            assertFalse(success);
            assertEq(result, toError("REENTRANCY"));
        }
    }

    function prove_claimFees_PaysWhatFeesOfReturnsBeforeIt(Position memory position, Fees memory fees) public {
        // Given: Any position of the caller, and any fees of the pool.
        vm.assume(position.poolState.totalWrapped > 0);
        setPosition(position);
        vm.store(address(wrappedAM), toSlot(position.id, ownerOfSlot), toWord(position.caller));
        setPoolAnswers([fees.fee0, 0, 0, fees.fee1, 0, 0]);
        Expected memory expected = newExpected();
        fees.answer.reverts = false;
        expectFees(expected, position, fees);
        addAnswer(fees.answer, abi.encode(true));
        addAnswer(fees.answer, abi.encode(true));

        // When: The owner claims the fees after reading them.
        (bool passes, bytes memory expectedResult) =
            address(wrappedAM).staticcall(abi.encodeCall(WrappedAerodromeAM.feesOf, (position.id)));
        vm.prank(position.caller);
        (bool success, bytes memory result) =
            address(wrappedAM).call(abi.encodeWithSignature("claimFees(uint256)", position.id));

        // Then: It pays what feesOf returned, or reverts as feesOf did.
        assertEq(success, passes);
        assertEq(keccak256(result), keccak256(expectedResult));
    }
}
