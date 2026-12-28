/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { ICLFactory } from "../../../../src/asset-modules/Slipstream/interfaces/ICLFactory.sol";
import { IMetadex03CLGauge } from "../../../../src/asset-modules/Metadex03/interfaces/IMetadex03CLGauge.sol";
import {
    INonfungiblePositionManager
} from "../../../../src/asset-modules/Slipstream/interfaces/INonfungiblePositionManager.sol";
import { StakedPositions_Symbolic_Test } from "./StakedPositions.symbolic.t.sol";
import { StakedSlipstreamAM } from "../../../../src/asset-modules/Slipstream/StakedSlipstreamAM.sol";
import { Vm } from "../../../../lib/forge-std/src/Vm.sol";

/**
 * @notice Symbolic tests for the function "mint()" of the contract "StakedMetadex03CLAM".
 */
// forge-lint: disable-next-item(unsafe-typecast)
contract StakedMetadex03CLAM_Mint_Symbolic_Test is StakedPositions_Symbolic_Test {
    /* //////////////////////////////////////////////////////////////
                                CONSTANTS
    ////////////////////////////////////////////////////////////// */

    uint256 internal constant ASSET_TO_UNDERLYING_ASSETS_SLOT = 14;

    /* //////////////////////////////////////////////////////////////
                              HELPER FUNCTIONS
    ////////////////////////////////////////////////////////////// */

    function assertMinted(
        Position memory position,
        LiquidityPosition memory liquidityPosition,
        address[2] memory tokens
    ) internal view {
        address target = address(stakedAM);
        {
            (int24 tickLower, int24 tickUpper, uint128 liquidity, address gauge_) = stakedAM.positionState(position.id);
            assertEq(tickLower, liquidityPosition.tickLower);
            assertEq(tickUpper, liquidityPosition.tickUpper);
            assertEq(liquidity, liquidityPosition.liquidity);
            assertEq(gauge_, gauge);
        }
        bytes32 assetKey = bytes32(position.id << 160 | uint160(target));
        bytes32[] memory keys = stakedAM.getUnderlyingAssets(assetKey);
        assertEq(keys.length, 3);
        assertEq(keys[0], toWord(tokens[0]));
        assertEq(keys[1], toWord(tokens[1]));
        assertEq(keys[2], toWord(contracts.rewardToken));
        bytes32[] memory slots = new bytes32[](9);
        slots[0] = lockedSlot;
        slots[1] = toSlot(position.id, positionStateSlot);
        slots[2] = addToSlot(slots[1], 1);
        slots[3] = toSlot(position.id, ownerOfSlot);
        slots[4] = toSlot(uint160(position.caller), balanceOfSlot);
        slots[5] = keccak256(abi.encode(assetKey, ASSET_TO_UNDERLYING_ASSETS_SLOT));
        slots[6] = keccak256(abi.encode(slots[5]));
        slots[7] = addToSlot(slots[6], 1);
        slots[8] = addToSlot(slots[6], 2);
        assertEq(vm.load(target, slots[3]), toWord(position.caller));
        unchecked {
            assertEq(uint256(vm.load(target, slots[4])), position.balance + 1);
        }
        assertWritesOnly(target, slots);
        assertEq(uint256(vm.load(target, lockedSlot)), 1);
    }

    function setPassingAfterTheStake(
        Position memory position,
        LiquidityPosition memory liquidityPosition,
        Revert[9] memory answers
    ) internal pure {
        // Stages a caller without code, a new id, and no tokens in the asset module after the stake.
        (position.isRoot, position.isContract, position.owner) = (false, false, address(0));
        vm.assume(position.caller != address(0));
        (liquidityPosition.isRewardToken0, liquidityPosition.isRewardToken1) = (false, false);
        liquidityPosition.isMintedBefore = false;
        liquidityPosition.balances = [uint256(0), 0];
        (answers[6].reverts, answers[7].reverts) = (false, false);
    }

    function setStakeable(
        Position memory position,
        LiquidityPosition memory liquidityPosition,
        Revert[9] memory answers
    ) internal pure {
        // Stages a liquidity position in an added gauge, and contracts that answer until the stake.
        position.isRoot = false;
        vm.assume(position.id <= type(uint96).max && liquidityPosition.liquidity > 0);
        (liquidityPosition.isAdded, liquidityPosition.isReversed) = (true, false);
        liquidityPosition.isMintedBefore = false;
        for (uint256 i; i < 6; ++i) {
            answers[i].reverts = false;
        }
    }

    function setPool(
        Position memory position,
        LiquidityPosition memory liquidityPosition,
        address[2] memory tokens,
        address poolImplementation
    ) internal {
        // Stages the gauge of the pool, and the underlying assets an earlier position with the id left.
        address pool_ = getPool(tokens, liquidityPosition.tickSpacing, poolImplementation);
        address gauge_ = liquidityPosition.isAdded ? gauge : address(0);
        vm.store(address(stakedAM), toSlot(uint160(pool_), POOL_TO_GAUGE_SLOT), toWord(gauge_));
        bytes32 slot = toSlot(position.id << 160 | uint160(address(stakedAM)), ASSET_TO_UNDERLYING_ASSETS_SLOT);
        if (liquidityPosition.isMintedBefore) vm.store(address(stakedAM), slot, bytes32(uint256(3)));
        else vm.store(address(stakedAM), slot, 0);
    }

    function expectStake(
        Expected memory expected,
        Position memory position,
        LiquidityPosition memory liquidityPosition,
        address[2] memory tokens,
        address poolImplementation,
        Revert[9] memory answers
    ) internal {
        // Stages the calls and the checks until the liquidity position is staked.
        expectRevertWhen(
            expected, position.id > type(uint96).max, abi.encodeWithSelector(StakedSlipstreamAM.InvalidId.selector)
        );
        address positionManager = contracts.positionManager;
        bytes memory call_ = abi.encodeWithSignature(
            "safeTransferFrom(address,address,uint256)", position.caller, address(stakedAM), position.id
        );
        expectCall(expected, positionManager, call_, answers[0], "");
        call_ = abi.encodeCall(INonfungiblePositionManager.positions, (position.id));
        expectView(expected, positionManager, call_, answers[1], encodePosition(liquidityPosition, tokens));
        expectRevertWhen(
            expected,
            liquidityPosition.liquidity == 0,
            abi.encodeWithSelector(StakedSlipstreamAM.ZeroLiquidity.selector)
        );
        expectRevertWhen(expected, liquidityPosition.isReversed, "");
        call_ = abi.encodeCall(ICLFactory.poolImplementation, ());
        expectView(expected, contracts.clFactory, call_, answers[2], abi.encode(poolImplementation));
        address gauge_ = liquidityPosition.isAdded ? gauge : address(0);
        call_ = abi.encodeCall(INonfungiblePositionManager.approve, (gauge_, position.id));
        expectCall(expected, positionManager, call_, answers[3], "");
        expectBalance(expected, contracts.rewardToken, answers[4], liquidityPosition.rewardBalance);
        expectRevertWhen(
            expected, !liquidityPosition.isAdded, abi.encodeWithSelector(StakedSlipstreamAM.GaugeNotValid.selector)
        );
        expectCall(expected, gauge, abi.encodeCall(IMetadex03CLGauge.deposit, (position.id)), answers[5], "");
    }

    function assertMint(
        Position memory position,
        LiquidityPosition memory liquidityPosition,
        address poolImplementation,
        Revert[9] memory answers,
        TransferAnswer[2] memory transfers,
        bytes32 received
    ) internal {
        if (position.isContract) position.caller = receiver;
        else vm.assume(position.caller.code.length == 0);
        setPosition(position);
        vm.store(address(stakedAM), addToSlot(toSlot(position.id, positionStateSlot), 1), bytes32(position.word));
        address[2] memory tokens = getTokens(liquidityPosition);
        setPool(position, liquidityPosition, tokens, poolImplementation);
        Expected memory expected = newExpected();
        expectStake(expected, position, liquidityPosition, tokens, poolImplementation, answers);
        expectBalance(expected, tokens[0], answers[6], liquidityPosition.balances[0]);
        expectBalance(expected, tokens[1], answers[7], liquidityPosition.balances[1]);
        expectTokenPayments(expected, position, liquidityPosition, tokens, transfers);
        expectMint(expected, position, answers[8], received);

        vm.record();
        vm.recordLogs();
        vm.prank(position.caller);
        (bool success, bytes memory result) =
            address(stakedAM).call(abi.encodeCall(StakedSlipstreamAM.mint, (position.id)));

        assertExpected(expected, success, result);
        if (!success) return;

        assertEq(abi.decode(result, (uint256)), position.id);
        assertMinted(position, liquidityPosition, tokens);

        Vm.Log[] memory logs = vm.getRecordedLogs();
        assertEq(logs.length, 1);
        assertTransferLog(logs[0], address(0), position.caller, position.id);
    }

    /* //////////////////////////////////////////////////////////////
                                  TESTS
    ////////////////////////////////////////////////////////////// */

    /// forge-config: default.symbolic.max_depth = 100000
    function prove_mint_OfTokensInTheWrongOrder_RevertsAtItsFirstFailingCheck(
        Position memory position,
        LiquidityPosition memory liquidityPosition,
        address poolImplementation,
        Revert[9] memory answers
    ) public {
        // Given: Any liquidity position with its tokens in the wrong order, and any answers.
        (liquidityPosition.isReversed, liquidityPosition.isAdded) = (true, true);
        setPassingAfterTheStake(position, liquidityPosition, answers);

        // When: The caller stakes the liquidity position.
        // Then: It reverts at its first failing check, at the latest for the order of the tokens.
        TransferAnswer[2] memory transfers;
        assertMint(position, liquidityPosition, poolImplementation, answers, transfers, 0);
    }

    /// forge-config: default.symbolic.max_depth = 100000
    function prove_mint_WithoutAGauge_RevertsAtItsFirstFailingCheck(
        Position memory position,
        LiquidityPosition memory liquidityPosition,
        address poolImplementation,
        Revert[9] memory answers
    ) public {
        // Given: Any liquidity position in a pool without an added gauge, and any answers.
        (liquidityPosition.isReversed, liquidityPosition.isAdded) = (false, false);
        setPassingAfterTheStake(position, liquidityPosition, answers);

        // When: The caller stakes the liquidity position.
        // Then: It reverts at its first failing check, at the latest for the gauge.
        TransferAnswer[2] memory transfers;
        assertMint(position, liquidityPosition, poolImplementation, answers, transfers, 0);
    }

    /// forge-config: default.symbolic.max_depth = 100000
    function prove_mint_UntilTheStake_RevertsAtItsFirstFailingCheckAndStakesTheLiquidityPosition(
        Position memory position,
        LiquidityPosition memory liquidityPosition,
        address poolImplementation,
        Revert[9] memory answers
    ) public {
        // Given: Any liquidity position in a pool with an added gauge, and any answers.
        (liquidityPosition.isReversed, liquidityPosition.isAdded) = (false, true);
        setPassingAfterTheStake(position, liquidityPosition, answers);

        // When: The caller stakes the liquidity position.
        // Then: It reverts at its first failing check, and else stakes it and mints the position.
        TransferAnswer[2] memory transfers;
        assertMint(position, liquidityPosition, poolImplementation, answers, transfers, 0);
    }

    /// forge-config: default.symbolic.max_depth = 100000
    function prove_mint_OfAnIdMintedBefore_ReplacesTheUnderlyingAssetsOfTheEarlierPosition(
        Position memory position,
        LiquidityPosition memory liquidityPosition,
        address poolImplementation
    ) public {
        // Given: Any liquidity position the asset module can stake, for a caller without code.
        Revert[9] memory answers;
        setPassingAfterTheStake(position, liquidityPosition, answers);
        setStakeable(position, liquidityPosition, answers);

        // And: An id with the three underlying assets of an earlier position.
        liquidityPosition.isMintedBefore = true;

        // When: The caller stakes the liquidity position.
        // Then: The position has the underlying assets of the liquidity position.
        TransferAnswer[2] memory transfers;
        assertMint(position, liquidityPosition, poolImplementation, answers, transfers, 0);
    }

    /// forge-config: default.symbolic.max_depth = 100000
    function prove_mint_AfterTheStake_WithoutTheRewardToken_RevertsAtItsFirstFailingCheckAndPaysTheFees(
        Position memory position,
        LiquidityPosition memory liquidityPosition,
        address poolImplementation,
        Revert[9] memory answers,
        TransferAnswer[2] memory transfers
    ) public {
        // Given: Any staked liquidity position of a caller without code, and a new id.
        setStakeable(position, liquidityPosition, answers);
        (position.isContract, position.owner) = (false, address(0));
        vm.assume(position.caller != address(0));

        // And: Tokens that are not the reward token.
        (liquidityPosition.isRewardToken0, liquidityPosition.isRewardToken1) = (false, false);

        // When: The caller stakes it, with any balances and transfers after the stake.
        // Then: It reverts at its first failing check, and else pays the tokens and mints.
        assertMint(position, liquidityPosition, poolImplementation, answers, transfers, 0);
    }

    /// forge-config: default.symbolic.max_depth = 100000
    function prove_mint_AfterTheStake_WithTheRewardTokenAsToken0_RevertsAtItsFirstFailingCheckAndPaysTheFees(
        Position memory position,
        LiquidityPosition memory liquidityPosition,
        address poolImplementation,
        Revert[9] memory answers,
        TransferAnswer[2] memory transfers
    ) public {
        // Given: Any staked liquidity position of a caller without code, and a new id.
        setStakeable(position, liquidityPosition, answers);
        (position.isContract, position.owner) = (false, address(0));
        vm.assume(position.caller != address(0));

        // And: The reward token as token0.
        (liquidityPosition.isRewardToken0, liquidityPosition.isRewardToken1) = (true, false);

        // When: The caller stakes it, with any balances and transfers after the stake.
        // Then: It reverts at its first failing check, and else pays the tokens and mints.
        assertMint(position, liquidityPosition, poolImplementation, answers, transfers, 0);
    }

    /// forge-config: default.symbolic.max_depth = 100000
    function prove_mint_AfterTheStake_WithTheRewardTokenAsToken1_RevertsAtItsFirstFailingCheckAndPaysTheFees(
        Position memory position,
        LiquidityPosition memory liquidityPosition,
        address poolImplementation,
        Revert[9] memory answers,
        TransferAnswer[2] memory transfers
    ) public {
        // Given: Any staked liquidity position of a caller without code, and a new id.
        setStakeable(position, liquidityPosition, answers);
        (position.isContract, position.owner) = (false, address(0));
        vm.assume(position.caller != address(0));

        // And: The reward token as token1.
        (liquidityPosition.isRewardToken0, liquidityPosition.isRewardToken1) = (false, true);

        // When: The caller stakes it, with any balances and transfers after the stake.
        // Then: It reverts at its first failing check, and else pays the tokens and mints.
        assertMint(position, liquidityPosition, poolImplementation, answers, transfers, 0);
    }

    /// forge-config: default.symbolic.max_depth = 100000
    function prove_mint_AfterTheFees_RevertsAtItsFirstFailingCheckAndMintsThePosition(
        Position memory position,
        LiquidityPosition memory liquidityPosition,
        address poolImplementation,
        Revert memory receiverAnswer,
        bytes32 received
    ) public {
        // Given: Any staked liquidity position without tokens to pay.
        Revert[9] memory answers;
        answers[8] = receiverAnswer;
        setStakeable(position, liquidityPosition, answers);
        (liquidityPosition.isRewardToken0, liquidityPosition.isRewardToken1) = (false, false);
        liquidityPosition.balances = [uint256(0), 0];

        // When: Any caller stakes it, with or without code, for an id of any owner.
        // Then: It reverts at its first failing check, and else mints the position.
        TransferAnswer[2] memory transfers;
        assertMint(position, liquidityPosition, poolImplementation, answers, transfers, received);
    }
}
