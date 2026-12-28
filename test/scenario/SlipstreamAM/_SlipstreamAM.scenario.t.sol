/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { ERC20Mock } from "../../utils/mocks/tokens/ERC20Mock.sol";
import { Fuzz_Test } from "../../fuzz/Fuzz.t.sol";
import { ICLPoolExtension } from "../../utils/fixtures/slipstream/extensions/interfaces/ICLPoolExtension.sol";
import {
    INonfungiblePositionManagerExtension
} from "../../utils/fixtures/slipstream/extensions/interfaces/INonfungiblePositionManagerExtension.sol";
import { Scenario_Test } from "../_Scenario.t.sol";
import { SlipstreamAM_Fuzz_Test } from "../../fuzz/asset-modules/SlipstreamAM/_SlipstreamAM.fuzz.t.sol";

/**
 * @notice Common logic needed by all "SlipstreamAM" scenario tests.
 */
// forge-lint: disable-next-item(unsafe-typecast)
abstract contract SlipstreamAM_Scenario_Test is Scenario_Test, SlipstreamAM_Fuzz_Test {
    /* ///////////////////////////////////////////////////////////////
                              SETUP
    /////////////////////////////////////////////////////////////// */

    function setUp() public virtual override(Fuzz_Test, SlipstreamAM_Fuzz_Test) {
        SlipstreamAM_Fuzz_Test.setUp();

        deploySlipstreamAM(address(slipstreamPositionManager));
        deployMarginAccount();
    }

    /*////////////////////////////////////////////////////////////////
                        HELPER FUNCTIONS
    ////////////////////////////////////////////////////////////////*/

    function mintAsset(uint256[SEED_LENGTH] memory seed) internal override {
        (address token0, address token1) =
            (address(new ERC20Mock("Token 0", "TOK0", 18)), address(new ERC20Mock("Token 1", "TOK1", 18)));
        (token0, token1) = token0 < token1 ? (token0, token1) : (token1, token0);
        (uint256 priceToken0, uint256 priceToken1) = givenValidPrices(seed[0], seed[1]);
        uint160 sqrtPriceX96 = uint160(calculateAndValidateRangeTickCurrent(priceToken0, priceToken1));
        ICLPoolExtension pool = createPoolCL(token0, token1, 1, sqrtPriceX96, 300);

        (int24 tickLower, int24 tickUpper) = givenValidTicks(int24(uint24(seed[2])), int24(uint24(seed[3])));
        uint128 liquidity = uint128(bound(seed[4], 1, pool.maxLiquidityPerTick()));
        (assetId,,) = addLiquidityCL(pool, liquidity, users.accountOwner, tickLower, tickUpper, false);
        (asset, assetAmount) = (address(slipstreamPositionManager), 1);
    }

    function allowAsset(uint256[SEED_LENGTH] memory seed) internal override {
        (,, address token0, address token1,,,,,,,,) = slipstreamPositionManager.positions(assetId);
        (uint256 priceToken0, uint256 priceToken1) = givenValidPrices(seed[0], seed[1]);
        (uint256 amount0, uint256 amount1) = getPrincipalAmountsCL(assetId);

        (uint112 initialExposure, uint112 maxExposure) =
            givenValidExposures(amount0, uint112(seed[5]), uint112(seed[6]), priceToken0, type(uint256).max);
        addAssetToArcadia(token0, int256(priceToken0), initialExposure, maxExposure);
        (initialExposure, maxExposure) =
            givenValidExposures(amount1, uint112(seed[7]), uint112(seed[8]), priceToken1, type(uint256).max);
        addAssetToArcadia(token1, int256(priceToken1), initialExposure, maxExposure);

        (uint256 usdExposureProtocol,,) = slipstreamAM.getValue(address(creditorUsd), asset, assetId, assetAmount);
        vm.assume(usdExposureProtocol < type(uint112).max);
        vm.prank(users.riskManager);
        registry.setRiskParametersOfDerivedAM(
            address(creditorUsd),
            address(slipstreamAM),
            uint112(bound(seed[9], usdExposureProtocol + 1, type(uint112).max)),
            100
        );
    }

    function approveAsset() internal override {
        vm.prank(users.accountOwner);
        slipstreamPositionManager.approve(address(marginAccount), assetId);
    }

    function disposeAsset(address holder) internal override {
        (,,,,,,, uint128 liquidity,,,,) = slipstreamPositionManager.positions(assetId);

        vm.startPrank(holder);
        slipstreamPositionManager.decreaseLiquidity(
            INonfungiblePositionManagerExtension.DecreaseLiquidityParams({
                tokenId: assetId, liquidity: liquidity, amount0Min: 0, amount1Min: 0, deadline: type(uint256).max
            })
        );
        slipstreamPositionManager.collect(
            INonfungiblePositionManagerExtension.CollectParams({
                tokenId: assetId, recipient: holder, amount0Max: type(uint128).max, amount1Max: type(uint128).max
            })
        );
        slipstreamPositionManager.burn(assetId);
        vm.stopPrank();
    }

    function balanceOf(address holder) internal view override returns (uint256 balance) {
        balance = slipstreamPositionManager.ownerOf(assetId) == holder ? 1 : 0;
    }
}
