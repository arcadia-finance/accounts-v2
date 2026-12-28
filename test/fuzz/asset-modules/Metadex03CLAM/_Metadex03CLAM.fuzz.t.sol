/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { AssetValuationLib } from "../../../../src/libraries/AssetValuationLib.sol";
import { ERC20Mock } from "../../../utils/mocks/tokens/ERC20Mock.sol";
import { FixedPointMathLib } from "../../../../lib/solmate/src/utils/FixedPointMathLib.sol";
import { Fuzz_Test } from "../../Fuzz.t.sol";
import { ICLPoolExtension } from "../../../utils/fixtures/slipstream/extensions/interfaces/ICLPoolExtension.sol";
import {
    INonfungiblePositionManagerExtension
} from "../../../utils/fixtures/slipstream/extensions/interfaces/INonfungiblePositionManagerExtension.sol";
import { LiquidityAmounts } from "../../../../src/asset-modules/UniswapV3/libraries/LiquidityAmounts.sol";
import { Metadex03CLAMExtension } from "../../../utils/extensions/Metadex03CLAMExtension.sol";
import { Metadex03CLFixture } from "../../../utils/fixtures/metadex03/Metadex03CL.f.sol";
import { NonfungiblePositionManagerMock } from "../../../utils/mocks/Slipstream/NonfungiblePositionManager.sol";
import { StdStorage, stdStorage } from "../../../../lib/forge-std/src/Test.sol";
import { TickMath } from "../../../../src/asset-modules/UniswapV3/libraries/TickMath.sol";

/**
 * @notice Common logic needed by all "Metadex03CLAM" fuzz tests.
 */
// forge-lint: disable-next-item(unsafe-typecast)
abstract contract Metadex03CLAM_Fuzz_Test is Fuzz_Test, Metadex03CLFixture {
    using stdStorage for StdStorage;
    /* ///////////////////////////////////////////////////////////////
                              CONSTANTS
    /////////////////////////////////////////////////////////////// */

    uint256 internal constant INT256_MAX = 2 ** 255 - 1;

    /* ///////////////////////////////////////////////////////////////
                              VARIABLES
    /////////////////////////////////////////////////////////////// */

    // forge-lint: disable-next-line(mixed-case-variable)
    Metadex03CLAMExtension internal metadex03CLAM;
    ICLPoolExtension internal poolStable1Stable2;
    NonfungiblePositionManagerMock internal nonfungiblePositionManagerMock;

    struct TestVariables {
        uint256 decimals0;
        uint256 decimals1;
        int24 tickCurrent;
        int24 tickLower;
        int24 tickUpper;
        uint64 priceToken0;
        uint64 priceToken1;
        uint128 liquidity;
    }

    struct ProcessInputs {
        int24 tickCurrent;
        int24 tickLower;
        int24 tickUpper;
        uint16 riskFactor;
        uint112 initialExposure0;
        uint112 initialExposure1;
        uint112 maxExposure0;
        uint112 maxExposure1;
        uint112 maxUsdExposureProtocol;
        uint128 liquidity;
        uint128 liquidityIncrease;
        uint256 exposureUpperAssetToAsset;
        uint256 priceToken0;
        uint256 priceToken1;
    }

    struct FeeGrowth {
        uint256 feeGrowthGlobal0X128;
        uint256 feeGrowthGlobal1X128;
        uint256 lowerFeeGrowthOutside0X128;
        uint256 lowerFeeGrowthOutside1X128;
        uint256 upperFeeGrowthOutside0X128;
        uint256 upperFeeGrowthOutside1X128;
    }

    struct RiskFactors {
        uint16 riskFactor;
        uint16 collateralFactor0;
        uint16 collateralFactor1;
        uint16 liquidationFactor0;
        uint16 liquidationFactor1;
    }

    struct UnderlyingAssetState {
        uint256 decimals;
        uint256 usdValue;
    }

    /* ///////////////////////////////////////////////////////////////
                              SETUP
    /////////////////////////////////////////////////////////////// */

    function setUp() public virtual override(Fuzz_Test, Metadex03CLFixture) {
        Fuzz_Test.setUp();
        Metadex03CLFixture.setUp();

        // Deploy fixture for Metadex03 CL.
        deployMetadex03Periphery(false);
        deployMetadex03CL();

        // Deploy Metadex03 CL GaugeFactory.
        deployMetadex03CLGaugeFactory();

        // Deploy mock for the Nonfungibleposition manager for tests where state of position must be fuzzed.
        deployNonfungiblePositionManagerMock();

        poolStable1Stable2 = createPoolMetadex03CL(
            address(mockERC20.stable1), address(mockERC20.stable2), 1, TickMath.getSqrtRatioAtTick(0), 300
        );
    }

    /*////////////////////////////////////////////////////////////////
                        HELPER FUNCTIONS
    ////////////////////////////////////////////////////////////////*/

    function deployNonfungiblePositionManagerMock() public {
        vm.prank(users.owner);
        nonfungiblePositionManagerMock = new NonfungiblePositionManagerMock(address(metadex03CLFactory));

        vm.label({ account: address(nonfungiblePositionManagerMock), newLabel: "NonfungiblePositionManagerMock" });
    }

    // forge-lint: disable-next-item(mixed-case-function)
    function deployMetadex03CLAM(address nonfungiblePositionManager_) internal {
        // Deploy Metadex03CLAM.
        vm.startPrank(users.owner);
        metadex03CLAM = new Metadex03CLAMExtension(users.owner, address(registry), nonfungiblePositionManager_);

        vm.label({ account: address(metadex03CLAM), newLabel: "Metadex03 CL Asset Module" });

        // Add the Asset Module to the Registry.
        registry.addAssetModule(address(metadex03CLAM));
        metadex03CLAM.setProtocol();
        vm.stopPrank();
    }

    function calculateAndValidateRangeTickCurrent(uint256 priceToken0, uint256 priceToken1)
        internal
        pure
        returns (uint256 sqrtPriceX96)
    {
        sqrtPriceX96 = FixedPointMathLib.sqrt(priceToken0 * 1e28 / priceToken1) * 2 ** 96 / 1e14;
    }

    function givenValidPosition(NonfungiblePositionManagerMock.Position memory position)
        internal
        pure
        returns (NonfungiblePositionManagerMock.Position memory)
    {
        vm.assume(position.poolId != 0);
        position.tickLower = int24(bound(position.tickLower, TickMath.MIN_TICK, TickMath.MAX_TICK));
        position.tickUpper = int24(bound(position.tickUpper, TickMath.MIN_TICK, TickMath.MAX_TICK));

        return position;
    }

    function deployPoolAtPrices(int24 tick, uint256 priceToken0, uint256 priceToken1)
        internal
        returns (ICLPoolExtension pool)
    {
        // Deploys a pool of two tokens with a trusted usd price.
        ERC20Mock token0 = new ERC20Mock("Token 0", "TOK0", 18);
        ERC20Mock token1 = new ERC20Mock("Token 1", "TOK1", 18);
        (token0, token1) = address(token0) < address(token1) ? (token0, token1) : (token1, token0);
        addAssetToArcadia(address(token0), int256(priceToken0));
        addAssetToArcadia(address(token1), int256(priceToken1));

        tick = int24(bound(tick, TickMath.MIN_TICK, TickMath.MAX_TICK - 1));
        pool = createPoolMetadex03CL(address(token0), address(token1), 1, TickMath.getSqrtRatioAtTick(tick), 300);
    }

    function stageRiskFactors(ICLPoolExtension pool, RiskFactors memory riskFactors)
        internal
        returns (RiskFactors memory)
    {
        // Stages the risk factors of the creditor for both tokens of the pool and for the asset module.
        riskFactors.liquidationFactor0 = uint16(bound(riskFactors.liquidationFactor0, 0, AssetValuationLib.ONE_4));
        riskFactors.liquidationFactor1 = uint16(bound(riskFactors.liquidationFactor1, 0, AssetValuationLib.ONE_4));
        riskFactors.collateralFactor0 = uint16(bound(riskFactors.collateralFactor0, 0, riskFactors.liquidationFactor0));
        riskFactors.collateralFactor1 = uint16(bound(riskFactors.collateralFactor1, 0, riskFactors.liquidationFactor1));
        riskFactors.riskFactor = uint16(bound(riskFactors.riskFactor, 0, AssetValuationLib.ONE_4));

        vm.startPrank(users.riskManager);
        registry.setRiskParametersOfPrimaryAsset(
            address(creditorUsd),
            pool.token0(),
            0,
            type(uint112).max,
            riskFactors.collateralFactor0,
            riskFactors.liquidationFactor0
        );
        registry.setRiskParametersOfPrimaryAsset(
            address(creditorUsd),
            pool.token1(),
            0,
            type(uint112).max,
            riskFactors.collateralFactor1,
            riskFactors.liquidationFactor1
        );
        registry.setRiskParametersOfDerivedAM(
            address(creditorUsd), address(metadex03CLAM), type(uint112).max, riskFactors.riskFactor
        );
        vm.stopPrank();

        return riskFactors;
    }

    function assertRiskFactors(uint256 collateralFactor, uint256 liquidationFactor, RiskFactors memory riskFactors)
        internal
        pure
    {
        // The lowest factor of both tokens, lowered with that of the asset module.
        uint256 lowestCollateralFactor = riskFactors.collateralFactor0 < riskFactors.collateralFactor1
            ? riskFactors.collateralFactor0
            : riskFactors.collateralFactor1;
        uint256 lowestLiquidationFactor = riskFactors.liquidationFactor0 < riskFactors.liquidationFactor1
            ? riskFactors.liquidationFactor0
            : riskFactors.liquidationFactor1;
        assertEq(collateralFactor, lowestCollateralFactor * riskFactors.riskFactor / AssetValuationLib.ONE_4);
        assertEq(liquidationFactor, lowestLiquidationFactor * riskFactors.riskFactor / AssetValuationLib.ONE_4);
    }

    function setFeeGrowth(ICLPoolExtension pool, int24 tickLower, int24 tickUpper, FeeGrowth memory feeGrowth)
        internal
    {
        // Writes the global fee growth and the fee growth outside both ticks to the pool.
        address pool_ = address(pool);
        uint256 lower = uint256(int256(tickLower));
        uint256 upper = uint256(int256(tickUpper));
        stdstore.target(pool_).sig("feeGrowthGlobal0X128()").checked_write(feeGrowth.feeGrowthGlobal0X128);
        stdstore.target(pool_).sig("feeGrowthGlobal1X128()").checked_write(feeGrowth.feeGrowthGlobal1X128);
        stdstore.target(pool_)
            .sig("ticks(int24)")
            .with_key(lower)
            .depth(3)
            .checked_write(feeGrowth.lowerFeeGrowthOutside0X128);
        stdstore.target(pool_)
            .sig("ticks(int24)")
            .with_key(lower)
            .depth(4)
            .checked_write(feeGrowth.lowerFeeGrowthOutside1X128);
        stdstore.target(pool_)
            .sig("ticks(int24)")
            .with_key(upper)
            .depth(3)
            .checked_write(feeGrowth.upperFeeGrowthOutside0X128);
        stdstore.target(pool_)
            .sig("ticks(int24)")
            .with_key(upper)
            .depth(4)
            .checked_write(feeGrowth.upperFeeGrowthOutside1X128);
    }

    function removeLiquidity(uint256 tokenId) internal {
        // Removes all liquidity of a position, its tokens are owed to the position.
        (,,,,,,, uint128 liquidity,,,,) = metadex03PositionManager.positions(tokenId);
        vm.prank(users.liquidityProvider);
        metadex03PositionManager.decreaseLiquidity(
            INonfungiblePositionManagerExtension.DecreaseLiquidityParams({
                tokenId: tokenId, liquidity: liquidity, amount0Min: 0, amount1Min: 0, deadline: type(uint256).max
            })
        );
    }

    function burnPosition(uint256 tokenId) internal {
        // Removes all liquidity of a position, collects its tokens and burns it.
        removeLiquidity(tokenId);
        vm.startPrank(users.liquidityProvider);
        metadex03PositionManager.collect(
            INonfungiblePositionManagerExtension.CollectParams({
                tokenId: tokenId,
                recipient: users.liquidityProvider,
                amount0Max: type(uint128).max,
                amount1Max: type(uint128).max
            })
        );
        metadex03PositionManager.burn(tokenId);
        vm.stopPrank();
    }

    function principalAmountsAtPrice(uint256 assetId, uint160 sqrtPriceX96)
        internal
        view
        returns (uint256 amount0, uint256 amount1)
    {
        (,,,,, int24 tickLower, int24 tickUpper, uint128 liquidity,,,,) = metadex03PositionManager.positions(assetId);
        (amount0, amount1) = LiquidityAmounts.getAmountsForLiquidity(
            sqrtPriceX96, TickMath.getSqrtRatioAtTick(tickLower), TickMath.getSqrtRatioAtTick(tickUpper), liquidity
        );
    }
}
