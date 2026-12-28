import Proofs.Evm

/-!
The amounts at which the asset modules value liquidity. `amount0` and `amount1` transcribe `LiquidityAmounts`
(:17-29, :36-46), called by `UniswapV3AM` (:271-286), `SlipstreamAM` (:271-286) and
`DefaultUniswapV4AM` (:258-274). `trusted0` and `trusted1` transcribe `AerodromePoolAM` (:246-266), and the hypotheses
of `stable_TrustedReservesAreWorthAtMostTheReserves` transcribe `AerodromePoolAM` (:302-373). Products are natural
numbers: `FullMath` divides the full product, and a product that does not fit a word reverts elsewhere.
-/

open Evm (sq_nonneg)

namespace PositionValue

/-- Two to the power of 96, the unit of a square root price. -/
def Q : Nat := 2 ^ 96

def amount0 (liquidity lower upper : Nat) : Nat := liquidity * Q * (upper - lower) / upper / lower

def amount1 (liquidity lower upper : Nat) : Nat := liquidity * (upper - lower) / Q

theorem le_of_sq_le {x y : Nat} (h : x * x ≤ y * y) : x ≤ y := by
  apply Nat.le_of_not_lt
  intro hlt
  exact absurd (Nat.mul_lt_mul'' hlt hlt) (Nat.not_lt.mpr h)

theorem amount0_le (l c b : Nat) : amount0 l c b * (b * c) ≤ l * Q * (b - c) := by
  unfold amount0
  rw [Nat.div_div_eq_div_mul]
  exact Nat.div_mul_le_self _ _

theorem lt_amount0 {l s b : Nat} (hs : 0 < s) (hb : 0 < b) :
    l * Q * (b - s) < (amount0 l s b + 1) * (b * s) := by
  unfold amount0
  rw [Nat.div_div_eq_div_mul, Nat.mul_comm (_ + 1)]
  exact Nat.lt_mul_div_succ _ (Nat.mul_pos hb hs)

theorem amount1_le (l a c : Nat) : amount1 l a c * Q ≤ l * (c - a) := Nat.div_mul_le_self _ _

theorem lt_amount1 (l a s : Nat) : l * (s - a) < (amount1 l a s + 1) * Q := by
  unfold amount1
  rw [Nat.mul_comm (_ + 1)]
  exact Nat.lt_mul_div_succ _ (by decide)

/-- The order of the values before rounding: the trusted price `q` clamped to the range as `c`, the pool price as `s`. -/
theorem cross {a b q s c : Nat} (hc : c = max a (min q b)) (has : a ≤ s) (hsb : s ≤ b) :
    (b - c) * s * (q * q) + (c - a) * (b * c * s) ≤ (b - s) * c * (q * q) + (s - a) * (b * c * s) := by
  have hcases : (c ≤ s ∧ q ≤ c) ∨ (s ≤ c ∧ c ≤ q) := by omega
  have hcb : c ≤ b := by omega
  have hac : a ≤ c := by omega
  rcases hcases with ⟨h, hq⟩ | ⟨h, hq⟩
  · obtain ⟨d, rfl⟩ := Nat.exists_eq_add_of_le h
    obtain ⟨n, rfl⟩ := Nat.exists_eq_add_of_le hsb
    obtain ⟨u, rfl⟩ := Nat.exists_eq_add_of_le hac
    have hqq : q * q ≤ (a + u) * (a + u + d) := Nat.mul_le_mul hq (Nat.le_trans hq (by omega))
    have key := Nat.mul_le_mul_left ((a + u + d + n) * d) hqq
    have e1 : a + u + d + n - (a + u) = d + n := by omega
    have e2 : a + u - a = u := by omega
    have e3 : a + u + d + n - (a + u + d) = n := by omega
    have e4 : a + u + d - a = u + d := by omega
    rw [e1, e2, e3, e4]
    grind
  · obtain ⟨d, rfl⟩ := Nat.exists_eq_add_of_le h
    obtain ⟨n, rfl⟩ := Nat.exists_eq_add_of_le hcb
    obtain ⟨u, rfl⟩ := Nat.exists_eq_add_of_le has
    have hqq : (a + u + d) * (a + u) ≤ q * q := Nat.mul_le_mul hq (Nat.le_trans (by omega) hq)
    have key := Nat.mul_le_mul_left ((a + u + d + n) * d) hqq
    have e1 : a + u + d + n - (a + u + d) = n := by omega
    have e2 : a + u + d - a = u + d := by omega
    have e3 : a + u + d + n - (a + u) = d + n := by omega
    have e4 : a + u - a = u := by omega
    rw [e1, e2, e3, e4]
    grind

/-- Liquidity valued at the trusted square root price `q` is worth at most the amounts it holds at any pool price `s`
inside its range, plus one unit of each token, at the price `q * q / (Q * Q)` of token0 in token1. -/
theorem position_IsWorthAtMostWhatItHolds {l a b q s c : Nat} (ha : 0 < a) (hc : c = max a (min q b)) (has : a ≤ s)
    (hsb : s ≤ b) :
    amount0 l c b * (q * q) + amount1 l a c * (Q * Q) ≤
      (amount0 l s b + 1) * (q * q) + (amount1 l a s + 1) * (Q * Q) := by
  have hs : 0 < s := by omega
  have hb : 0 < b := by omega
  have hc0 : 0 < c := by omega
  have h0 := amount0_le l c b
  have h1 := amount1_le l a c
  have h2 := Nat.le_of_lt (lt_amount0 (l := l) hs hb)
  have h3 := Nat.le_of_lt (lt_amount1 l a s)
  have hx := Nat.mul_le_mul_left (l * Q) (cross (q := q) hc has hsb)
  generalize amount0 l c b = x at *
  generalize amount1 l a c = y at *
  generalize amount0 l s b + 1 = x' at *
  generalize amount1 l a s + 1 = y' at *
  have g0 := Nat.mul_le_mul_right (s * (q * q)) h0
  have g1 := Nat.mul_le_mul_right (Q * (b * c * s)) h1
  have g2 := Nat.mul_le_mul_right (c * (q * q)) h2
  have g3 := Nat.mul_le_mul_right (Q * (b * c * s)) h3
  have hpos : 0 < b * c * s := Nat.mul_pos (Nat.mul_pos hb hc0) hs
  refine Nat.le_of_mul_le_mul_left ?_ hpos
  clear h0 h1 h2 h3 hpos hs hb hc0 hc ha has hsb
  generalize Q = u at *
  generalize b - c = d0 at *
  generalize c - a = d1 at *
  generalize b - s = d2 at *
  generalize s - a = d3 at *
  calc b * c * s * (x * (q * q) + y * (u * u)) = x * (b * c) * (s * (q * q)) + y * u * (u * (b * c * s)) := by
        clear g0 g1 g2 g3 hx; grind
    _ ≤ l * u * d0 * (s * (q * q)) + l * d1 * (u * (b * c * s)) := Nat.add_le_add g0 g1
    _ = l * u * (d0 * s * (q * q) + d1 * (b * c * s)) := by clear g0 g1 g2 g3 hx; grind
    _ ≤ l * u * (d2 * c * (q * q) + d3 * (b * c * s)) := hx
    _ = l * u * d2 * (c * (q * q)) + l * d3 * (u * (b * c * s)) := by clear g0 g1 g2 g3 hx; grind
    _ ≤ x' * (b * s) * (c * (q * q)) + y' * u * (u * (b * c * s)) := Nat.add_le_add g2 g3
    _ = b * c * s * (x' * (q * q) + y' * (u * u)) := by clear g0 g1 g2 g3 hx; grind

/-- The same at the rates `price0` and `price1` of both tokens, up to the relative rounding `e / m` of the root. -/
theorem position_IsWorthAtMostWhatItHoldsAtTheRates {l a b q s c price0 price1 m e : Nat} (ha : 0 < a)
    (hc : c = max a (min q b)) (has : a ≤ s) (hsb : s ≤ b) (hlow : q * q * price1 ≤ price0 * (Q * Q))
    (hhigh : price0 * (Q * Q) * m ≤ q * q * price1 * (m + e)) :
    (amount0 l c b * price0 + amount1 l a c * price1) * m ≤
      ((amount0 l s b + 1) * price0 + (amount1 l a s + 1) * price1) * (m + e) := by
  have h := position_IsWorthAtMostWhatItHolds (l := l) ha hc has hsb
  generalize amount0 l c b = x at *
  generalize amount1 l a c = y at *
  generalize amount0 l s b + 1 = x' at *
  generalize amount1 l a s + 1 = y' at *
  have hQ : 0 < Q * Q := by decide
  generalize Q * Q = u at *
  generalize q * q = v at *
  refine Nat.le_of_mul_le_mul_right ?_ hQ
  have h1 := Nat.mul_le_mul_left x hhigh
  have h2 := Nat.mul_le_mul_left (price1 * (m + e)) h
  have h3 := Nat.mul_le_mul_left (x' * (m + e)) hlow
  have h4 : y * price1 * u * m ≤ y * price1 * u * (m + e) := Nat.mul_le_mul_left _ (by omega)
  calc (x * price0 + y * price1) * m * u = x * (price0 * u * m) + y * price1 * u * m := by grind
    _ ≤ x * (v * price1 * (m + e)) + y * price1 * u * (m + e) := Nat.add_le_add h1 h4
    _ = price1 * (m + e) * (x * v + y * u) := by grind
    _ ≤ price1 * (m + e) * (x' * v + y' * u) := h2
    _ = x' * (m + e) * (v * price1) + y' * price1 * u * (m + e) := by grind
    _ ≤ x' * (m + e) * (price0 * u) + y' * price1 * u * (m + e) := Nat.add_le_add_right h3 _
    _ = (x' * price0 + y' * price1) * (m + e) * u := by grind

/-- The trusted root `q` of `_getSqrtPriceX96`, with `r` the root of the ratio of the rates with 28 decimals: it is at
most the root of the ratio, and the relative rounding of its square is at most `3 / r`. -/
theorem root_IsRoundedDownByAtMostThreeOverItself {price0 price1 r q : Nat} (h1 : 0 < price1) (hr : 2 ≤ r)
    (hroot : r * r ≤ price0 * 10 ^ 28 / price1) (hnext : price0 * 10 ^ 28 / price1 < (r + 1) * (r + 1))
    (hq : q = r * Q / 10 ^ 14) :
    q * q * price1 ≤ price0 * (Q * Q) ∧ price0 * (Q * Q) * r ≤ q * q * price1 * (r + 3) := by
  have a1 : r * r * price1 ≤ price0 * 10 ^ 28 := Nat.le_trans (Nat.mul_le_mul_right _ hroot) (Nat.div_mul_le_self _ _)
  have a2 : price0 * 10 ^ 28 ≤ (r + 1) * (r + 1) * price1 := Nat.le_of_lt ((Nat.div_lt_iff_lt_mul h1).mp hnext)
  have b1 : q * 10 ^ 14 ≤ r * Q := hq ▸ Nat.div_mul_le_self _ _
  have b2 : r * Q < q * 10 ^ 14 + 10 ^ 14 := by
    have := Nat.lt_mul_div_succ (r * Q) (show 0 < 10 ^ 14 by decide)
    rw [← hq] at this; omega
  have b3 : 100 * 10 ^ 14 ≤ Q := by decide
  have hT : 0 < 10 ^ 28 := by decide
  have hTT : 10 ^ 28 = 10 ^ 14 * 10 ^ 14 := by decide
  generalize 10 ^ 28 = w at *
  generalize 10 ^ 14 = t at *
  generalize Q = u at *
  subst hTT
  constructor
  · refine Nat.le_of_mul_le_mul_right ?_ hT
    calc q * q * price1 * (t * t) = q * t * (q * t) * price1 := by grind
      _ ≤ r * u * (r * u) * price1 := Nat.mul_le_mul_right _ (Nat.mul_le_mul b1 b1)
      _ = r * r * price1 * (u * u) := by grind
      _ ≤ price0 * (t * t) * (u * u) := Nat.mul_le_mul_right _ a1
      _ = price0 * (u * u) * (t * t) := by grind
  · obtain ⟨k, rfl⟩ := Nat.exists_eq_add_of_le hr
    have c1 : (100 * k + 199) * u ≤ 100 * (q * t) := by grind
    have c2 := Nat.mul_le_mul c1 c1
    have c3 : (2 + k + 1) * (2 + k + 1) * (2 + k) * 10000 ≤ (100 * k + 199) * (100 * k + 199) * (2 + k + 3) := by
      have := Nat.zero_le (k * k); grind
    refine Nat.le_of_mul_le_mul_right ?_ (Nat.mul_pos hT (show 0 < 10000 by decide))
    calc price0 * (u * u) * (2 + k) * (t * t * 10000) = price0 * (t * t) * (u * u * (2 + k) * 10000) := by grind
      _ ≤ (2 + k + 1) * (2 + k + 1) * price1 * (u * u * (2 + k) * 10000) := Nat.mul_le_mul_right _ a2
      _ = (2 + k + 1) * (2 + k + 1) * (2 + k) * 10000 * (price1 * (u * u)) := by grind
      _ ≤ (100 * k + 199) * (100 * k + 199) * (2 + k + 3) * (price1 * (u * u)) := Nat.mul_le_mul_right _ c3
      _ = (100 * k + 199) * u * ((100 * k + 199) * u) * (price1 * (2 + k + 3)) := by grind
      _ ≤ 100 * (q * t) * (100 * (q * t)) * (price1 * (2 + k + 3)) := Nat.mul_le_mul_right _ c2
      _ = q * q * price1 * (2 + k + 3) * (t * t * 10000) := by grind

/-- Fees capped at the value of the principal in one token (`DefaultUniswapV4AM` :223-241) are worth at most the
principal. -/
theorem fees_AreWorthAtMostThePrincipal {principal0 principal1 price0 price1 fee : Nat} :
    min fee (principal0 + principal1 * price1 / price0) * price0 ≤ principal0 * price0 + principal1 * price1 := by
  have h := Nat.div_mul_le_self (principal1 * price1) price0
  have h' := Nat.mul_le_mul_right price0 (Nat.min_le_right fee (principal0 + principal1 * price1 / price0))
  rw [Nat.add_mul] at h'
  omega

/-- The trusted reserves of a volatile pool have at most the product of the reserves, and are worth at most the reserves,
for a root rounded down (`AerodromePoolAM` :246-266). -/
theorem volatile_TrustedReservesAreWorthAtMostTheReserves {reserve0 reserve1 price0 price1 trusted0 trusted1 : Nat}
    (h1 : 0 < price1) (hroot : trusted0 * trusted0 ≤ price1 * (reserve0 * reserve1) / price0)
    (htrusted : trusted1 = trusted0 * price0 / price1) :
    trusted0 * trusted1 ≤ reserve0 * reserve1 ∧
      trusted0 * price0 + trusted1 * price1 ≤ reserve0 * price0 + reserve1 * price1 := by
  have a1 : trusted1 * price1 ≤ trusted0 * price0 := htrusted ▸ Nat.div_mul_le_self _ _
  have a0 : trusted0 * trusted0 * price0 ≤ price1 * (reserve0 * reserve1) :=
    Nat.le_trans (Nat.mul_le_mul_right _ hroot) (Nat.div_mul_le_self _ _)
  constructor
  · refine Nat.le_of_mul_le_mul_left ?_ h1
    have := Nat.mul_le_mul_left trusted0 a1
    grind
  · have b0 := Nat.mul_le_mul_left price0 a0
    generalize hx : reserve0 * price0 = x
    generalize hy : reserve1 * price1 = y
    generalize hz : trusted0 * price0 = z at a1
    have b1 : z * z ≤ x * y := by subst hx hy hz; grind
    have b2 : 4 * (x * y) ≤ (x + y) * (x + y) := by
      rcases Nat.le_total x y with h | h <;> obtain ⟨d, rfl⟩ := Nat.exists_eq_add_of_le h
      · have := Nat.zero_le (d * d); grind
      · have := Nat.zero_le (d * d); grind
    have b3 : z + z ≤ x + y := le_of_sq_le (by grind)
    omega

/-- The inequality of Hölder for `s ^ 4 - d ^ 4`, with `a ^ 4 - b ^ 4` as `m` and `a ^ 3 * s - b ^ 3 * d` as `v`. -/
theorem holder {a b s d m v : Int} (ha : 0 < a) (hm : m = a * a * (a * a) - b * b * (b * b)) (hm0 : 0 ≤ m)
    (hv : v = a * a * a * s - b * b * b * d) :
    (s * s * (s * s) - d * d * (d * d)) * (m * m * m) ≤ v * v * (v * v) := by
  have h1 : a * a * (s * s) * m ≤ b * b * (d * d) * m + v * v := by
    have h := sq_nonneg (a * b * (b * s - a * d))
    have e : b * b * (d * d) * m + v * v - a * a * (s * s) * m = a * b * (b * s - a * d) * (a * b * (b * s - a * d)) := by
      subst hm hv; clear h; grind
    omega
  have h0 : 0 ≤ a * a * (s * s) * m := Int.mul_nonneg (Int.mul_nonneg (sq_nonneg a) (sq_nonneg s)) hm0
  have h2 := Int.mul_le_mul_of_nonneg_left (Int.mul_le_mul h1 h1 h0 (Int.le_trans h0 h1)) hm0
  have h3 := sq_nonneg (d * d * (m * m) - b * b * (v * v))
  have ha4 : 0 < a * a * (a * a) := Int.mul_pos (Int.mul_pos ha ha) (Int.mul_pos ha ha)
  refine Int.le_of_mul_le_mul_left ?_ ha4
  have e1 : a * a * (a * a) * ((s * s * (s * s) - d * d * (d * d)) * (m * m * m)) =
      m * (a * a * (s * s) * m * (a * a * (s * s) * m)) - a * a * (a * a) * (d * d * (d * d) * (m * m * m)) := by
    clear h0 h1 h2 h3 ha4 hv hm hm0 ha; grind
  have e2 : a * a * (a * a) * (v * v * (v * v)) + a * a * (a * a) * (d * d * (d * d) * (m * m * m)) =
      m * ((b * b * (d * d) * m + v * v) * (b * b * (d * d) * m + v * v)) +
        (d * d * (m * m) - b * b * (v * v)) * (d * d * (m * m) - b * b * (v * v)) := by
    have : a * a * (a * a) = m + b * b * (b * b) := by omega
    rw [this]; clear this h0 h1 h2 h3 ha4 hv hm hm0 ha e1; grind
  omega

/-- What the trusted reserve `x` of the token with the lowest price has at most, for every ratio `t / e`. -/
theorem stable_reserve_le {x0 y0 k q t d r x e : Nat} (he : 0 < e) (hk : k = x0 * y0 / e * ((x0 * x0 + y0 * y0) / e))
    (hq : q * q ≤ k) (hd : t * (e * e + t * t) ≤ d * (e * e)) (hr : d * e ≤ r * r) (hx : x * x ≤ q * (e * e) / r) :
    x * x * (x * x) * (t * (e * e + t * t)) ≤ x0 * y0 * (x0 * x0 + y0 * y0) * (e * (e * e)) := by
  have c2 : x * x * r ≤ q * (e * e) := Nat.le_trans (Nat.mul_le_mul_right _ hx) (Nat.div_mul_le_self _ _)
  have c3 : k * (e * e) ≤ x0 * y0 * (x0 * x0 + y0 * y0) := by
    have m := Nat.mul_le_mul (Nat.div_mul_le_self (x0 * y0) e) (Nat.div_mul_le_self (x0 * x0 + y0 * y0) e)
    rw [hk]; generalize x0 * y0 / e = m0 at *; generalize (x0 * x0 + y0 * y0) / e = m1 at *; grind
  refine Nat.le_of_mul_le_mul_right ?_ he
  calc x * x * (x * x) * (t * (e * e + t * t)) * e ≤ x * x * (x * x) * (d * (e * e)) * e :=
        Nat.mul_le_mul_right _ (Nat.mul_le_mul_left _ hd)
    _ = x * x * (x * x) * (d * e) * (e * e) := by grind
    _ ≤ x * x * (x * x) * (r * r) * (e * e) := Nat.mul_le_mul_right _ (Nat.mul_le_mul_left _ hr)
    _ = x * x * r * (x * x * r) * (e * e) := by grind
    _ ≤ q * (e * e) * (q * (e * e)) * (e * e) := Nat.mul_le_mul_right _ (Nat.mul_le_mul c2 c2)
    _ = q * q * (e * e * (e * e) * (e * e)) := by grind
    _ ≤ k * (e * e * (e * e) * (e * e)) := Nat.mul_le_mul_right _ hq
    _ = k * (e * e) * (e * (e * e) * e) := by grind
    _ ≤ x0 * y0 * (x0 * x0 + y0 * y0) * (e * (e * e) * e) := Nat.mul_le_mul_right _ c3
    _ = x0 * y0 * (x0 * x0 + y0 * y0) * (e * (e * e)) * e := by grind

/-- The trusted reserves of a stable pool, in 18 decimals, have at most the invariant `x * y * (x * x + y * y)` of the
reserves, for every ratio `t` (`AerodromePoolAM` :302-373). `k` is the invariant rounded down, `q` its root rounded down,
`d` and `r` are rounded up. -/
theorem stable_TrustedReservesHaveAtMostTheInvariantOfThePool {x0 y0 k q t d r x y e : Nat} (he : 0 < e)
    (hk : k = x0 * y0 / e * ((x0 * x0 + y0 * y0) / e)) (hq : q * q ≤ k) (hd : t * (e * e + t * t) ≤ d * (e * e))
    (hr : d * e ≤ r * r) (hx : x * x ≤ q * (e * e) / r) (hy : y = x * t / e) :
    x * y * (x * x + y * y) ≤ x0 * y0 * (x0 * x0 + y0 * y0) := by
  have c0 := stable_reserve_le he hk hq hd hr hx
  have c1 : y * e ≤ x * t := hy ▸ Nat.div_mul_le_self _ _
  refine Nat.le_of_mul_le_mul_right (Nat.le_trans ?_ c0) (Nat.mul_pos he (Nat.mul_pos he he))
  calc x * y * (x * x + y * y) * (e * (e * e)) = x * (y * e) * (x * x * (e * e) + y * e * (y * e)) := by grind
    _ ≤ x * (x * t) * (x * x * (e * e) + x * t * (x * t)) :=
      Nat.mul_le_mul (Nat.mul_le_mul_left _ c1) (Nat.add_le_add_left (Nat.mul_le_mul c1 c1) _)
    _ = x * x * (x * x) * (t * (e * e + t * t)) := by grind

/-- The trusted reserves of a stable pool have the lowest value of all reserves with their invariant, at the prices
`t * (3 * e * e + t * t)` and `e * (e * e + 3 * t * t)`. -/
theorem stable_TrustedReservesHaveTheLowestValue {x0 y0 t x y e : Nat} (he : 0 < e) (hy : y = x * t / e)
    (hx : x * x * (x * x) * (t * (e * e + t * t)) ≤ x0 * y0 * (x0 * x0 + y0 * y0) * (e * (e * e))) :
    t * (3 * (e * e) + t * t) * x + e * (e * e + 3 * (t * t)) * y ≤
      t * (3 * (e * e) + t * t) * x0 + e * (e * e + 3 * (t * t)) * y0 := by
  have c1 : y * e ≤ x * t := hy ▸ Nat.div_mul_le_self _ _
  generalize hv : t * (3 * (e * e) + t * t) * x0 + e * (e * e + 3 * (t * t)) * y0 = v
  have h : 8 * (x0 * y0 * (x0 * x0 + y0 * y0)) * (8 * e * t * (e * e + t * t) * (8 * e * t * (e * e + t * t)) *
      (8 * e * t * (e * e + t * t))) ≤ 2 * v * (2 * v) * (2 * v * (2 * v)) := by
    have hi := holder (a := (e : Int) + t) (b := (e : Int) - t) (s := (x0 : Int) + y0) (d := (x0 : Int) - y0)
      (m := 8 * e * t * (e * e + t * t)) (v := 2 * v) (by omega) (by clear hx hv c1 hy; grind)
      (by exact_mod_cast Nat.zero_le _) (by rw [← hv]; push_cast; clear hx hv c1 hy; grind)
    have e1 : ((x0 : Int) + y0) * (x0 + y0) * ((x0 + y0) * (x0 + y0)) - (x0 - y0) * (x0 - y0) * ((x0 - y0) * (x0 - y0)) =
        8 * (x0 * y0 * (x0 * x0 + y0 * y0)) := by clear hi hx hv c1 hy; grind
    rw [e1] at hi
    exact_mod_cast hi
  have hm : 8 * e * t * (e * e + t * t) = 8 * e * (t * (e * e + t * t)) := by grind
  rw [hm] at h
  have hs : 4 * (t * (e * e + t * t)) * x ≤ v := by
    generalize t * (e * e + t * t) = u at *
    generalize x0 * y0 * (x0 * x0 + y0 * y0) = w at *
    clear hv c1 hy hm
    have h1 := Nat.mul_le_mul_right (8 * e * (8 * e * u * (8 * e * u) * (8 * e * u))) hx
    have h2 := Nat.mul_le_mul_left (e * e * (e * e)) h
    have h3 : 8 * e * u * x * (8 * e * u * x) * (8 * e * u * x * (8 * e * u * x)) ≤
        e * (2 * v) * (e * (2 * v)) * (e * (2 * v) * (e * (2 * v))) := by clear hx h; grind
    have h4 := le_of_sq_le (le_of_sq_le h3)
    refine Nat.le_of_mul_le_mul_left ?_ (show 0 < 2 * e by omega)
    clear h1 h2 h3 hx h; grind
  refine Nat.le_trans (Nat.le_of_mul_le_mul_right ?_ he) hs
  calc (t * (3 * (e * e) + t * t) * x + e * (e * e + 3 * (t * t)) * y) * e =
        t * (3 * (e * e) + t * t) * x * e + e * (e * e + 3 * (t * t)) * (y * e) := by clear hx h hm hs hv; grind
    _ ≤ t * (3 * (e * e) + t * t) * x * e + e * (e * e + 3 * (t * t)) * (x * t) :=
      Nat.add_le_add_left (Nat.mul_le_mul_left _ c1) _
    _ = 4 * (t * (e * e + t * t)) * x * e := by clear hx h hm hs hv; grind

/-- The same at the prices `price0` and `price1` in 18 decimals, whose ratio is at most `n / m` from that of the prices
above. -/
theorem stable_value_le {x0 y0 t x y e price0 price1 m n : Nat} (he : 0 < e) (h0 : 0 < t)
    (hy : y = x * t / e)
    (hx : x * x * (x * x) * (t * (e * e + t * t)) ≤ x0 * y0 * (x0 * x0 + y0 * y0) * (e * (e * e)))
    (hlow : price0 * (e * (e * e + 3 * (t * t))) * m ≤ price1 * (t * (3 * (e * e) + t * t)) * (m + n))
    (hhigh : price1 * (t * (3 * (e * e) + t * t)) * m ≤ price0 * (e * (e * e + 3 * (t * t))) * (m + n)) :
    (price0 * x + price1 * y) * m ≤ (price0 * x0 + price1 * y0) * (m + n) := by
  have h := stable_TrustedReservesHaveTheLowestValue he hy hx
  have hw0 : 0 < t * (3 * (e * e) + t * t) := Nat.mul_pos h0 (Nat.add_pos_right _ (Nat.mul_pos h0 h0))
  have hw1 : 0 < e * (e * e + 3 * (t * t)) := Nat.mul_pos he (Nat.add_pos_left (Nat.mul_pos he he) _)
  generalize t * (3 * (e * e) + t * t) = w0 at *
  generalize e * (e * e + 3 * (t * t)) = w1 at *
  clear hx hy h0 he
  rcases Nat.le_total (price1 * w0) (price0 * w1) with hp | hp
  · refine Nat.le_of_mul_le_mul_right ?_ hw1
    calc (price0 * x + price1 * y) * m * w1 = price0 * w1 * m * x + price1 * w1 * y * m := by clear hlow hhigh hp h; grind
      _ ≤ price1 * w0 * (m + n) * x + price1 * w1 * y * (m + n) :=
        Nat.add_le_add (Nat.mul_le_mul_right _ hlow) (Nat.mul_le_mul_left _ (Nat.le_add_right _ _))
      _ = price1 * (m + n) * (w0 * x + w1 * y) := by clear hlow hhigh hp h; grind
      _ ≤ price1 * (m + n) * (w0 * x0 + w1 * y0) := Nat.mul_le_mul_left _ h
      _ = price1 * w0 * ((m + n) * x0) + price1 * w1 * y0 * (m + n) := by clear hlow hhigh hp h; grind
      _ ≤ price0 * w1 * ((m + n) * x0) + price1 * w1 * y0 * (m + n) := Nat.add_le_add_right (Nat.mul_le_mul_right _ hp) _
      _ = (price0 * x0 + price1 * y0) * (m + n) * w1 := by clear hlow hhigh hp h; grind
  · refine Nat.le_of_mul_le_mul_right ?_ hw0
    calc (price0 * x + price1 * y) * m * w0 = price0 * w0 * x * m + price1 * w0 * m * y := by clear hlow hhigh hp h; grind
      _ ≤ price0 * w0 * x * (m + n) + price0 * w1 * (m + n) * y :=
        Nat.add_le_add (Nat.mul_le_mul_left _ (Nat.le_add_right _ _)) (Nat.mul_le_mul_right _ hhigh)
      _ = price0 * (m + n) * (w0 * x + w1 * y) := by clear hlow hhigh hp h; grind
      _ ≤ price0 * (m + n) * (w0 * x0 + w1 * y0) := Nat.mul_le_mul_left _ h
      _ = price0 * w0 * x0 * (m + n) + price0 * w1 * ((m + n) * y0) := by clear hlow hhigh hp h; grind
      _ ≤ price0 * w0 * x0 * (m + n) + price1 * w0 * ((m + n) * y0) := Nat.add_le_add_left (Nat.mul_le_mul_right _ hp) _
      _ = (price0 * x0 + price1 * y0) * (m + n) * w0 := by clear hlow hhigh hp h; grind

theorem cube_le {x y : Int} (hx : 0 ≤ x) (h : x ≤ y) : x * x * x ≤ y * y * y :=
  Int.mul_le_mul (Int.mul_le_mul h h hx (Int.le_trans hx h)) h hx (sq_nonneg y)

/-- The trusted ratio `t` of a stable pool, from the prices `p0` and `p1` in 18 decimals, with `c` the cube root rounded
down of the ratio `r` in 18 decimals: the ratio of the prices it stands for is at most that of `p0` and `p1`, and it is
at most `2 / t` below it. -/
theorem stable_TheTrustedRatioIsRoundedDownByAtMostTwoOverItself {p0 p1 r c t e : Nat} (he : 0 < e) (hp : p0 < p1)
    (hr : r = (p1 + p0) * e / (p1 - p0)) (hroot : c * c * c ≤ r * (e * e))
    (hnext : r * (e * e) < (c + 1) * (c + 1) * (c + 1)) (hc : e ≤ c) (ht : t = (c - e) * e / (c + e)) :
    p1 * (t * (3 * (e * e) + t * t)) ≤ p0 * (e * (e * e + 3 * (t * t))) ∧
      p0 * (e * (e * e + 3 * (t * t))) * t ≤ p1 * (t * (3 * (e * e) + t * t)) * (t + 2) := by
  obtain ⟨g, rfl⟩ := Nat.exists_eq_add_of_lt hp
  obtain ⟨n, rfl⟩ := Nat.exists_eq_add_of_le hc
  have e1 : p0 + g + 1 - p0 = g + 1 := by omega
  have e2 : e + n - e = n := by omega
  rw [e1] at hr
  rw [e2] at ht
  have r1 : r * (g + 1) ≤ (p0 + g + 1 + p0) * e := hr ▸ Nat.div_mul_le_self _ _
  have r2 : (p0 + g + 1 + p0) * e < (r + 1) * (g + 1) := by
    rw [hr, Nat.mul_comm (_ + 1)]; exact Nat.lt_mul_div_succ _ (by omega)
  have t1 : t * (e + n + e) ≤ n * e := ht ▸ Nat.div_mul_le_self _ _
  have t2 : n * e < (t + 1) * (e + n + e) := by
    rw [ht, Nat.mul_comm (_ + 1)]; exact Nat.lt_mul_div_succ _ (by omega)
  clear hr ht hp hc e1 e2
  constructor
  · have hte : t ≤ e := by
      refine Nat.le_of_not_lt fun hlt => ?_
      have := Nat.mul_le_mul (Nat.le_of_lt hlt) (show n ≤ e + n + e by omega)
      have h3 := Nat.mul_lt_mul_of_pos_right hlt (show 0 < e + n + e by omega)
      have h4 := Nat.mul_le_mul_left e (show n ≤ e + n + e by omega)
      rw [Nat.mul_comm n e] at t1
      omega
    obtain ⟨w, rfl⟩ := Nat.exists_eq_add_of_le hte
    have a1 : (t + w) * (t + w + t) ≤ (t + w + n) * w := by clear r1 r2 hroot hnext t2; grind
    have a2 := Nat.mul_le_mul (Nat.mul_le_mul a1 a1) a1
    have a3 := Nat.mul_le_mul_right (g + 1) hroot
    have a4 := Nat.mul_le_mul_right ((t + w) * (t + w)) r1
    have he3 : 0 < (t + w) * (t + w) * (t + w) := Nat.mul_pos (Nat.mul_pos he he) he
    have a5 : (t + w + t) * (t + w + t) * (t + w + t) * (g + 1) ≤ w * w * w * (p0 + g + 1 + p0) := by
      refine Nat.le_of_mul_le_mul_left ?_ he3
      calc (t + w) * (t + w) * (t + w) * ((t + w + t) * (t + w + t) * (t + w + t) * (g + 1)) =
            (t + w) * (t + w + t) * ((t + w) * (t + w + t)) * ((t + w) * (t + w + t)) * (g + 1) := by
            clear a1 a2 a3 a4 r1 r2 hroot hnext t1 t2; grind
        _ ≤ (t + w + n) * w * ((t + w + n) * w) * ((t + w + n) * w) * (g + 1) := Nat.mul_le_mul_right _ a2
        _ = w * w * w * ((t + w + n) * (t + w + n) * (t + w + n) * (g + 1)) := by
            clear a1 a2 a3 a4 r1 r2 hroot hnext t1 t2; grind
        _ ≤ w * w * w * (r * ((t + w) * (t + w)) * (g + 1)) := Nat.mul_le_mul_left _ a3
        _ = w * w * w * (r * (g + 1) * ((t + w) * (t + w))) := by
            clear a1 a2 a3 a4 r1 r2 hroot hnext t1 t2; grind
        _ ≤ w * w * w * ((p0 + g + 1 + p0) * (t + w) * ((t + w) * (t + w))) := Nat.mul_le_mul_left _ a4
        _ = (t + w) * (t + w) * (t + w) * (w * w * w * (p0 + g + 1 + p0)) := by
            clear a1 a2 a3 a4 r1 r2 hroot hnext t1 t2; grind
    clear a1 a2 a3 a4 r1 r2 hroot hnext t1 t2 he3 hte he
    grind
  · have b1 : (p0 + g + 1 + p0) * (e * e * e) ≤ (e + n + 2) * (e + n + 2) * (e + n + 2) * (g + 1) := by
      have h1 := Nat.mul_le_mul_right (e * e) (Nat.le_of_lt r2)
      have h2 : (r + 1) * (e * e) ≤ (e + n + 2) * (e + n + 2) * (e + n + 2) := by
        rw [Nat.succ_mul]
        clear h1 r1 r2 hroot t1 t2
        generalize r * (e * e) = z at *
        have h3 := Nat.zero_le (n * n)
        have h4 := Nat.zero_le (e * n)
        grind
      have h3 := Nat.mul_le_mul_right (g + 1) h2
      clear h2 r1 r2 hroot hnext t1 t2; grind
    have b2 : n * e + 2 * e ≤ (t + 2) * (e + n + 2 + e) := by clear b1 r1 r2 hroot hnext t1; grind
    have b3 : (p0 : Int) * (e * (e * e + 3 * ((t + 2) * (t + 2)))) ≤
        (p0 + g + 1) * ((t + 2) * (3 * (e * e) + (t + 2) * (t + 2))) := by
      have c1 : ((e : Int) + n + 2) * (e - (t + 2)) ≤ e * (e + (t + 2)) := by
        have : (n : Int) * e + 2 * e ≤ (t + 2) * (e + n + 2 + e) := by exact_mod_cast b2
        clear b1 b2 r1 r2 hroot hnext t1 t2; grind
      have c0 : ((p0 : Int) + g + 1 + p0) * (e * e * e) ≤ (e + n + 2) * (e + n + 2) * (e + n + 2) * (g + 1) := by
        exact_mod_cast b1
      have c2 : ((e : Int) - (t + 2)) * (e - (t + 2)) * (e - (t + 2)) * (p0 + g + 1 + p0) ≤
          (e + (t + 2)) * (e + (t + 2)) * (e + (t + 2)) * (g + 1) := by
        have p1 : (0 : Int) ≤ (e + (t + 2)) * (e + (t + 2)) * (e + (t + 2)) * (g + 1) := by
          exact_mod_cast Nat.zero_le ((e + (t + 2)) * (e + (t + 2)) * (e + (t + 2)) * (g + 1))
        rcases Int.le_total 0 ((e : Int) - (t + 2)) with h | h
        · have hC : (0 : Int) ≤ e + n + 2 := by omega
          have d1 := cube_le (Int.mul_nonneg hC h) c1
          have hY : 0 ≤ ((e : Int) - (t + 2)) * (e - (t + 2)) * (e - (t + 2)) := Int.mul_nonneg (Int.mul_nonneg h h) h
          have d2 := Int.mul_le_mul_of_nonneg_left c0 hY
          have d3 := Int.mul_le_mul_of_nonneg_right d1 (show (0 : Int) ≤ g + 1 by omega)
          have he3 : (0 : Int) < e * e * e := by exact_mod_cast Nat.mul_pos (Nat.mul_pos he he) he
          refine Int.le_of_mul_le_mul_left ?_ he3
          generalize (e : Int) - (t + 2) = y at *
          generalize (e : Int) + (t + 2) = x at *
          generalize (e : Int) + n + 2 = z at *
          clear c0 c1 d1 b1 b2 r1 r2 hroot hnext t1 t2 p1 hC hY h
          grind
        · refine Int.le_trans (Int.mul_nonpos_of_nonpos_of_nonneg ?_ (by omega)) p1
          exact Int.mul_nonpos_of_nonneg_of_nonpos (Int.mul_nonneg_of_nonpos_of_nonpos h h) h
      clear c0 c1 b1 b2 r1 r2 hroot hnext t1 t2
      grind
    have b4 : p0 * (e * (e * e + 3 * ((t + 2) * (t + 2)))) ≤
        (p0 + g + 1) * ((t + 2) * (3 * (e * e) + (t + 2) * (t + 2))) := by exact_mod_cast b3
    clear b1 b2 b3 r1 r2 hroot hnext t1 t2
    have hpos : 0 < e * e + 3 * ((t + 2) * (t + 2)) := Nat.add_pos_left (Nat.mul_pos he he) _
    refine Nat.le_of_mul_le_mul_right ?_ hpos
    have f1 : (3 * (e * e) + (t + 2) * (t + 2)) * (e * e + 3 * (t * t)) ≤
        (3 * (e * e) + t * t) * (e * e + 3 * ((t + 2) * (t + 2))) := by clear b4 hpos; grind
    generalize p0 + g + 1 = p at *
    calc p0 * (e * (e * e + 3 * (t * t))) * t * (e * e + 3 * ((t + 2) * (t + 2))) =
          p0 * (e * (e * e + 3 * ((t + 2) * (t + 2)))) * (t * (e * e + 3 * (t * t))) := by clear f1 b4 hpos; grind
      _ ≤ p * ((t + 2) * (3 * (e * e) + (t + 2) * (t + 2))) * (t * (e * e + 3 * (t * t))) := Nat.mul_le_mul_right _ b4
      _ = p * (t + 2) * t * ((3 * (e * e) + (t + 2) * (t + 2)) * (e * e + 3 * (t * t))) := by clear f1 b4 hpos; grind
      _ ≤ p * (t + 2) * t * ((3 * (e * e) + t * t) * (e * e + 3 * ((t + 2) * (t + 2)))) := Nat.mul_le_mul_left _ f1
      _ = p * (t * (3 * (e * e) + t * t)) * (t + 2) * (e * e + 3 * ((t + 2) * (t + 2))) := by clear f1 b4 hpos; grind

/-- The trusted reserves of a stable pool are worth at most the reserves, in 18 decimals and at the prices `p0` and `p1`
of the module, where `p0` is the lowest, up to the relative rounding `2 / t` of the trusted ratio `t`. -/
theorem stable_TrustedReservesAreWorthAtMostTheReserves {x0 y0 k q t d s x y e p0 p1 : Nat} (he : 0 < e) (h0 : 0 < t)
    (hratio : p0 = p1 ∧ t = e ∨ p0 < p1 ∧ ∃ r c, r = (p1 + p0) * e / (p1 - p0) ∧ c * c * c ≤ r * (e * e) ∧
      r * (e * e) < (c + 1) * (c + 1) * (c + 1) ∧ e ≤ c ∧ t = (c - e) * e / (c + e))
    (hk : k = x0 * y0 / e * ((x0 * x0 + y0 * y0) / e)) (hq : q * q ≤ k) (hd : t * (e * e + t * t) ≤ d * (e * e))
    (hs : d * e ≤ s * s) (hx : x * x ≤ q * (e * e) / s) (hy : y = x * t / e) :
    (p0 * x + p1 * y) * t ≤ (p0 * x0 + p1 * y0) * (t + 2) := by
  have hlevel := stable_reserve_le he hk hq hd hs hx
  rcases hratio with ⟨rfl, rfl⟩ | ⟨hp, r, c, hr, hroot, hnext, hc, ht⟩
  · have h : t * (3 * (t * t) + t * t) = t * (t * t + 3 * (t * t)) := by grind
    refine stable_value_le he h0 hy hlevel ?_ ?_ <;> rw [h] <;> exact Nat.mul_le_mul_left _ (by omega)
  · obtain ⟨hhigh, hlow⟩ := stable_TheTrustedRatioIsRoundedDownByAtMostTwoOverItself he hp hr hroot hnext hc ht
    exact stable_value_le he h0 hy hlevel hlow (Nat.mul_le_mul hhigh (by omega))

end PositionValue
