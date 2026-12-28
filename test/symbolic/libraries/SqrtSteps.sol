/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

/**
 * @notice Solmate's `FixedPointMathLib.sqrt`, one function per step.
 */
library SqrtSteps {
    /* //////////////////////////////////////////////////////////////
                                  STEPS
    ////////////////////////////////////////////////////////////// */

    function shrink(uint256 limit, uint256 k, uint256 half, uint256 y, uint256 z)
        internal
        pure
        returns (uint256, uint256)
    {
        assembly {
            if iszero(lt(y, limit)) {
                y := shr(k, y)
                z := shl(half, z)
            }
        }
        return (y, z);
    }

    function shrunk(uint256 x) internal pure returns (uint256 y, uint256 z) {
        (y, z) = shrink(0x10000000000000000000000000000000000, 128, 64, x, 181);
        (y, z) = shrink(0x1000000000000000000, 64, 32, y, z);
        (y, z) = shrink(0x10000000000, 32, 16, y, z);
        (y, z) = shrink(0x1000000, 16, 8, y, z);
    }

    function seed(uint256 x) internal pure returns (uint256 next) {
        (uint256 y, uint256 z) = shrunk(x);
        assembly {
            next := shr(18, mul(z, add(y, 65536)))
        }
    }

    function babylonian(uint256 x, uint256 z) internal pure returns (uint256 next) {
        assembly {
            next := shr(1, add(z, div(x, z)))
        }
    }

    function correct(uint256 x, uint256 z) internal pure returns (uint256 root) {
        assembly {
            root := sub(z, lt(div(x, z), z))
        }
    }

    /* //////////////////////////////////////////////////////////////
                               COMPOSITION
    ////////////////////////////////////////////////////////////// */

    function sqrt(uint256 x) internal pure returns (uint256 z) {
        z = seed(x);
        z = babylonian(x, z);
        z = babylonian(x, z);
        z = babylonian(x, z);
        z = babylonian(x, z);
        z = babylonian(x, z);
        z = babylonian(x, z);
        z = babylonian(x, z);
        z = correct(x, z);
    }
}
