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
import { StakedMetadex03CLAMExtension } from "../../../utils/extensions/StakedMetadex03CLAMExtension.sol";
import { StakedSlipstreamAM } from "../../../../src/asset-modules/Slipstream/StakedSlipstreamAM.sol";
import { StakingContracts_Symbolic_Test } from "./StakingContracts.symbolic.t.sol";
import { stdError } from "../../../../lib/forge-std/src/StdError.sol";
import { Vm } from "../../../../lib/forge-std/src/Vm.sol";

/**
 * @notice Common logic of the symbolic tests for the positions of the contract "StakedMetadex03CLAM".
 */
// forge-lint: disable-next-item(unsafe-typecast)
abstract contract StakedPositions_Symbolic_Test is ExternalCalls_Symbolic_Test, StakingContracts_Symbolic_Test {
    /* //////////////////////////////////////////////////////////////
                                CONSTANTS
    ////////////////////////////////////////////////////////////// */

    uint256 internal constant POOL_TO_GAUGE_SLOT = 15;

    /* //////////////////////////////////////////////////////////////
                                 STRUCTS
    ////////////////////////////////////////////////////////////// */

    struct Position {
        bool isRoot;
        address caller;
        bool isContract;
        uint256 id;
        address owner;
        uint256 balance;
        uint256 word;
        address surplusRecipient;
    }

    struct TransferAnswer {
        bool reverts;
        uint256 word;
    }

    struct LiquidityPosition {
        bool isRewardToken0;
        bool isRewardToken1;
        bool isReversed;
        bool isAdded;
        bool isMintedBefore;
        uint96 nonce;
        address operator;
        int24 tickSpacing;
        int24 tickLower;
        int24 tickUpper;
        uint128 liquidity;
        uint256[2] feeGrowthInside;
        uint128[2] tokensOwed;
        uint256 rewardBalance;
        uint256[2] balances;
    }

    /* //////////////////////////////////////////////////////////////
                             TEST CONTRACTS
    ////////////////////////////////////////////////////////////// */

    StakingContracts internal contracts;
    address internal gauge;
    address internal pool;
    address internal receiver;
    address internal registry;
    StakedMetadex03CLAMExtension internal stakedAM;
    StakedMetadex03CLAMExtension internal stakedAMOnLeaf;
    StakedMetadex03CLAMExtension internal stakedAMOnRoot;
    address internal tokenAbove;
    address internal tokenBelow;

    /* //////////////////////////////////////////////////////////////
                                VARIABLES
    ////////////////////////////////////////////////////////////// */

    uint256 internal balanceOfSlot = 8;
    uint256 internal getApprovedSlot = 9;
    bytes32 internal lockedSlot = bytes32(uint256(11));
    uint256 internal ownerOfSlot = 7;
    bytes32 internal ownerSlot = 0;
    uint256 internal positionStateSlot = 16;
    bytes32 internal surplusRecipientSlot = bytes32(uint256(12));

    /* //////////////////////////////////////////////////////////////
                                  SETUP
    ////////////////////////////////////////////////////////////// */

    function setUp() public virtual override {
        calls = ExternalCallsMock(deployCode("ExternalCallsMock.sol:ExternalCallsMock"));
        contracts = StakingContracts({
            clFactory: address(new CalleeMock(address(calls))),
            factoryRegistry: address(new CalleeMock(address(calls))),
            gaugeFactory: address(new CalleeMock(address(calls))),
            handler: address(new CalleeMock(address(calls))),
            leafVoter: address(new CalleeMock(address(calls))),
            positionManager: address(new CalleeMock(address(calls))),
            rewardToken: address(0x7001)
        });
        gauge = address(new CalleeMock(address(calls)));
        pool = address(new CalleeMock(address(calls)));
        receiver = address(new CalleeMock(address(calls)));
        registry = address(new CalleeMock(address(calls)));
        tokenAbove = address(0x7002);
        tokenBelow = address(0x7000);
        vm.etch(contracts.rewardToken, gauge.code);
        vm.etch(tokenAbove, gauge.code);
        vm.etch(tokenBelow, gauge.code);
        stakedAMOnLeaf = deployStakedAM(false, 0);
        stakedAMOnRoot = deployStakedAM(true, 1e18);
    }

    /* //////////////////////////////////////////////////////////////
                              HELPER FUNCTIONS
    ////////////////////////////////////////////////////////////// */

    function deployStakedAM(bool isRoot, uint256 minRedeemAmount)
        internal
        virtual
        returns (StakedMetadex03CLAMExtension stakedAM_)
    {
        setStakingContracts(contracts, isRoot, minRedeemAmount);
        stakedAM_ = new StakedMetadex03CLAMExtension(
            address(this), registry, contracts.gaugeFactory, contracts.rewardToken, address(this)
        );
        vm.clearMockedCalls();
    }

    function setPosition(Position memory position) internal virtual {
        // Stages any position of an added gauge, and any caller, on a root or a leaf chain.
        stakedAM = position.isRoot ? stakedAMOnRoot : stakedAMOnLeaf;
        address target = address(stakedAM);
        vm.store(target, toSlot(position.id, positionStateSlot), bytes32(position.word));
        vm.store(target, addToSlot(toSlot(position.id, positionStateSlot), 1), toWord(gauge));
        vm.store(target, toSlot(position.id, ownerOfSlot), toWord(position.owner));
        vm.store(target, toSlot(position.id, getApprovedSlot), toWord(position.owner));
        vm.store(target, toSlot(uint160(position.caller), balanceOfSlot), bytes32(position.balance));
        vm.store(target, surplusRecipientSlot, toWord(position.surplusRecipient));
    }

    function expectBalance(Expected memory expected, address token, Revert memory answer, uint256 balance) internal {
        // Stages the next read of a balance of the asset module.
        expectView(
            expected, token, abi.encodeCall(ERC20(token).balanceOf, (address(stakedAM))), answer, abi.encode(balance)
        );
    }

    function expectTransfer(
        Expected memory expected,
        address token,
        address to,
        uint256 amount,
        TransferAnswer memory answer
    ) internal {
        // Stages a transfer of an amount above zero, that passes only when it returns true.
        if (expected.reverts || amount == 0) return;
        expectCall(
            expected,
            token,
            abi.encodeCall(ERC20.transfer, (to, amount)),
            Revert({ reverts: answer.reverts, reason: 0 }),
            abi.encode(answer.word)
        );
        if (!answer.reverts && answer.word == 1) return;
        expected.reverts = true;
        expected.result = toError("TRANSFER_FAILED");
    }

    function assertTransferLog(Vm.Log memory log, address from, address to, uint256 id) internal view {
        assertEq(log.emitter, address(stakedAM));
        assertEq(log.topics.length, 4);
        assertEq(log.topics[0], ERC721.Transfer.selector);
        assertEq(log.topics[1], toWord(from));
        assertEq(log.topics[2], toWord(to));
        assertEq(uint256(log.topics[3]), id);
    }

    function getTokens(LiquidityPosition memory liquidityPosition) internal view returns (address[2] memory tokens) {
        if (liquidityPosition.isReversed) return [tokenAbove, tokenBelow];
        tokens[0] = liquidityPosition.isRewardToken0 ? contracts.rewardToken : tokenBelow;
        tokens[1] = liquidityPosition.isRewardToken1 ? contracts.rewardToken : tokenAbove;
    }

    function getPool(address[2] memory tokens, int24 tickSpacing, address poolImplementation)
        internal
        view
        returns (address pool_)
    {
        bytes32 initCodeHash = keccak256(
            abi.encodePacked(
                hex"3d602d80600a3d3981f3363d3d373d3d3d363d73", poolImplementation, hex"5af43d82803e903d91602b57fd5bf3"
            )
        );
        bytes32 salt = keccak256(abi.encode(tokens[0], tokens[1], tickSpacing));
        pool_ = address(
            uint160(uint256(keccak256(abi.encodePacked(bytes1(0xff), contracts.clFactory, salt, initCodeHash))))
        );
    }

    function encodePosition(LiquidityPosition memory liquidityPosition, address[2] memory tokens)
        internal
        pure
        returns (bytes memory data)
    {
        data = abi.encodePacked(
            abi.encode(
                liquidityPosition.nonce,
                liquidityPosition.operator,
                tokens[0],
                tokens[1],
                liquidityPosition.tickSpacing,
                liquidityPosition.tickLower
            ),
            abi.encode(
                liquidityPosition.tickUpper,
                liquidityPosition.liquidity,
                liquidityPosition.feeGrowthInside,
                liquidityPosition.tokensOwed
            )
        );
    }

    function expectTokenPayments(
        Expected memory expected,
        Position memory position,
        LiquidityPosition memory liquidityPosition,
        address[2] memory tokens,
        TransferAnswer[2] memory transfers
    ) internal {
        // Stages the transfers of the tokens the asset module holds, without the reward balance before the stake.
        if (expected.reverts) return;
        uint256[2] memory balances = liquidityPosition.balances;
        if (tokens[0] == contracts.rewardToken) {
            expectRevertWhen(expected, balances[0] < liquidityPosition.rewardBalance, stdError.arithmeticError);
            unchecked {
                balances[0] -= liquidityPosition.rewardBalance;
            }
        } else if (tokens[1] == contracts.rewardToken) {
            expectRevertWhen(expected, balances[1] < liquidityPosition.rewardBalance, stdError.arithmeticError);
            unchecked {
                balances[1] -= liquidityPosition.rewardBalance;
            }
        }
        expectTransfer(expected, tokens[0], position.caller, balances[0], transfers[0]);
        expectTransfer(expected, tokens[1], position.caller, balances[1], transfers[1]);
    }

    function expectMint(Expected memory expected, Position memory position, Revert memory answer, bytes32 received)
        internal
    {
        // Stages the mint of the position to the caller.
        expectRevertWhen(expected, position.caller == address(0), toError("INVALID_RECIPIENT"));
        expectRevertWhen(expected, position.owner != address(0), toError("ALREADY_MINTED"));
        if (expected.reverts || !position.isContract) return;
        bytes memory call_ =
            abi.encodeCall(ERC721TokenReceiver.onERC721Received, (receiver, address(0), position.id, ""));
        expectCall(expected, receiver, call_, answer, abi.encode(received));
        expectRevertWhen(expected, uint224(uint256(received)) != 0, "");
        expectRevertWhen(
            expected, received != bytes32(ERC721TokenReceiver.onERC721Received.selector), toError("UNSAFE_RECIPIENT")
        );
    }

    function assertRewardLog(Vm.Log memory log, uint256 id, uint256 rewards) internal view {
        assertEq(log.emitter, address(stakedAM));
        assertEq(log.topics.length, 3);
        assertEq(log.topics[0], StakedSlipstreamAM.RewardPaid.selector);
        assertEq(uint256(log.topics[1]), id);
        assertEq(log.topics[2], toWord(contracts.rewardToken));
        assertEq(keccak256(log.data), keccak256(abi.encode(uint128(rewards))));
    }
}
