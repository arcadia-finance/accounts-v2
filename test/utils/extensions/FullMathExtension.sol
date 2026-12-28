/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { FullMath } from "../../../src/asset-modules/UniswapV3/libraries/FullMath.sol";

contract FullMathExtension {
    function mulDiv(uint256 a, uint256 b, uint256 denominator) public pure returns (uint256 result) {
        result = FullMath.mulDiv(a, b, denominator);
    }

    function mulDivRoundingUp(uint256 a, uint256 b, uint256 denominator) public pure returns (uint256 result) {
        result = FullMath.mulDivRoundingUp(a, b, denominator);
    }
}
