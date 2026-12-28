/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { Metadex03PoolAM_Fuzz_Test, FixedPointMathLib } from "./_Metadex03PoolAM.fuzz.t.sol";

/**
 * @notice Fuzz tests for the function "processIndirectDeposit" of contract "Metadex03PoolAM".
 */
// forge-lint: disable-next-item(unsafe-typecast)
contract ProcessIndirectDeposit_Metadex03PoolAM_Fuzz_Test is Metadex03PoolAM_Fuzz_Test {
    using FixedPointMathLib for uint256;

    /* ///////////////////////////////////////////////////////////////
                              SETUP
    /////////////////////////////////////////////////////////////// */

    function setUp() public virtual override {
        Metadex03PoolAM_Fuzz_Test.setUp();
    }

    /* ///////////////////////////////////////////////////////////////
                              TESTS
    /////////////////////////////////////////////////////////////// */

    function testFuzz_Success_processIndirectDeposit(TestVariables memory testVars, uint256 exposureUpperAssetToAsset)
        public
    {
        // Given: A volatile pool, both reserves have the same usd value.
        testVars = stageBalancedVolatilePool(testVars);

        // And: The upper asset holds a part of the exposure.
        exposureUpperAssetToAsset = bound(exposureUpperAssetToAsset, 0, testVars.assetAmount);

        // When: The pool tokens are deposited as underlying asset of the upper asset.
        vm.prank(address(registry));
        (uint256 recursiveCalls, uint256 usdExposureUpperAssetToAsset) = metadex03PoolAM.processIndirectDeposit(
            address(creditorUsd), address(metadex03Pool), 0, exposureUpperAssetToAsset, int256(testVars.assetAmount)
        );

        // Then: The pool and both tokens are processed.
        assertEq(recursiveCalls, 3);

        // And: The exposure to each token is the share of its reserve.
        uint256 totalSupply = metadex03Pool.totalSupply();
        uint256 exposureToken0 = testVars.reserve0.mulDivDown(testVars.assetAmount, totalSupply);
        uint256 exposureToken1 = testVars.reserve1.mulDivDown(testVars.assetAmount, totalSupply);
        (uint112 exposureLast,,,) =
            erc20AM.riskParams(address(creditorUsd), bytes32(abi.encodePacked(uint96(0), testVars.token0)));
        assertEq(exposureLast, exposureToken0);
        (exposureLast,,,) =
            erc20AM.riskParams(address(creditorUsd), bytes32(abi.encodePacked(uint96(0), testVars.token1)));
        assertEq(exposureLast, exposureToken1);

        // And: The usd exposure of the pool and of the asset module is the value of both.
        uint256 usdExposure = exposureToken0.mulDivDown(testVars.priceToken0, 10 ** testVars.decimals0)
            + exposureToken1.mulDivDown(testVars.priceToken1, 10 ** testVars.decimals1);
        (uint112 exposureAsset, uint112 usdExposureAsset) = metadex03PoolAM.lastExposuresAsset(
            address(creditorUsd), bytes32(abi.encodePacked(uint96(0), address(metadex03Pool)))
        );
        assertEq(exposureAsset, testVars.assetAmount);
        assertEq(usdExposureAsset, usdExposure);
        (uint112 usdExposureProtocol,,) = metadex03PoolAM.riskParams(address(creditorUsd));
        assertEq(usdExposureProtocol, usdExposure);

        // And: The usd exposure of the upper asset is its share of the usd exposure of the pool.
        assertEq(
            usdExposureUpperAssetToAsset,
            testVars.assetAmount == 0 ? 0 : usdExposure.mulDivDown(exposureUpperAssetToAsset, testVars.assetAmount)
        );
    }
}
