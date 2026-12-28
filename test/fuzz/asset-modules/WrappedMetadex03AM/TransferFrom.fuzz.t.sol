/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { ERC20 } from "../../../../lib/solmate/src/tokens/ERC20.sol";
import { WrappedAerodromeAM } from "../../../../src/asset-modules/Aerodrome-Finance/WrappedAerodromeAM.sol";
import { WrappedMetadex03AM_Fuzz_Test } from "./_WrappedMetadex03AM.fuzz.t.sol";

/**
 * @notice Fuzz tests for the function "transferFrom" of contract "WrappedMetadex03AM".
 */
contract TransferFrom_WrappedMetadex03AM_Fuzz_Test is WrappedMetadex03AM_Fuzz_Test {
    /*//////////////////////////////////////////////////////////////
                              SETUP
    //////////////////////////////////////////////////////////////*/

    function setUp() public override {
        WrappedMetadex03AM_Fuzz_Test.setUp();
    }

    /*//////////////////////////////////////////////////////////////
                              TESTS
    //////////////////////////////////////////////////////////////*/

    function testFuzz_Success_transferFrom(
        uint256 reserve,
        uint128 amount,
        uint256 fee0,
        uint256 fee1,
        address recipient
    ) public {
        // Given: A position with fees that are not claimed.
        uint256 positionId;
        (positionId,,,) = stageWrappedPosition(reserve, amount, fee0, fee1);
        (fee0, fee1) = wrappedMetadex03AM.feesOf(positionId);

        // And: The recipient is not the owner and has no code.
        vm.assume(recipient != address(0));
        vm.assume(recipient != users.accountOwner);
        vm.assume(recipient.code.length == 0);

        // When: The owner transfers the position.
        vm.prank(users.accountOwner);
        wrappedMetadex03AM.transferFrom(users.accountOwner, recipient, positionId);

        // Then: The recipient owns the position.
        assertEq(wrappedMetadex03AM.ownerOf(positionId), recipient);

        // And: The earlier owner can not claim its fees.
        vm.prank(users.accountOwner);
        vm.expectRevert(WrappedAerodromeAM.NotOwner.selector);
        wrappedMetadex03AM.claimFees(positionId);

        // And: The recipient claims all of them.
        vm.prank(recipient);
        wrappedMetadex03AM.claimFees(positionId);
        assertEq(ERC20(metadex03Pool.token0()).balanceOf(recipient), fee0);
        assertEq(ERC20(metadex03Pool.token1()).balanceOf(recipient), fee1);
    }
}
