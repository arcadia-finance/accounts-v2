/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { LibClone } from "../../../../lib/solady/src/utils/LibClone.sol";
import { StakedMetadex03AM_Fuzz_Test } from "./_StakedMetadex03AM.fuzz.t.sol";

/**
 * @notice Fuzz tests for the function "getStaker" of contract "StakedMetadex03AM".
 */
// forge-lint: disable-next-item(unsafe-typecast)
contract GetStaker_StakedMetadex03AM_Fuzz_Test is StakedMetadex03AM_Fuzz_Test {
    /* ///////////////////////////////////////////////////////////////
                              SETUP
    /////////////////////////////////////////////////////////////// */

    function setUp() public virtual override {
        StakedMetadex03AM_Fuzz_Test.setUp();
    }

    /* ///////////////////////////////////////////////////////////////
                              TESTS
    /////////////////////////////////////////////////////////////// */

    function testFuzz_Success_getStaker_NotMinted(uint256 positionId) public view {
        // Given: A position that was never minted.

        // When: Calling getStaker().
        address staker = stakedMetadex03AM.getStaker(positionId);

        // Then: It returns the create2 address of the clone of the position, not yet deployed.
        assertEq(
            staker,
            vm.computeCreate2Address(
                bytes32(positionId), LibClone.initCodeHash(stakedMetadex03AM.STAKER()), address(stakedMetadex03AM)
            )
        );
        assertEq(staker.code.length, 0);
    }

    function testFuzz_Success_getStaker_Minted(uint128 amount, uint256 lastPositionId) public {
        // Given: A position is minted.
        lastPositionId = bound(lastPositionId, 0, type(uint96).max - 1);
        stakedMetadex03AM.setLastPositionId(lastPositionId);
        amount = uint128(bound(amount, 1, type(uint128).max));
        _addGauge();
        uint256 positionId = _mintPosition(users.accountOwner, amount);

        // When: Calling getStaker().
        address staker = stakedMetadex03AM.getStaker(positionId);

        // Then: It returns the deployed clone, which holds the stake in the gauge.
        assertEq(staker.codehash, LibClone.clone(stakedMetadex03AM.STAKER()).codehash);
        assertEq(metadex03Gauge.balanceOf(staker), amount);
        assertEq(metadex03Gauge.totalSupply(), amount);
    }
}
