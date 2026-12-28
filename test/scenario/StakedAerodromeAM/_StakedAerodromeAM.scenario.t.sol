/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { AerodromePoolAMExtension } from "../../utils/extensions/AerodromePoolAMExtension.sol";
import { ERC20Mock } from "../../utils/mocks/tokens/ERC20Mock.sol";
import { FixedPointMathLib } from "../../../lib/solmate/src/utils/FixedPointMathLib.sol";
import { Fuzz_Test } from "../../fuzz/Fuzz.t.sol";
import { Scenario_Test } from "../_Scenario.t.sol";
import { StakedAerodromeAM_Fuzz_Test } from "../../fuzz/asset-modules/StakedAerodromeAM/_StakedAerodromeAM.fuzz.t.sol";

/**
 * @notice Common logic needed by all "StakedAerodromeAM" scenario tests.
 */
// forge-lint: disable-next-item(unsafe-typecast)
abstract contract StakedAerodromeAM_Scenario_Test is Scenario_Test, StakedAerodromeAM_Fuzz_Test {
    /* ///////////////////////////////////////////////////////////////
                            TEST CONTRACTS
    /////////////////////////////////////////////////////////////// */

    AerodromePoolAMExtension internal aerodromePoolAMExtension;

    /* ///////////////////////////////////////////////////////////////
                              SETUP
    /////////////////////////////////////////////////////////////// */

    function setUp() public virtual override(Fuzz_Test, StakedAerodromeAM_Fuzz_Test) {
        StakedAerodromeAM_Fuzz_Test.setUp();

        vm.startPrank(users.owner);
        aerodromePoolAMExtension =
            new AerodromePoolAMExtension(users.owner, address(registry), address(aeroPoolFactory));
        registry.addAssetModule(address(aerodromePoolAMExtension));
        vm.stopPrank();
        aerodromePoolAM = aerodromePoolAMExtension;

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
        vm.assume(FixedPointMathLib.sqrt(reserve0 * reserve1) > MINIMUM_LIQUIDITY);
        uint256 price0 = bound(seed[2], 1, uint256(type(uint112).max) * 1e18 / reserve0 / 2);
        uint256 price1 = reserve0 * price0 / reserve1;
        vm.assume(price1 > 0);
        addAssetToArcadia(token0, int256(price0));
        addAssetToArcadia(token1, int256(price1));

        aeroPool = createPoolAerodrome(token0, token1, false);
        vm.prank(users.owner);
        aerodromePoolAM.addAsset(address(aeroPool));
        aeroGauge = createGaugeAerodrome(aeroPool, AERO);
        stakedAerodromeAM.addAsset(address(aeroGauge));

        uint256 liquidity = addLiquidityAerodrome(aeroPool, reserve0, reserve1, users.accountOwner);
        vm.startPrank(users.accountOwner);
        aeroPool.approve(address(stakedAerodromeAM), liquidity);
        assetId = stakedAerodromeAM.mint(address(aeroPool), uint128(liquidity));
        vm.stopPrank();
        (asset, assetAmount) = (address(stakedAerodromeAM), 1);
    }

    function allowAsset(uint256[SEED_LENGTH] memory seed) internal override {
        bytes32 poolKey = aerodromePoolAMExtension.getKeyFromAsset(address(aeroPool), 0);
        (uint256[] memory trustedReserves,) = aerodromePoolAMExtension.getUnderlyingAssetsAmounts(
            address(creditorUsd), poolKey, aeroPool.totalSupply(), aerodromePoolAMExtension.getUnderlyingAssets(poolKey)
        );
        vm.assume(trustedReserves[0] < type(uint112).max && trustedReserves[1] < type(uint112).max);

        (uint256 usdExposurePool,,) =
            aerodromePoolAM.getValue(address(creditorUsd), address(aeroPool), 0, aeroPool.totalSupply());
        vm.assume(usdExposurePool < type(uint112).max);

        vm.startPrank(users.riskManager);
        registry.setRiskParametersOfDerivedAM(
            address(creditorUsd),
            address(aerodromePoolAM),
            uint112(bound(seed[4], usdExposurePool + 1, type(uint112).max)),
            100
        );
        registry.setRiskParametersOfDerivedAM(
            address(creditorUsd),
            address(stakedAerodromeAM),
            uint112(bound(seed[5], usdExposurePool + 1, type(uint112).max)),
            100
        );
        vm.stopPrank();
    }

    function approveAsset() internal override {
        vm.prank(users.accountOwner);
        stakedAerodromeAM.approve(address(marginAccount), assetId);
    }

    function disposeAsset(address holder) internal override {
        vm.prank(holder);
        stakedAerodromeAM.burn(assetId);
    }

    function balanceOf(address holder) internal view override returns (uint256 balance) {
        balance = stakedAerodromeAM.ownerOf(assetId) == holder ? 1 : 0;
    }
}
