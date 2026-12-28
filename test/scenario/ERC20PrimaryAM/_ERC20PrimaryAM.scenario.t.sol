/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { ERC20Mock } from "../../utils/mocks/tokens/ERC20Mock.sol";
import { ERC20PrimaryAM_Fuzz_Test } from "../../fuzz/asset-modules/ERC20PrimaryAM/_ERC20PrimaryAM.fuzz.t.sol";
import { Fuzz_Test } from "../../fuzz/Fuzz.t.sol";
import { Scenario_Test } from "../_Scenario.t.sol";

/**
 * @notice Common logic needed by all "ERC20PrimaryAM" scenario tests.
 */
// forge-lint: disable-next-item(unsafe-typecast)
abstract contract ERC20PrimaryAM_Scenario_Test is Scenario_Test, ERC20PrimaryAM_Fuzz_Test {
    /* ///////////////////////////////////////////////////////////////
                              SETUP
    /////////////////////////////////////////////////////////////// */

    function setUp() public virtual override(Fuzz_Test, ERC20PrimaryAM_Fuzz_Test) {
        ERC20PrimaryAM_Fuzz_Test.setUp();

        deployMarginAccount();
    }

    /*////////////////////////////////////////////////////////////////
                        HELPER FUNCTIONS
    ////////////////////////////////////////////////////////////////*/

    function mintAsset(uint256[SEED_LENGTH] memory seed) internal override {
        asset = address(new ERC20Mock("Token", "TOK", 18));
        assetAmount = bound(seed[0], 1, type(uint112).max - 1);
        ERC20Mock(asset).mint(users.accountOwner, assetAmount);
    }

    function allowAsset(uint256[SEED_LENGTH] memory seed) internal override {
        uint256 price = bound(seed[1], 1, type(uint256).max / type(uint112).max);
        uint112 maxExposure = uint112(bound(seed[2], assetAmount + 1, type(uint112).max));
        uint112 initialExposure = uint112(bound(seed[3], 0, maxExposure - assetAmount - 1));
        addAssetToArcadia(asset, int256(price), initialExposure, maxExposure);
    }

    function approveAsset() internal override {
        vm.prank(users.accountOwner);
        ERC20Mock(asset).approve(address(marginAccount), assetAmount);
    }

    function disposeAsset(address holder) internal override {
        uint256 balance = ERC20Mock(asset).balanceOf(holder);

        vm.prank(holder);
        ERC20Mock(asset).transfer(users.tokenCreator, balance);
    }

    function balanceOf(address holder) internal view override returns (uint256 balance) {
        balance = ERC20Mock(asset).balanceOf(holder);
    }
}
