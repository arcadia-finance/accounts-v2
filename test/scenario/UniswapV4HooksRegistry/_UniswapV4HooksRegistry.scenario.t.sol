/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { Actions } from "../../../lib/v4-periphery/src/libraries/Actions.sol";
import { ERC20Mock } from "../../utils/mocks/tokens/ERC20Mock.sol";
import { ERC721 } from "../../../lib/solmate/src/tokens/ERC721.sol";
import { Fuzz_Test } from "../../fuzz/Fuzz.t.sol";
import { Scenario_Test } from "../_Scenario.t.sol";
import {
    UniswapV4HooksRegistry_Fuzz_Test
} from "../../fuzz/asset-modules/UniswapV4HooksRegistry/_UniswapV4HooksRegistry.fuzz.t.sol";

/**
 * @notice Common logic needed by all "UniswapV4HooksRegistry" scenario tests.
 */
// forge-lint: disable-next-item(unsafe-typecast)
abstract contract UniswapV4HooksRegistry_Scenario_Test is Scenario_Test, UniswapV4HooksRegistry_Fuzz_Test {
    /* ///////////////////////////////////////////////////////////////
                              SETUP
    /////////////////////////////////////////////////////////////// */

    function setUp() public virtual override(Fuzz_Test, UniswapV4HooksRegistry_Fuzz_Test) {
        UniswapV4HooksRegistry_Fuzz_Test.setUp();

        deployMarginAccount();
    }

    /*////////////////////////////////////////////////////////////////
                        HELPER FUNCTIONS
    ////////////////////////////////////////////////////////////////*/

    function mintAsset(uint256[SEED_LENGTH] memory seed) internal override {
        token0 = new ERC20Mock("Token 0", "TOK0", 18);
        token1 = new ERC20Mock("Token 1", "TOK1", 18);
        (token0, token1) = address(token0) < address(token1) ? (token0, token1) : (token1, token0);
        (uint256 priceToken0, uint256 priceToken1) = givenValidPrices(seed[0], seed[1]);

        (assetId,,,) =
            givenValidPosition(seed[4], int24(uint24(seed[2])), int24(uint24(seed[3])), priceToken0, priceToken1, 0);
        vm.prank(users.liquidityProvider);
        ERC721(address(positionManagerV4)).transferFrom(users.liquidityProvider, users.accountOwner, assetId);
        (asset, assetAmount) = (address(positionManagerV4), 1);
    }

    function allowAsset(uint256[SEED_LENGTH] memory seed) internal override {
        (uint256 priceToken0, uint256 priceToken1) = givenValidPrices(seed[0], seed[1]);
        (uint256 amount0, uint256 amount1) = getPrincipalAmountsV4(assetId);

        (uint112 initialExposure, uint112 maxExposure) =
            givenValidExposures(amount0, uint112(seed[5]), uint112(seed[6]), priceToken0, type(uint256).max);
        addAssetToArcadia(address(token0), int256(priceToken0), initialExposure, maxExposure);
        (initialExposure, maxExposure) =
            givenValidExposures(amount1, uint112(seed[7]), uint112(seed[8]), priceToken1, type(uint256).max);
        addAssetToArcadia(address(token1), int256(priceToken1), initialExposure, maxExposure);

        (uint256 usdExposureProtocol,,) = uniswapV4AM.getValue(address(creditorUsd), asset, assetId, assetAmount);
        vm.assume(usdExposureProtocol < type(uint112).max);
        vm.prank(users.riskManager);
        v4HooksRegistry.setRiskParametersOfDerivedAM(
            address(creditorUsd),
            address(uniswapV4AM),
            uint112(bound(seed[9], usdExposureProtocol + 1, type(uint112).max)),
            100
        );
    }

    function approveAsset() internal override {
        vm.prank(users.accountOwner);
        ERC721(address(positionManagerV4)).approve(address(marginAccount), assetId);
    }

    function disposeAsset(address holder) internal override {
        Plan memory plan = addAction(initPlan(), Actions.BURN_POSITION, abi.encode(assetId, 0, 0, ""));

        vm.prank(holder);
        positionManagerV4.modifyLiquidities(
            finalizeModifyLiquidityWithTake(plan, randomPoolKey, holder), block.timestamp
        );
    }

    function balanceOf(address holder) internal view override returns (uint256 balance) {
        balance = ERC721(address(positionManagerV4)).ownerOf(assetId) == holder ? 1 : 0;
    }
}
