/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

/**
 * @notice Solady's `FixedPointMathLib.cbrt`, `fullMulDivUnchecked` and `cbrtWad`, one function per step.
 */
library CbrtSteps {
    /* //////////////////////////////////////////////////////////////
                                  CBRT
    ////////////////////////////////////////////////////////////// */

    function shiftClass(uint256 x) internal pure returns (uint256 r) {
        assembly {
            r := shl(7, lt(0xffffffffffffffffffffffffffffffff, x))
            r := or(r, shl(6, lt(0xffffffffffffffff, shr(r, x))))
            r := or(r, shl(5, lt(0xffffffff, shr(r, x))))
            r := or(r, shl(4, lt(0xffff, shr(r, x))))
            r := or(r, shl(3, lt(0xff, shr(r, x))))
        }
    }

    function seed(uint256 x, uint256 r) internal pure returns (uint256 z) {
        assembly {
            z := div(shl(div(r, 3), shl(lt(0xf, shr(r, x)), 0xf)), xor(7, mod(r, 3)))
        }
    }

    function newton(uint256 x, uint256 z) internal pure returns (uint256 next) {
        assembly {
            next := div(add(add(div(x, mul(z, z)), z), z), 3)
        }
    }

    function correct(uint256 x, uint256 z) internal pure returns (uint256 root) {
        assembly {
            root := sub(z, lt(div(x, mul(z, z)), z))
        }
    }

    function cbrt(uint256 x) internal pure returns (uint256 z) {
        z = seed(x, shiftClass(x));
        z = newton(x, z);
        z = newton(x, z);
        z = newton(x, z);
        z = newton(x, z);
        z = newton(x, z);
        z = newton(x, z);
        z = newton(x, z);
        z = correct(x, z);
    }

    /* //////////////////////////////////////////////////////////////
                         FULL MUL DIV UNCHECKED
    ////////////////////////////////////////////////////////////// */

    function highWord(uint256 x, uint256 y) internal pure returns (uint256 p1) {
        assembly {
            let z := mul(x, y)
            let mm := mulmod(x, y, not(0))
            p1 := sub(mm, add(z, lt(mm, z)))
        }
    }

    function lowestBit(uint256 d) internal pure returns (uint256 t) {
        assembly {
            t := and(d, sub(0, d))
        }
    }

    function invert(uint256 d, uint256 inv) internal pure returns (uint256 next) {
        assembly {
            next := mul(inv, sub(2, mul(d, inv)))
        }
    }

    function inverse(uint256 d) internal pure returns (uint256 inv) {
        assembly {
            inv := xor(2, mul(3, d))
        }
        inv = invert(d, inv);
        inv = invert(d, inv);
        inv = invert(d, inv);
        inv = invert(d, inv);
        inv = invert(d, inv);
    }

    function shiftOut(uint256 p1, uint256 z, uint256 r, uint256 t) internal pure returns (uint256 low) {
        assembly {
            low := or(mul(sub(p1, gt(r, z)), add(div(sub(0, t), t), 1)), div(sub(z, r), t))
        }
    }

    function fullMulDivUnchecked(uint256 x, uint256 y, uint256 d) internal pure returns (uint256 z) {
        uint256 t = lowestBit(d);
        uint256 odd;
        uint256 r;
        assembly {
            z := mul(x, y)
            r := mulmod(x, y, d)
            odd := div(d, t)
        }
        uint256 inv = inverse(odd);
        uint256 low = shiftOut(highWord(x, y), z, r, t);
        assembly {
            z := mul(low, mul(sub(2, mul(odd, inv)), inv))
        }
    }

    /* //////////////////////////////////////////////////////////////
                                CBRT WAD
    ////////////////////////////////////////////////////////////// */

    function newtonWad(uint256 x, uint256 z) internal pure returns (uint256 next) {
        unchecked {
            next = (fullMulDivUnchecked(x, 10 ** 36, z * z) + z + z) / 3;
        }
    }

    function modulus(uint256 x) internal pure returns (uint256 p) {
        unchecked {
            if (x >> 229 == 0) p = x >> 199 == 0 ? x * 10 ** 17 : x * 10 ** 8;
            else p = x >> 249 == 0 ? x * 100 : x;
        }
    }

    function correctWad(uint256 x, uint256 z) internal pure returns (uint256 root) {
        uint256 p = modulus(x);
        assembly {
            let t := mulmod(mul(z, z), z, p)
            root := sub(z, gt(lt(t, shr(1, p)), iszero(t)))
        }
    }

    function cbrtWad(uint256 x) internal pure returns (uint256 z) {
        unchecked {
            if (x <= type(uint256).max / 10 ** 36) return cbrt(x * 10 ** 36);
            z = correctWad(x, newtonWad(x, (1 + cbrt(x)) * 10 ** 12));
        }
    }
}
