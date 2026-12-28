# Invariant tolerances: value at the trusted price, fee cap, fees and rewards paid

Test-side derivation. Code: `test/invariant/DerivedAM.invariant.t.sol` `invariant_valueAtTheTrustedPrice`,
`getRoundingOfSqrtPrice`, `SQRT_PRICE_ROUNDING`, `invariant_valueOfReservesAtTheTrustedPrice`, `getRoundingOfStablePool`,
`invariant_feeCap`; `test/invariant/handlers/WrappedMetadex03Handler.sol` `_maxFeesOf`;
`test/invariant/handlers/StakedPositionsHandler.sol` `_settle`; `test/invariant/handlers/StakedMetadex03CLHandler.sol`
`_earningsOf`; `test/invariant/handlers/PositionOwnerHandler.sol` `POOL_ROUNDING_WEI`.

Every other check of `test/invariant` is exact.

Two facts are used throughout. A floor loses less than one: `x - 1 < floor(x) <= x`. Nested floors of divisions by integers,
or of a square root, are one floor: `floor(floor(x) / n) = floor(x / n)`, `floor(sqrt(floor(x))) = floor(sqrt(x))`.

## 1. Value of a position at the trusted price

Notation: `r0, r1` the USD value of 1e18 of each token, `P = r0 / r1`, `L` the liquidity, `Sa < Sb` the roots of the range,
`S* = sqrt(P)` the exact root of the trusted price, `S'` the root the asset module uses, all roots as real numbers and
`s = S 2^96` in the code. `V(S)` is the exact USD value of the principal at a pool price with root `S`.

The check is `floorV(S') <= floorV(S) + t` for the root `S` of the pool, any value.

### 1.1 The minimum

Inside the range `V(S) = L (r0 (1 / S - 1 / Sb) + r1 (S - Sa)) / 1e18`, and with `r0 = r1 S*^2`

```
V(S) - V(S*) = r1 L (S - S*)^2 / (S 1e18).                                    (1)
```

So `V` has its minimum over the range at `S*`, clamped to `[Sa, Sb]`.

### 1.2 The root of the trusted price

| Code | Rounding | Bound |
|---|---|---|
| `src/asset-modules/UniswapV3/UniswapV3AM.sol:307` `mulDivDown(1e28, priceToken1)`, :309 `sqrt` | one floor | `m = floor(S* 1e14)` |
| :314 `(m << 96) / 1e14` | one floor | `s' > m 2^96 / 1e14 - 1` |

`src/asset-modules/UniswapV4/DefaultUniswapV4AM.sol:295`, :297 and :302 are the same lines, and `Metadex03CLAM` inherits
those of `UniswapV3AM`. So `s' <= s*` and

```
d = s* - s' < 2^96 / 1e14 + 1 = 792281625142644.37...
```

The least integer above it is `floor(2^96 / 1e14) + 2`, the value of `SQRT_PRICE_ROUNDING`.

### 1.3 What the rounded root adds to the value

`S' <= S*`, both clamped to the range:

- `Sa <= S'` and `S* <= Sb`: (1), `r1 L (S* - S')^2 / S'`.
- `S' < Sa <= S*`: `V(Sa) - V(S*) = r1 L (S* - Sa)^2 / Sa`, less than `r1 L (S* - S')^2 / Sa`.
- `S* > Sb`: `V(S') - V(Sb) <= V(S') - V(S*)` of the unclamped form, again (1).

With `D = d / 2^96` it is at most `r1 L D^2 / (max(S', Sa) 1e18)`, in the units of the code

```
r1 L d^2 / (max(s', sa) 2^96 1e18).
```

`getRoundingOfSqrtPrice` rounds `L d^2 / max(s', sa)`, the division by `2^96` and the one by `1e18` up.

### 1.4 The value as the invariant computes it

| Code | Rounding | Bound |
|---|---|---|
| `src/asset-modules/UniswapV3/libraries/LiquidityAmounts.sol:25-27` amount of token 0 | nested floors, one floor | less than 1 wei |
| :44 amount of token 1 | one floor | less than 1 wei |
| `getUsdValue`, `mulDiv(amount, rate, 1e18)` per token | one floor each | less than 1 |

So `V(S) - (r0 + r1) / 1e18 - 2 < floorV(S) <= V(S)`. With `R` the integer of section 1.3:

```
floorV(S') <= V(S') <= V(S*) + R <= V(S) + R < floorV(S) + (r0 + r1) / 1e18 + 2 + R.
```

The left side is an integer, so

```
t = ceil((r0 + r1) / 1e18) + 1 + R.
```

Domain: `r0 / r1 < 2^128`, above it the cast at `UniswapV3AM.sol:314` cuts the root off (`isPriced`).

## 2. Value of the reserves of a volatile pool

`src/asset-modules/Aerodrome-Finance/AerodromePoolAM.sol`, `_getTrustedReservesVolatile`, inherited by `Metadex03PoolAM`.
`x, y` are the reserves, `k = x y`.

| Code | Rounding | Bound |
|---|---|---|
| :258-260 `x' = sqrt(mulDiv(r1, k, r0))` | one floor | `x'^2 r0 <= r1 k` |
| :263-265 `y' = mulDiv(x', r0, r1)` | one floor | `y' r1 <= x' r0` |

So `x' r0 + y' r1 <= 2 x' r0 <= 2 sqrt(r0 x r1 y) <= x r0 + y r1`. Every rounding lowers the value: the check has no tolerance.

## 3. Value of the reserves of a stable pool

`AerodromePoolAM.sol`, `_getTrustedReservesStable`. `x, y` are the reserves in 18 decimals, `p0, p1` the prices per 18 decimals,
`k = x^3 y + y^3 x`, and `t = y / x`. By the symmetry of `k` let `p0 <= p1`. On the curve of `k` the value is

```
W(t) = k^(1/4) (p0 + p1 t) / (t + t^3)^(1/4).
```

### 3.1 Only the ratio can raise the value

| Code | Rounding | Effect |
|---|---|---|
| :323, :324 `a`, `b` | floors | `k` is not overestimated |
| :359-363 `d`, `sqrtD` | rounded up | `x` is not overestimated |
| :364 `x`, :369 `y`, :370-371 the reserves | floors | the reserves are not overestimated for the ratio `t'` |

So the value of the trusted reserves is at most `W(t')`, `t'` the ratio of :348. It exceeds the minimum of `W` through two
roundings: that of the prices and that of the ratio.

### 3.2 The rounded prices

:339 and :340 floor both prices: `p <= p_exact < p + 1`. Let `q0 <= q1` be the rounded prices, `W_q` the value at them, and `U`
the exact value of the actual reserves. `W_exact(t') < (1 + 1 / q0) W_q(t')`, and `W_q` of the actual reserves is at most `U`.

### 3.3 The rounded ratio

| Code | Rounding | Bound, in units of 1e-18 |
|---|---|---|
| :346 `ratio` | one floor | less than 1 |
| :347 `cbrtWad`, slope at most `1/3` for a ratio of at least one | one floor | `c` less than `1/3 + 1` too low |
| :348 `t'`, slope `2 / (c + 1)^2 <= 1/2` | one floor | `t'` less than `(4/3) / 2 + 1 = 5/3` too low |

With `u = ln t` and `w = p1 t / (p0 + p1 t)`:

```
(ln W)'' = w (1 - w) - t^2 / (1 + t^2)^2 <= 1/4.
```

`ln W_q` has its minimum at the exact ratio `t`, so `ln W_q(t') - min ln W_q <= (ln(t / t'))^2 / 8`, and
`ln(t / t') <= (t - t') / t' < 5 / (3 t')`, `t'` in units of 1e-18:

```
ln W_q(t') - min ln W_q < 25 / (72 t'^2).
```

### 3.4 The bound

Together `W_exact(t') < (1 + 1 / q0) exp(25 / (72 t'^2)) U`. With `1 / (1 + a) >= 1 - a` and `exp(-z) >= 1 - z`, for `v` the value
of the trusted reserves:

```
v - U <= v / q0 + 25 v / (72 t'^2).
```

`getRoundingOfStablePool` rounds both terms up. It takes a lower bound of `t'` from the prices, not from the asset module:
`q0 / q1 = (3 t + t^3) / (1 + 3 t^2) <= 3 t`, so `t >= F = floor(q0 1e18 / (3 q1))` in units of 1e-18, and `t' > F - 5/3` with
`t'` an integer gives `t' >= F - 1`. A ratio of zero returns no reserves (:356), so `t' >= 1` for any other value.

For `q0 = 0` the price of a token is below the precision of :339 and :340, no bound on the relative price is left, and the term
`v / q0` is taken as `v`.

## 4. Cap of the fees of Uniswap V4

`src/asset-modules/UniswapV4/DefaultUniswapV4AM.sol:223-241`. `f0 <= a0 + floor(a1 r1 / r0)` for the principal `a0, a1` and
the counted fee `f0`, so `f0 r0 <= a0 r0 + a1 r1`. `invariant_feeCap` floors each value at 1e18: with `A` and `B` the values of the principal,
`f0 r0 / 1e18 <= A + B < floor(A) + floor(B) + 2`, and the integer `floor(f0 r0 / 1e18)` is at most `floor(A) + floor(B) + 1`.
The same holds for token 1. The caps of `UniswapV3AM` and `Metadex03CLAM` compare amounts of one token and have no tolerance.

## 5. Fees of a wrapped position next to donated liquidity

`src/asset-modules/Aerodrome-Finance/WrappedAerodromeAM.sol`, inherited by `WrappedMetadex03AM`. The view counts the fees `f'` of the
wrapped liquidity `T` (:561-565), a claim receives the fees `f >= f'` of all liquidity the asset module holds. `_maxFeesOf`
takes both from the pool: `f` is `pendingFees`, `f'` the settled fees plus the share of `T` in the growth of the index. The
difference `g = f - f'` belongs to the donated liquidity. For `g = 0` both run the same `_getFeeBalances` on the same amounts,
and the check is an equality.

With `a` the wrapped amount of the position and `X` its fees per liquidity since its last interaction:

| Code | Rounding | Bound |
|---|---|---|
| :608, :609 `q = floor(f 1e18 / T)` | one floor in claim and view each | `q - q' < g 1e18 / T + 1` |
| :637, :638 `floor((X + q) a / 1e18)` | one floor in claim and view each | difference less than `(q - q') a / 1e18 + 1` |

So `claim - view < g a / T + a / 1e18 + 1`. The left side is an integer, so it is at most `ceil(g a / T) + ceil(a / 1e18)`, and it
is never negative as `f >= f'`.

Domain: `X + q < 2^128`.

## 6. Reward of a staked position, view against claim

No tolerance. `rewardOf` reads `earned` of the gauge and subtracts the deferred emissions
(`src/asset-modules/Metadex03/StakedMetadex03AM.sol:262-267`,
`src/asset-modules/Metadex03/StakedMetadex03CLAM.sol:127-129`). The claim pays the reward token the asset module received
less the surplus, which is the same deferred emissions and what the root handler held (`StakedMetadex03AM.sol:388-397`,
`StakedMetadex03CLAM.sol:233-238`). Neither line divides. `StakedMetadex03AM` stores the reward of a position whole, without a
rate per token (`StakedMetadex03AM.sol:291-299`). So `paid + stored after = E`, exactly, with `E` the view before the claim for
the amount the gauge pays in this block.

| Module | Pool of the position | `E` |
|---|---|---|
| `StakedMetadex03AM` | any | `rewardOf` |
| `StakedMetadex03CLAM` | last settled before this block | `rewardOf` |
| `StakedMetadex03CLAM` | settled in this block | `rewardOf` for a pool without staked liquidity |

A concentrated liquidity pool settles its emissions once per timestamp. `earned` always adds the emissions since the last
settlement divided by the staked liquidity, a claim only adds them when it is the first to settle. After a claim, a burn, a mint
or a swap in the same block both give the same amount, as no emissions are left. After an emergency withdrawal they differ: it
settles the pool without its emissions, so a claim in that block pays the amount settled before, and `earned` reports more.
Without staked liquidity `earned` adds nothing, which is the amount settled. `_earningsOf` reads the views that way for a pool with
`lastUpdated() == block.timestamp`. The rest is paid from the next timestamp on
(`testFuzz_Success_probe_ClaimInTheBlockOfAnEmergencyBurn`).

## 7. Funding of a mint in Uniswap V4

`POOL_ROUNDING_WEI = 1`. The pool manager asks the amounts of `LiquidityAmounts` rounded up instead of down
(`lib/v4-periphery/lib/v4-core/src/libraries/SqrtPriceMath.sol:207-209`, :250-253), nested round-ups are one round-up, and
a round-up is at most one above the floor. It only funds the mint, no check uses it.
