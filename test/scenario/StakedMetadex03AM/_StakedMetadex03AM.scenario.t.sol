/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { ERC20Mock } from "../../utils/mocks/tokens/ERC20Mock.sol";
import { FixedPointMathLib } from "../../../lib/solmate/src/utils/FixedPointMathLib.sol";
import { Fuzz_Test } from "../../fuzz/Fuzz.t.sol";
import { Metadex03PoolAMExtension } from "../../utils/extensions/Metadex03PoolAMExtension.sol";
import { Scenario_Test } from "../_Scenario.t.sol";
import { StakedMetadex03AM_Fuzz_Test } from "../../fuzz/asset-modules/StakedMetadex03AM/_StakedMetadex03AM.fuzz.t.sol";

/**
 * @notice Common logic needed by all "StakedMetadex03AM" scenario tests.
 */
// forge-lint: disable-next-item(unsafe-typecast)
abstract contract StakedMetadex03AM_Scenario_Test is Scenario_Test, StakedMetadex03AM_Fuzz_Test {
    /* ///////////////////////////////////////////////////////////////
                            TEST CONTRACTS
    /////////////////////////////////////////////////////////////// */

    Metadex03PoolAMExtension internal metadex03PoolAMExtension;

    /* ///////////////////////////////////////////////////////////////
                              SETUP
    /////////////////////////////////////////////////////////////// */

    function setUp() public virtual override(Fuzz_Test, StakedMetadex03AM_Fuzz_Test) {
        StakedMetadex03AM_Fuzz_Test.setUp();

        vm.startPrank(users.owner);
        metadex03PoolAMExtension = new Metadex03PoolAMExtension(
            users.owner, address(registry), address(stablePoolFactory), address(volatilePoolFactory)
        );
        registry.addAssetModule(address(metadex03PoolAMExtension));
        vm.stopPrank();
        metadex03PoolAM = metadex03PoolAMExtension;

        deployMarginAccount();
    }

    /*////////////////////////////////////////////////////////////////
                        HELPER FUNCTIONS
    ////////////////////////////////////////////////////////////////*/

    function mintAsset(uint256[SEED_LENGTH] memory seed) internal override {
        (address token0, address token1) =
            (address(new ERC20Mock("Token 0", "TOK0", 18)), address(new ERC20Mock("Token 1", "TOK1", 18)));
        (token0, token1) = token0 < token1 ? (token0, token1) : (token1, token0);
        uint256 reserve0 = bound(seed[0], 1, type(uint112).max - 1);
        uint256 reserve1 = bound(seed[1], 1, type(uint112).max - 1);
        vm.assume(FixedPointMathLib.sqrt(reserve0 * reserve1) >= 2 * MINIMUM_LIQUIDITY);
        uint256 price0 = bound(seed[2], 1, uint256(type(uint112).max) * 1e18 / reserve0 / 2);
        uint256 price1 = reserve0 * price0 / reserve1;
        vm.assume(price1 > 0);
        addAssetToArcadia(token0, int256(price0));
        addAssetToArcadia(token1, int256(price1));

        metadex03Pool = createPoolMetadex03(token0, token1, false);
        vm.prank(users.owner);
        metadex03PoolAM.addAsset(address(metadex03Pool));
        metadex03Gauge = createGaugeMetadex03(address(metadex03Pool));
        stakedMetadex03AM.addAsset(address(metadex03Gauge));

        uint256 liquidity = addLiquidityMetadex03(metadex03Pool, reserve0, reserve1, users.accountOwner);
        vm.startPrank(users.accountOwner);
        metadex03Pool.approve(address(stakedMetadex03AM), liquidity);
        assetId = stakedMetadex03AM.mint(address(metadex03Pool), uint128(liquidity));
        vm.stopPrank();
        (asset, assetAmount) = (address(stakedMetadex03AM), 1);
    }

    function allowAsset(uint256[SEED_LENGTH] memory seed) internal override {
        bytes32 poolKey = metadex03PoolAMExtension.getKeyFromAsset(address(metadex03Pool), 0);
        (uint256[] memory trustedReserves,) = metadex03PoolAMExtension.getUnderlyingAssetsAmounts(
            address(creditorUsd),
            poolKey,
            metadex03Pool.totalSupply(),
            metadex03PoolAMExtension.getUnderlyingAssets(poolKey)
        );
        vm.assume(trustedReserves[0] < type(uint112).max && trustedReserves[1] < type(uint112).max);

        (uint256 usdExposurePool,,) =
            metadex03PoolAM.getValue(address(creditorUsd), address(metadex03Pool), 0, metadex03Pool.totalSupply());
        vm.assume(usdExposurePool < type(uint112).max);

        vm.startPrank(users.riskManager);
        registry.setRiskParametersOfDerivedAM(
            address(creditorUsd),
            address(metadex03PoolAM),
            uint112(bound(seed[4], usdExposurePool + 1, type(uint112).max)),
            100
        );
        registry.setRiskParametersOfDerivedAM(
            address(creditorUsd),
            address(stakedMetadex03AM),
            uint112(bound(seed[5], usdExposurePool + 1, type(uint112).max)),
            100
        );
        vm.stopPrank();
    }

    function approveAsset() internal override {
        vm.prank(users.accountOwner);
        stakedMetadex03AM.approve(address(marginAccount), assetId);
    }

    function disposeAsset(address holder) internal override {
        vm.prank(holder);
        stakedMetadex03AM.burn(assetId);
    }

    function balanceOf(address holder) internal view override returns (uint256 balance) {
        balance = stakedMetadex03AM.ownerOf(assetId) == holder ? 1 : 0;
    }
}
