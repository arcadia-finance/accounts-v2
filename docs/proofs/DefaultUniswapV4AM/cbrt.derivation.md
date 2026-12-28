# Cube root with 18 decimals: `cbrt` and `cbrtWad` of solady round down

Code: `lib/solady/src/utils/FixedPointMathLib.sol` `cbrt` (:836-857), `cbrtWad` (:875-899), `fullMulDivUnchecked` (:521-545),
called by `src/asset-modules/Aerodrome-Finance/AerodromePoolAM.sol` (:347). Lean: `test/symbolic/lean/Proofs/Cbrt.lean`,
`test/symbolic/lean/Proofs/FullMulDiv.lean`, `test/symbolic/lean/Proofs/CbrtWad.lean`. The Lean definitions transcribe
`test/symbolic/libraries/CbrtSteps.sol`, which the proofs in `test/symbolic/libraries/Cbrt.symbolic.t.sol` bind to the library.

The result, for every word `x`, with no other condition:

```
cbrt(x)^3    <= x        < (cbrt(x) + 1)^3
cbrtWad(x)^3 <= x 10^36  < (cbrtWad(x) + 1)^3
```

`W = 2^256`. Divisions in the formulas are exact unless written as `floor`.

## 1. The domain

`cbrtWad` has two branches: `x <= floor((W - 1) / 10^36) = 115792089237316195423570985008687907853269`, about 1.158e41, takes
`cbrt(x 10^36)`, a larger `x` takes the second branch.

`AerodromePoolAM` passes `ratio = floor((p1 + p0) 10^18 / (p1 - p0))`, with `p0 < p1` the USD value of one token in 18 decimals. For
`p1 = p0 + 1` it is `(2 p0 + 1) 10^18`, above the limit for `p0` of at least 5.79e22, a token of about 58,000 USD. Two such tokens
with prices one unit apart reach the second branch, so both branches are proven, for every word.

## 2. The seed of `cbrt`

Words below 256 are checked one by one (`small`). For `x >= 256`:

The five comparisons give a class `r`, a multiple of 8 from 8 to 248, with `y = floor(x / 2^r)` in `[1, 255]` (`shiftClass_spec`). Each
comparison adds `2^j` to `r` exactly when the shifted word has more than `2^j` bits, and then `2^j` bits are left (`shift_spec`).

Write `K = 2^floor(r / 3)` and `M = 2^(r mod 3)`, so `2^r = M K^3`. The seed is

```
z0 = floor(a K / d),   a = 15 for y <= 15, a = 30 for y >= 16,   d = 7 xor (r mod 3) = 7, 6, 5.
```

Let `s` be the root rounded down and `u = s + 1`. The seed is within `11/20 <= z0 / u <= 43/20` (`seed_ratio`).

Above: `M K^3 y <= x < u^3`, so `20 a K < 43 d u` follows from `8000 a^3 <= 79507 d^3 M y`.

Below: `s^3 <= x < M K^3 (y + 1)`, so `100 s < b K` follows from `10^6 M (y + 1) <= b^3`. With `K >= 4` and `z0 >= (a K - d + 1) / d`
this gives `11 (s + 1) <= 20 z0`.

| `r mod 3` | `M` | `d` | `a` | `y` | `8000 a^3` | `79507 d^3 M y` at least | `10^6 M (y + 1)` at most | `b` | `b^3` |
|---|---|---|---|---|---|---|---|---|---|
| 0 | 1 | 7 | 15 | 1 to 15 | 27,000,000 | 27,270,901 | 16,000,000 | 252 | 16,003,008 |
| 1 | 2 | 6 | 15 | 1 to 15 | 27,000,000 | 34,347,024 | 32,000,000 | 318 | 32,157,432 |
| 2 | 4 | 5 | 15 | 1 to 15 | 27,000,000 | 39,753,500 | 64,000,000 | 400 | 64,000,000 |
| 0 | 1 | 7 | 30 | 16 to 255 | 216,000,000 | 436,334,416 | 256,000,000 | 635 | 256,047,875 |
| 1 | 2 | 6 | 30 | 16 to 255 | 216,000,000 | 549,552,384 | 512,000,000 | 800 | 512,000,000 |
| 2 | 4 | 5 | 30 | 16 to 255 | 216,000,000 | 636,056,000 | 1,024,000,000 | 1008 | 1,024,192,512 |

## 3. One Newton step

`z' = floor((floor(x / z^2) + 2 z) / 3)`.

Never below the root (`step_lower`): with `q = floor(x / z^2)`, `z^2 (q + 1) > x >= s^3`. If `3 s > q + 2 z`, then
`z^2 (3 s - 2 z) >= z^2 (q + 1) > s^3`, which contradicts

```
s^3 - 3 s z^2 + 2 z^3 = (s - z)^2 (s + 2 z) >= 0.
```

The error above `u` (`step_upper`): `3 z^2 z' <= x + 2 z^3 <= u^3 - 1 + 2 z^3`, so

```
3 z^2 (z' - u) <= (z - u)^2 (2 z + u) - 1.                                    (1)
```

No operation wraps: `u <= 2^86`, `u <= 2 z` and `z <= 3 u` give `z^2 < W` and `floor(x / z^2) < 4 u` (`newton_eq`).

## 4. Seven steps

The first step (`first_step`): for `11/20 <= z / u <= 43/20`,

```
153 z^2 u - 100 (z - u)^2 (2 z + u) = 453 z^2 u - 200 z^3 - 100 u^3
  = (20 z - 11 u) (43 u - 20 z) (200 z + 87 u) / 400 + 8/5 z u^2 + 1151/400 u^3 >= 0,
```

so with (1) the error `z' - u` is at most `51/100 u`.

The next steps (`rung`, `next_step`): if `0 <= z - u <= (P/Q) u`, then (1) gives `z' - u <= (P'/Q') u` for

```
P'/Q' >= P^2 (3 Q + 2 P) / (3 Q (Q + P)^2),
```

because `(z - u) / z <= P / (Q + P)` and `(2 z + u) / u <= (3 Q + 2 P) / Q`. For `z = s` (1) gives `z' <= u`.

| After step | `P/Q` |
|---|---|
| 1 | 51/100 |
| 2 | 16/100 |
| 3 | 22/10^3 |
| 4 | 48/10^5 |
| 5 | 24/10^8 |
| 6 | 6/10^14 |
| 7 | 1/2^87 |

`u <= 2^86`, so after the seventh step `z - u < 1`: `z` is `s` or `s + 1`.

The last line (`correct_eq`) subtracts one exactly when `floor(x / z^2) < z`, that is `x < z^3`: for `z = s + 1`, never for `z = s`.

## 5. The quotient of the full product

`fullMulDivUnchecked(x, y, d) = floor(x y / d)` for `d > 0` and a quotient below `W` (`fullMulDivUnchecked_IsTheQuotient`). Write
`d = 2^k o` with `o` odd, `N = x y = W p + z` and `r = N mod d`.

- High word (`highWord_eq`): `N mod (W - 1)` is `p + z`, or `p + z - (W - 1)` when that is at least `W - 1`. The comparison with `z` tells the
  two apart, and the subtraction leaves `p`.
- Power of two (`lowestBit_eq`): `W - d = 2^k (2^(256 - k) - o)`, and `o` and `2^(256 - k) - o` have only the lowest bit in common. So
  `d and (0 - d) = 2^k`.
- Inverse (`inverse_mod`): `3 o xor 2` is the inverse of `o` modulo 16, checked for the eight odd residues (`seed_dvd`). A step
  `i' = i (2 - o i)` gives `o i' - 1 = -(o i - 1)^2`, which doubles the correct bits: 4, 8, 16, 32, 64, 128, 256 (`invert_dvd`).
- Exact division (`shiftOut_eq`): `N - r = q d` in two words is `(p - 1, z - r + W)` when `r > z` and `(p, z - r)` otherwise. Its high word times
  `2^(256 - k)` and its low word over `2^k` share no bits, and their sum is `q o` modulo `W`. Times the inverse of `o` it is `q`.

## 6. The second branch of `cbrtWad`

`N = x 10^36 >= W`, `s` the cube root of `N` rounded down, `u = s + 1`, `c = cbrt(x)`. So `2^85 <= s` and `c < 2^86`.

The start `z0 = (c + 1) 10^12`: `c^3 <= x < (c + 1)^3` gives `(c 10^12)^3 <= N < z0^3`, so

```
s + 1 <= z0 <= s + 10^12,   z0 < 2^127.
```

The step (`newtonWad_spec`): `z0^2 < W` and `floor(N / z0^2) < z0`, so section 5 applies and nothing wraps. By section 3 it does not go below
`s`. With `f = z0 - u`, `0 <= f < 10^12`, so `f^2 <= 10^24 <= z0` and (1) gives

```
3 z0^2 (z' - u) <= f^2 (2 z0 + u) - 1 < z0 (3 z0).
```

So `z' - u < 1`: `z'` is `s` or `s + 1` after one step.

The correction works modulo `p = x 10^k`, which divides `N` with cofactor `m = 10^(36 - k)` (`modulus_spec`):

| `x` | `k` | `p` below | `729 m^2` | `p` at least |
|---|---|---|---|---|
| above 1.158e41, below `2^199` | 17 | `2^199 10^17 < W` | 7.29e40 | 1.158e58 |
| `2^199` to `2^229` | 8 | `2^229 10^8 < W` | 7.29e58 | 8.03e67 |
| `2^229` to `2^249` | 2 | `2^249 100 < W` | 7.29e70 | 8.62e70 |
| from `2^249` | 0 | `W` | 7.29e74 | 9.04e74 |

`729 m^2 <= p` and `s^3 <= p m` give `(9 s^2)^3 = 729 s^6 <= 729 p^2 m^2 <= p^3`, so `9 s^2 <= p` (`modulus_ge`). Then `3 s^2 + 3 s + 1`, the
distance between the cubes of `s` and `s + 1`, is below `floor(p / 2)`, and as `N` is a multiple of `p` (`correctWad_eq`):

- `z = s`: `z^3 mod p` is zero for `z^3 = N`, and otherwise `p - (N - z^3)`, at least `floor(p / 2)`. Nothing is subtracted.
- `z = s + 1`: `z^3 mod p = z^3 - N`, above zero and below `floor(p / 2)`. One is subtracted.

The table shows why the factors are needed: without them `p = x` is below `9 s^2` for small `x`.
