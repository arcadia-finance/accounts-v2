/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { ERC20Mock } from "../../utils/mocks/tokens/ERC20Mock.sol";
import { FixedPointMathLib } from "../../../lib/solmate/src/utils/FixedPointMathLib.sol";
import { Fuzz_Test } from "../../fuzz/Fuzz.t.sol";
import { Metadex03PoolAM_Fuzz_Test } from "../../fuzz/asset-modules/Metadex03PoolAM/_Metadex03PoolAM.fuzz.t.sol";
import { Scenario_Test } from "../_Scenario.t.sol";

/**
 * @notice Common logic needed by all "Metadex03PoolAM" scenario tests.
 */
// forge-lint: disable-next-item(unsafe-typecast)
abstract contract Metadex03PoolAM_Scenario_Test is Scenario_Test, Metadex03PoolAM_Fuzz_Test {
    /* ///////////////////////////////////////////////////////////////
                              SETUP
    /////////////////////////////////////////////////////////////// */

    function setUp() public virtual override(Fuzz_Test, Metadex03PoolAM_Fuzz_Test) {
        Metadex03PoolAM_Fuzz_Test.setUp();

        deployMarginAccount();
    }

    /*////////////////////////////////////////////////////////////////
                        HELPER FUNCTIONS
    ////////////////////////////////////////////////////////////////*/

    function mintAsset(uint256[SEED_LENGTH] memory seed) internal override {
        (address token0, address token1) =
            (address(new ERC20Mock("Token 0", "TOK0", 18)), address(new ERC20Mock("Token 1", "TOK1", 18)));
        bool stable = seed[0] % 2 == 1;
        metadex03Pool = createPoolMetadex03(token0, token1, stable);

        uint256 reserve0;
        uint256 reserve1;
        if (stable) {
            reserve0 = bound(seed[1], 1, FixedPointMathLib.sqrt(FixedPointMathLib.sqrt(type(uint256).max / 2)) * 1e9);
            reserve1 = reserve0;
            vm.assume(2 * (reserve0 * reserve0 / 1e18) * (reserve0 * reserve0 / 1e18) / 1e18 > MINIMUM_K);
        } else {
            reserve0 = bound(seed[1], 1, type(uint112).max - 1);
            reserve1 = bound(seed[2], 1, type(uint112).max - 1);
        }
        vm.assume(FixedPointMathLib.sqrt(reserve0 * reserve1) >= 2 * MINIMUM_LIQUIDITY);
        assetAmount = addLiquidityMetadex03(metadex03Pool, reserve0, reserve1, users.accountOwner);
        (asset, assetId) = (address(metadex03Pool), 0);
    }

    function allowAsset(uint256[SEED_LENGTH] memory seed) internal override {
        (address token0, address token1) = metadex03Pool.tokens();
        (uint256 reserve0, uint256 reserve1,) = metadex03Pool.getReserves();
        uint256 price0 = bound(seed[3], 1, uint256(type(uint112).max) * 1e18 / reserve0 / 2);
        uint256 price1 = reserve0 * price0 / reserve1;
        vm.assume(price1 > 0);
        addAssetToArcadia(token0, int256(price0));
        addAssetToArcadia(token1, int256(price1));
        vm.prank(users.owner);
        metadex03PoolAM.addAsset(asset);

        bytes32 assetKey = metadex03PoolAM.getKeyFromAsset(asset, assetId);
        (uint256[] memory underlyingAmounts,) = metadex03PoolAM.getUnderlyingAssetsAmounts(
            address(creditorUsd), assetKey, assetAmount, metadex03PoolAM.getUnderlyingAssets(assetKey)
        );
        vm.assume(underlyingAmounts[0] < type(uint112).max && underlyingAmounts[1] < type(uint112).max);
        uint112 maxExposure = uint112(bound(seed[5], underlyingAmounts[0] + 1, type(uint112).max));
        erc20AM.setExposure(
            address(creditorUsd),
            token0,
            uint112(bound(seed[6], 0, maxExposure - underlyingAmounts[0] - 1)),
            maxExposure
        );
        maxExposure = uint112(bound(seed[7], underlyingAmounts[1] + 1, type(uint112).max));
        erc20AM.setExposure(
            address(creditorUsd),
            token1,
            uint112(bound(seed[8], 0, maxExposure - underlyingAmounts[1] - 1)),
            maxExposure
        );

        (uint256 usdExposureProtocol,,) = metadex03PoolAM.getValue(address(creditorUsd), asset, assetId, assetAmount);
        vm.assume(usdExposureProtocol < type(uint112).max);
        vm.prank(users.riskManager);
        registry.setRiskParametersOfDerivedAM(
            address(creditorUsd),
            address(metadex03PoolAM),
            uint112(bound(seed[9], usdExposureProtocol + 1, type(uint112).max)),
            100
        );
    }

    function approveAsset() internal override {
        vm.prank(users.accountOwner);
        metadex03Pool.approve(address(marginAccount), assetAmount);
    }

    function disposeAsset(address holder) internal override {
        uint256 balance = metadex03Pool.balanceOf(holder);

        vm.prank(holder);
        metadex03Pool.transfer(users.tokenCreator, balance);
    }

    function balanceOf(address holder) internal view override returns (uint256 balance) {
        balance = metadex03Pool.balanceOf(holder);
    }
}
