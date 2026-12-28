/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { Fuzz_Test } from "../../fuzz/Fuzz.t.sol";
import { Scenario_Test } from "../_Scenario.t.sol";
import {
    StakedMetadex03CLAM_Fuzz_Test
} from "../../fuzz/asset-modules/StakedMetadex03CLAM/_StakedMetadex03CLAM.fuzz.t.sol";
import { StakedSlipstreamAM } from "../../../src/asset-modules/Slipstream/StakedSlipstreamAM.sol";
import { TickMath } from "../../../src/asset-modules/UniswapV3/libraries/TickMath.sol";

/**
 * @notice Common logic needed by all "StakedMetadex03CLAM" scenario tests.
 */
// forge-lint: disable-next-item(unsafe-typecast)
abstract contract StakedMetadex03CLAM_Scenario_Test is Scenario_Test, StakedMetadex03CLAM_Fuzz_Test {
    /* ///////////////////////////////////////////////////////////////
                              SETUP
    /////////////////////////////////////////////////////////////// */

    function setUp() public virtual override(Fuzz_Test, StakedMetadex03CLAM_Fuzz_Test) {
        StakedMetadex03CLAM_Fuzz_Test.setUp();

        deployStakedMetadex03CLAM();
        deployMarginAccount();
    }

    /*////////////////////////////////////////////////////////////////
                        HELPER FUNCTIONS
    ////////////////////////////////////////////////////////////////*/

    function mintAsset(uint256[SEED_LENGTH] memory seed) internal override {
        deployAndAddGauge(int24(bound(int256(seed[0]), TickMath.MIN_TICK, TickMath.MAX_TICK - 1)));

        StakedSlipstreamAM.PositionState memory position;
        position.tickLower = int24(uint24(seed[1]));
        position.tickUpper = int24(uint24(seed[2]));
        position.liquidity = uint128(seed[3]);
        assetId = _stakePositionAs(givenValidPosition(position), users.accountOwner);
        (uint256 amount0, uint256 amount1) = getPrincipalAmountsMetadex03CL(assetId);
        vm.assume(amount0 < type(uint112).max && amount1 < type(uint112).max);
        (asset, assetAmount) = (address(stakedMetadex03CLAM), 1);
    }

    function allowAsset(uint256[SEED_LENGTH] memory seed) internal override {
        (uint256 usdExposureProtocol,,) =
            stakedMetadex03CLAM.getValue(address(creditorUsd), asset, assetId, assetAmount);
        vm.assume(usdExposureProtocol < type(uint112).max);
        vm.prank(users.riskManager);
        registry.setRiskParametersOfDerivedAM(
            address(creditorUsd),
            address(stakedMetadex03CLAM),
            uint112(bound(seed[4], usdExposureProtocol + 1, type(uint112).max)),
            100
        );
    }

    function approveAsset() internal override {
        vm.prank(users.accountOwner);
        stakedMetadex03CLAM.approve(address(marginAccount), assetId);
    }

    function disposeAsset(address holder) internal override {
        vm.prank(holder);
        stakedMetadex03CLAM.burn(assetId);
    }

    function balanceOf(address holder) internal view override returns (uint256 balance) {
        balance = stakedMetadex03CLAM.ownerOf(assetId) == holder ? 1 : 0;
    }
}
