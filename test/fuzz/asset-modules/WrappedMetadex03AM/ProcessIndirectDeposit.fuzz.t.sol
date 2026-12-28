/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { FixedPointMathLib } from "../../../../lib/solmate/src/utils/FixedPointMathLib.sol";
import { WrappedMetadex03AM_Fuzz_Test } from "./_WrappedMetadex03AM.fuzz.t.sol";

/**
 * @notice Fuzz tests for the function "processIndirectDeposit" of contract "WrappedMetadex03AM".
 */
// forge-lint: disable-next-item(unsafe-typecast)
contract ProcessIndirectDeposit_WrappedMetadex03AM_Fuzz_Test is WrappedMetadex03AM_Fuzz_Test {
    using FixedPointMathLib for uint256;

    /* ///////////////////////////////////////////////////////////////
                              SETUP
    /////////////////////////////////////////////////////////////// */

    function setUp() public virtual override {
        WrappedMetadex03AM_Fuzz_Test.setUp();
    }

    /* ///////////////////////////////////////////////////////////////
                              TESTS
    /////////////////////////////////////////////////////////////// */

    function testFuzz_Success_processIndirectDeposit(
        uint256 reserve,
        uint128 amount,
        uint256 fee0,
        uint256 fee1,
        RiskFactors memory riskFactors
    ) public {
        // Given: A position in a balanced pool that accrued fees.
        uint256 positionId;
        (positionId, amount, fee0, fee1) = stageWrappedPosition(reserve, amount, fee0, fee1);
        stageRiskFactors(metadex03Pool, riskFactors);

        // When: The position is deposited as underlying asset of an upper asset.
        vm.prank(address(registry));
        (uint256 recursiveCalls, uint256 usdExposureUpperAssetToAsset) = wrappedMetadex03AM.processIndirectDeposit(
            address(creditorUsd), address(wrappedMetadex03AM), positionId, 1, 1
        );

        // Then: The position, the pool with its two tokens and the two fee tokens are processed.
        assertEq(recursiveCalls, 6);

        // And: The exposure to the pool is the wrapped amount.
        {
            (uint112 exposurePool, uint112 usdExposurePool) = metadex03PoolAM.lastExposuresAsset(
                address(creditorUsd), bytes32(abi.encodePacked(uint96(0), address(metadex03Pool)))
            );
            assertEq(exposurePool, amount);
            assertEq(usdExposurePool, 2 * uint256(amount));
        }

        // And: The exposure to each token is its share in the pool and the fees owed.
        uint256 feeOwed0 = fee0.mulDivDown(1e18, amount).mulDivDown(amount, 1e18);
        uint256 feeOwed1 = fee1.mulDivDown(1e18, amount).mulDivDown(amount, 1e18);
        {
            (uint112 exposureToken0,,,) =
                erc20AM.riskParams(address(creditorUsd), bytes32(abi.encodePacked(uint96(0), metadex03Pool.token0())));
            (uint112 exposureToken1,,,) =
                erc20AM.riskParams(address(creditorUsd), bytes32(abi.encodePacked(uint96(0), metadex03Pool.token1())));
            assertEq(exposureToken0, amount + feeOwed0);
            assertEq(exposureToken1, amount + feeOwed1);
        }

        // And: The usd exposure of the position is that of the pool tokens and both fees.
        (uint112 exposureAsset, uint112 usdExposureAsset) = wrappedMetadex03AM.lastExposuresAsset(
            address(creditorUsd), bytes32(abi.encodePacked(uint96(positionId), address(wrappedMetadex03AM)))
        );
        assertEq(exposureAsset, 1);
        assertEq(usdExposureAsset, 2 * uint256(amount) + feeOwed0 + feeOwed1);
        (uint112 usdExposureProtocol,,) = wrappedMetadex03AM.riskParams(address(creditorUsd));
        assertEq(usdExposureProtocol, 2 * uint256(amount) + feeOwed0 + feeOwed1);
        assertEq(usdExposureUpperAssetToAsset, 2 * uint256(amount) + feeOwed0 + feeOwed1);
    }
}
