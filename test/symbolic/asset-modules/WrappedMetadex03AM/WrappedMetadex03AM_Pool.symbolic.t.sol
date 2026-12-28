/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { CalleeMock } from "../../accounts/CalleeMock.sol";
import { ERC20 } from "../../../../lib/solmate/src/tokens/ERC20.sol";
import { ExternalCalls_Symbolic_Test } from "../../accounts/ExternalCalls.symbolic.t.sol";
import { ExternalCallsMock } from "../../accounts/ExternalCallsMock.sol";
import { FixedPointMathLib } from "../../../../lib/solmate/src/utils/FixedPointMathLib.sol";
import { PoolHarness } from "./PoolHarness.sol";
import { WrappedAerodromeAM } from "../../../../src/asset-modules/Aerodrome-Finance/WrappedAerodromeAM.sol";
import { WrappedMetadex03AMExtension } from "../../../utils/extensions/WrappedMetadex03AMExtension.sol";

/**
 * @notice Symbolic tests for the fees a Metadex03 pool pays to the contract "WrappedMetadex03AM".
 */
contract WrappedMetadex03AM_Pool_Symbolic_Test is ExternalCalls_Symbolic_Test {
    using FixedPointMathLib for uint256;

    /* //////////////////////////////////////////////////////////////
                             TEST CONTRACTS
    ////////////////////////////////////////////////////////////// */

    PoolHarness internal pool;
    address internal token0;
    address internal token1;
    WrappedMetadex03AMExtension internal wrappedAM;

    /* //////////////////////////////////////////////////////////////
                                  SETUP
    ////////////////////////////////////////////////////////////// */

    function setUp() public virtual override {
        calls = ExternalCallsMock(deployCode("ExternalCallsMock.sol:ExternalCallsMock"));
        token0 = address(new CalleeMock(address(calls)));
        token1 = address(new CalleeMock(address(calls)));
        pool = new PoolHarness(token0, token1);
        wrappedAM = new WrappedMetadex03AMExtension(address(this), address(0));
    }

    /* //////////////////////////////////////////////////////////////
                              HELPER FUNCTIONS
    ////////////////////////////////////////////////////////////// */

    function getExpectedFees(uint256 balance, uint256[3] memory fees0, uint256[3] memory fees1)
        external
        pure
        returns (uint256 fee0, uint256 fee1)
    {
        (fee0, fee1) = (fees0[0], fees1[0]);
        if (balance == 0) return (fee0, fee1);
        fee0 += balance.mulDivDown(fees0[1] - fees0[2], 1e18);
        fee1 += balance.mulDivDown(fees1[1] - fees1[2], 1e18);
    }

    /* //////////////////////////////////////////////////////////////
                                  TESTS
    ////////////////////////////////////////////////////////////// */

    function prove_getCurrentFees_AreTheFeesThePoolPaysForTheWrappedLiquidity(
        uint128 totalWrapped,
        uint256[3] memory fees0,
        uint256[3] memory fees1
    ) public {
        // Given: Any fees of a pool in which the asset module holds the wrapped liquidity.
        vm.assume(totalWrapped > 0);
        WrappedAerodromeAM.PoolState memory poolState;
        poolState.totalWrapped = totalWrapped;
        wrappedAM.setPoolState(address(pool), poolState);
        pool.mint(address(wrappedAM), totalWrapped);
        pool.setFees(address(wrappedAM), fees0, fees1);
        Revert memory answer;
        addAnswer(answer, abi.encode(true));
        addAnswer(answer, abi.encode(true));

        // When: The asset module reads its fees and claims them.
        (bool success, bytes memory result) =
            address(wrappedAM).staticcall(abi.encodeCall(WrappedMetadex03AMExtension.getCurrentFees, (address(pool))));
        vm.prank(address(wrappedAM));
        (bool claimed, bytes memory fees) =
            address(pool).call(abi.encodeWithSignature("claimFees(address)", address(wrappedAM)));

        // Then: The pool pays the fees that were read, and reverts when the read reverts.
        assertEq(claimed, success);
        if (!success) return;
        assertEq(keccak256(fees), keccak256(result));

        // And: It transfers exactly these amounts to the asset module.
        (uint256 fee0, uint256 fee1) = abi.decode(result, (uint256, uint256));
        uint256 index;
        if (fee0 > 0) assertCall(index++, token0, 0, abi.encodeCall(ERC20.transfer, (address(wrappedAM), fee0)));
        if (fee1 > 0) assertCall(index++, token1, 0, abi.encodeCall(ERC20.transfer, (address(wrappedAM), fee1)));
        assertEq(calls.callsLength(), index);
    }

    function prove_claimFees_OfThePool_PaysTheFeesOfTheWholeBalance(
        uint256 balance,
        uint256[3] memory fees0,
        uint256[3] memory fees1
    ) public {
        // Given: Any balance of the asset module in the pool, and any fees of the pool.
        pool.mint(address(wrappedAM), balance);
        pool.setFees(address(wrappedAM), fees0, fees1);
        Revert memory answer;
        addAnswer(answer, abi.encode(true));
        addAnswer(answer, abi.encode(true));

        // When: The asset module claims the fees.
        vm.prank(address(wrappedAM));
        (bool success, bytes memory result) =
            address(pool).call(abi.encodeWithSignature("claimFees(address)", address(wrappedAM)));

        // Then: The pool pays the claimable fees and those of the whole balance.
        (bool passes, bytes memory expected) =
            address(this).staticcall(abi.encodeCall(this.getExpectedFees, (balance, fees0, fees1)));
        assertEq(success, passes);
        if (success) assertEq(keccak256(result), keccak256(expected));
    }
}
