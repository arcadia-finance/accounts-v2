/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { AssetValuationLibExtension } from "../../utils/extensions/AssetValuationLibExtension.sol";
import { AssetValueAndRiskFactors } from "../../../src/libraries/AssetValuationLib.sol";
import { stdError } from "../../../lib/forge-std/src/StdError.sol";
import { Symbolic_Test } from "../Symbolic.t.sol";

/**
 * @notice Symbolic tests for the library "AssetValuationLib".
 */
contract AssetValuationLib_Symbolic_Test is Symbolic_Test {
    /* //////////////////////////////////////////////////////////////
                             TEST CONTRACTS
    ////////////////////////////////////////////////////////////// */

    AssetValuationLibExtension internal assetValuationLib;

    /* //////////////////////////////////////////////////////////////
                                  SETUP
    ////////////////////////////////////////////////////////////// */

    function setUp() public {
        assetValuationLib = new AssetValuationLibExtension();
    }

    /* //////////////////////////////////////////////////////////////
                                  TESTS
    ////////////////////////////////////////////////////////////// */

    function prove_calculateCollateralValue_IsTheSumOfTheProductsOverTenThousandOrPanicsOnOverflow(AssetValueAndRiskFactors[3] memory assets)
        public
        view
    {
        for (uint256 length; length <= 3; ++length) {
            // Given: Any list of up to three assets.
            AssetValueAndRiskFactors[] memory valuesAndRiskFactors = new AssetValueAndRiskFactors[](length);
            uint256 sum;
            bool overflows;
            for (uint256 i; i < length; ++i) {
                valuesAndRiskFactors[i] = assets[i];
                (uint256 high, uint256 low) = fullMul(assets[i].assetValue, assets[i].collateralFactor);
                unchecked {
                    sum += low;
                }
                overflows = overflows || high != 0 || sum < low;
            }

            // When: Calculating its collateral value.
            (bool success, bytes memory result) = address(assetValuationLib)
                .staticcall(abi.encodeCall(AssetValuationLibExtension.calculateCollateralValue, (valuesAndRiskFactors)));

            // Then: It is the sum of value times factor over 10,000, or a panic on overflow.
            assertEq(success, !overflows);
            if (success) assertEq(abi.decode(result, (uint256)), sum / 10_000);
            else assertEq(result, stdError.arithmeticError);
        }
    }

    function prove_calculateLiquidationValue_IsTheSumOfTheProductsOverTenThousandOrPanicsOnOverflow(AssetValueAndRiskFactors[3] memory assets)
        public
        view
    {
        for (uint256 length; length <= 3; ++length) {
            // Given: Any list of up to three assets.
            AssetValueAndRiskFactors[] memory valuesAndRiskFactors = new AssetValueAndRiskFactors[](length);
            uint256 sum;
            bool overflows;
            for (uint256 i; i < length; ++i) {
                valuesAndRiskFactors[i] = assets[i];
                (uint256 high, uint256 low) = fullMul(assets[i].assetValue, assets[i].liquidationFactor);
                unchecked {
                    sum += low;
                }
                overflows = overflows || high != 0 || sum < low;
            }

            // When: Calculating its liquidation value.
            (bool success, bytes memory result) = address(assetValuationLib)
                .staticcall(
                    abi.encodeCall(AssetValuationLibExtension.calculateLiquidationValue, (valuesAndRiskFactors))
                );

            // Then: It is the sum of value times factor over 10,000, or a panic on overflow.
            assertEq(success, !overflows);
            if (success) assertEq(abi.decode(result, (uint256)), sum / 10_000);
            else assertEq(result, stdError.arithmeticError);
        }
    }
}
