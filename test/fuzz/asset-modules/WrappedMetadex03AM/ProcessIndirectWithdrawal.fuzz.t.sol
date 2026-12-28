/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { WrappedMetadex03AM_Fuzz_Test } from "./_WrappedMetadex03AM.fuzz.t.sol";

/**
 * @notice Fuzz tests for the function "processIndirectWithdrawal" of contract "WrappedMetadex03AM".
 */
// forge-lint: disable-next-item(unsafe-typecast)
contract ProcessIndirectWithdrawal_WrappedMetadex03AM_Fuzz_Test is WrappedMetadex03AM_Fuzz_Test {
    /* ///////////////////////////////////////////////////////////////
                              SETUP
    /////////////////////////////////////////////////////////////// */

    function setUp() public virtual override {
        WrappedMetadex03AM_Fuzz_Test.setUp();
    }

    /* ///////////////////////////////////////////////////////////////
                              TESTS
    /////////////////////////////////////////////////////////////// */

    function testFuzz_Success_processIndirectWithdrawal(
        uint256 reserve,
        uint128 amount,
        uint256 fee0,
        uint256 fee1,
        RiskFactors memory riskFactors
    ) public {
        // Given: A position in a balanced pool that accrued fees.
        uint256 positionId;
        (positionId,,,) = stageWrappedPosition(reserve, amount, fee0, fee1);
        stageRiskFactors(metadex03Pool, riskFactors);

        // And: The position is deposited.
        vm.prank(address(registry));
        wrappedMetadex03AM.processDirectDeposit(address(creditorUsd), address(wrappedMetadex03AM), positionId, 1);

        // When: The position is withdrawn as underlying asset of an upper asset.
        vm.prank(address(registry));
        uint256 usdExposureUpperAssetToAsset = wrappedMetadex03AM.processIndirectWithdrawal(
            address(creditorUsd), address(wrappedMetadex03AM), positionId, 0, -1
        );

        // Then: No exposure to the pool is left.
        (uint112 exposurePool, uint112 usdExposurePool) = metadex03PoolAM.lastExposuresAsset(
            address(creditorUsd), bytes32(abi.encodePacked(uint96(0), address(metadex03Pool)))
        );
        assertEq(exposurePool, 0);
        assertEq(usdExposurePool, 0);

        // And: No exposure to either token is left.
        (uint112 exposureToken0,,,) =
            erc20AM.riskParams(address(creditorUsd), bytes32(abi.encodePacked(uint96(0), metadex03Pool.token0())));
        (uint112 exposureToken1,,,) =
            erc20AM.riskParams(address(creditorUsd), bytes32(abi.encodePacked(uint96(0), metadex03Pool.token1())));
        assertEq(exposureToken0, 0);
        assertEq(exposureToken1, 0);

        // And: No usd exposure of the position is left.
        (uint112 exposureAsset, uint112 usdExposureAsset) = wrappedMetadex03AM.lastExposuresAsset(
            address(creditorUsd), bytes32(abi.encodePacked(uint96(positionId), address(wrappedMetadex03AM)))
        );
        assertEq(exposureAsset, 0);
        assertEq(usdExposureAsset, 0);
        (uint112 usdExposureProtocol,,) = wrappedMetadex03AM.riskParams(address(creditorUsd));
        assertEq(usdExposureProtocol, 0);
        assertEq(usdExposureUpperAssetToAsset, 0);
    }
}
