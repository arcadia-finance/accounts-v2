import Proofs.Evm

/-!
`FixedPointMathLib.cbrt` of solady (lib/solady/src/utils/FixedPointMathLib.sol:836-857) is the cube root rounded down.
The steps and `cbrt` transcribe `test/symbolic/libraries/CbrtSteps.sol`, which `prove_binding_cbrt` binds to the
library. The bounds are derived in docs/proofs/DefaultUniswapV4AM/cbrt.derivation.md.
-/

open Evm

set_option allowUnsafeReducibility true in attribute [local semireducible] Nat.add Nat.mul Nat.sub

namespace Cbrt

/-! ## Steps -/

def shiftClass (x : Nat) : Nat :=
  let r := shl 7 (lt 0xffffffffffffffffffffffffffffffff x)
  let r := or r (shl 6 (lt 0xffffffffffffffff (shr r x)))
  let r := or r (shl 5 (lt 0xffffffff (shr r x)))
  let r := or r (shl 4 (lt 0xffff (shr r x)))
  or r (shl 3 (lt 0xff (shr r x)))

def seed (x r : Nat) : Nat := div (shl (div r 3) (shl (lt 0xf (shr r x)) 0xf)) (xor 7 (mod r 3))

def newton (x z : Nat) : Nat := div (add (add (div x (mul z z)) z) z) 3

def correct (x z : Nat) : Nat := sub z (lt (div x (mul z z)) z)

/-! ## Composition -/

def cbrt (x : Nat) : Nat :=
  let z := seed x (shiftClass x)
  let z := newton x z
  let z := newton x z
  let z := newton x z
  let z := newton x z
  let z := newton x z
  let z := newton x z
  let z := newton x z
  correct x z

/-! ## Integer facts -/

theorem cube_lt {a b : Nat} (h : a * a * a < b * b * b) : a < b := by
  by_cases hc : b ≤ a
  · have := Nat.mul_le_mul (Nat.mul_le_mul hc hc) hc
    omega
  · omega

theorem exists_icbrt (n : Nat) : ∃ s, s * s * s ≤ n ∧ n < (s + 1) * (s + 1) * (s + 1) := by
  induction n with
  | zero => exact ⟨0, by decide, by decide⟩
  | succ n ih =>
    obtain ⟨s, h1, h2⟩ := ih
    by_cases h : (s + 1) * (s + 1) * (s + 1) ≤ n + 1
    · refine ⟨s + 1, h, ?_⟩
      have := Nat.mul_le_mul (Nat.mul_le_mul (Nat.le_succ (s + 1)) (Nat.le_succ (s + 1))) (Nat.le_succ (s + 1))
      have e : (s + 1 + 1) * (s + 1 + 1) * (s + 1 + 1) = (s + 1) * (s + 1) * (s + 1) + (3 * (s * s) + 9 * s + 7) := by
        grind
      omega
    · exact ⟨s, by omega, by omega⟩

/-- One Newton step from `z`, against a `u` above the root: `3 z² (z' - u) ≤ (z - u)² (2 z + u) - 1`. -/
theorem step_upper {x z u : Nat} (hx : x < u * u * u) :
    3 * ((z : Int) * z) * (((x / (z * z) + z + z) / 3 : Nat) - u) ≤
      ((z : Int) - u) * ((z : Int) - u) * (2 * z + u) - 1 := by
  have h1 : 3 * ((x / (z * z) + z + z) / 3) ≤ x / (z * z) + z + z := Nat.mul_div_le _ _
  have h2 : z * z * (x / (z * z)) ≤ x := Nat.mul_div_le _ _
  have h3 := Nat.mul_le_mul_left (z * z) h1
  generalize (x / (z * z) + z + z) / 3 = z' at *
  generalize x / (z * z) = q at *
  have h4 : (z : Int) * z * (3 * z') ≤ z * z * (q + z + z) := by exact_mod_cast h3
  have h5 : (z : Int) * z * q ≤ x := by exact_mod_cast h2
  have h6 : (x : Int) < u * u * u := by exact_mod_cast hx
  grind

/-- The step never goes below the root. -/
theorem step_lower {x z s : Nat} (hz : 0 < z) (hs : s * s * s ≤ x) : s ≤ (x / (z * z) + z + z) / 3 := by
  have hq := Nat.lt_mul_div_succ x (Nat.mul_pos hz hz)
  suffices h : 3 * s ≤ x / (z * z) + z + z by omega
  generalize x / (z * z) = q at *
  by_cases hc : 3 * s ≤ q + z + z
  · exact hc
  exfalso
  have hlt : (q : Int) + 1 ≤ 3 * s - 2 * z := by omega
  have hsq : (0 : Int) ≤ ((s : Int) - z) * ((s : Int) - z) * (s + 2 * z) := Int.mul_nonneg (sq_nonneg _) (by omega)
  have hm : (z : Int) * z * (q + 1) ≤ z * z * (3 * s - 2 * z) := Int.mul_le_mul_of_nonneg_left hlt (sq_nonneg _)
  have hq' : (x : Int) < z * z * (q + 1) := by exact_mod_cast hq
  have hs' : ((s : Int) * s * s) ≤ x := by exact_mod_cast hs
  grind

/-- A rung of the relative error: from `f ≤ (P/Q) u` to `f' ≤ (P'/Q') u`, for `P'/Q'` of at least
`P² (3 Q + 2 P) / (3 Q (Q + P)²)`. -/
theorem rung {f f' P Q P' Q' u : Int} (hf : 0 ≤ f) (hu : 0 < u) (hQ : 0 < Q) (hP : 0 ≤ P) (hQ' : 0 ≤ Q')
    (h1 : f * Q ≤ P * u) (h2 : 3 * ((u + f) * (u + f)) * f' ≤ f * f * (3 * u + 2 * f))
    (cert : P * P * (3 * Q + 2 * P) * Q' ≤ P' * (3 * Q * ((Q + P) * (Q + P)))) : f' * Q' ≤ P' * u := by
  have hQP : 0 < Q + P := by omega
  have huf : 0 < u + f := by omega
  have a : f * (Q + P) ≤ P * (u + f) := by grind
  have a0 : 0 ≤ f * (Q + P) := Int.mul_nonneg hf (by omega)
  have a1 : 0 ≤ P * (u + f) := Int.mul_nonneg hP (by omega)
  have aa : f * (Q + P) * (f * (Q + P)) ≤ P * (u + f) * (P * (u + f)) := Int.mul_le_mul a a a0 a1
  have b : (3 * u + 2 * f) * Q ≤ (3 * Q + 2 * P) * u := by grind
  have b0 : 0 ≤ (3 * u + 2 * f) * Q := Int.mul_nonneg (by omega) (by omega)
  have c := Int.mul_le_mul aa b b0 (Int.mul_nonneg a1 a1)
  have d0 : 0 ≤ (Q + P) * (Q + P) * Q := Int.mul_nonneg (sq_nonneg _) (by omega)
  have d := Int.mul_le_mul_of_nonneg_right h2 d0
  have uu : 0 < (u + f) * (u + f) := Int.mul_pos huf huf
  have key : (u + f) * (u + f) * (3 * Q * ((Q + P) * (Q + P)) * f') ≤
      (u + f) * (u + f) * (P * P * (3 * Q + 2 * P) * u) := by grind
  have e := Int.le_of_mul_le_mul_left key uu
  have e' := Int.mul_le_mul_of_nonneg_right e hQ'
  have g := Int.mul_le_mul_of_nonneg_right cert (show 0 ≤ u by omega)
  have w : 0 < 3 * Q * ((Q + P) * (Q + P)) := Int.mul_pos (by omega) (Int.mul_pos hQP hQP)
  have key2 : 3 * Q * ((Q + P) * (Q + P)) * (f' * Q') ≤ 3 * Q * ((Q + P) * (Q + P)) * (P' * u) := by grind
  exact Int.le_of_mul_le_mul_left key2 w

/-- The correction returns the root from `s` or `s + 1`. -/
theorem correct_eq {x z s : Nat} (hs1 : s * s * s ≤ x) (hs2 : x < (s + 1) * (s + 1) * (s + 1))
    (hz : z = s ∨ z = s + 1) (hs : 1 ≤ s) (hzW : z * z < W) : correct x z = s := by
  have hzz : z < W := Nat.lt_of_le_of_lt (Nat.le_mul_of_pos_left z (by omega)) hzW
  unfold correct lt div mul
  rw [Nat.mod_eq_of_lt hzW]
  rcases hz with rfl | rfl
  · have : z ≤ x / (z * z) := (Nat.le_div_iff_mul_le (Nat.mul_pos hs hs)).2 (by rw [← Nat.mul_assoc]; exact hs1)
    rw [ite_eq_right (by omega), sub_of_le (Nat.zero_le _) hzz, Nat.sub_zero]
  · have : x / ((s + 1) * (s + 1)) < s + 1 :=
      (Nat.div_lt_iff_lt_mul (Nat.mul_pos (by omega) (by omega))).2 (by rw [← Nat.mul_assoc]; exact hs2)
    rw [ite_eq_left this, sub_of_le (by omega) hzz]; omega

/-! ## The shift class -/

/-- One step adds `2^j` bits to the class when the shifted word has more than `2^j` bits, and leaves `2^j` bits. -/
theorem shift_spec {x r j : Nat} (hj : j ≤ 7) (hr : r % 2 ^ (j + 1) = 0) (hr2 : r + 2 ^ j ≤ 248)
    (hy : x / 2 ^ r < 2 ^ 2 ^ j * 2 ^ 2 ^ j) :
    (or r (shl j (lt (2 ^ 2 ^ j - 1) (shr r x))) = r ∨ or r (shl j (lt (2 ^ 2 ^ j - 1) (shr r x))) = r + 2 ^ j) ∧
      x / 2 ^ or r (shl j (lt (2 ^ 2 ^ j - 1) (shr r x))) < 2 ^ 2 ^ j ∧
      (1 ≤ x / 2 ^ r → 1 ≤ x / 2 ^ or r (shl j (lt (2 ^ 2 ^ j - 1) (shr r x)))) := by
  have hpos : 0 < 2 ^ 2 ^ j := Nat.pow_pos (by decide)
  have hK : 2 ^ j < 2 ^ (j + 1) := Nat.pow_lt_pow_right (by decide) (by omega)
  rw [shr_of_lt (show r < 256 by have := Nat.pow_pos (n := j) (show 0 < 2 by decide); omega)]
  by_cases h : 2 ^ 2 ^ j - 1 < x / 2 ^ r
  · have e : or r (shl j (lt (2 ^ 2 ^ j - 1) (x / 2 ^ r))) = r + 2 ^ j := by
      unfold lt shl Evm.or
      rw [ite_eq_left h, ite_eq_left (by omega), Nat.one_mul, Nat.mod_eq_of_lt (pow_lt_W (by omega))]
      have hd := Nat.div_add_mod r (2 ^ (j + 1))
      rw [hr, Nat.add_zero] at hd
      have := Nat.two_pow_add_eq_or_of_lt hK (r / 2 ^ (j + 1))
      rw [hd] at this
      exact this.symm
    rw [e]
    refine ⟨Or.inr rfl, ?_, ?_⟩
    · rw [Nat.pow_add, ← Nat.div_div_eq_div_mul]
      exact (Nat.div_lt_iff_lt_mul hpos).2 hy
    · intro _
      rw [Nat.pow_add, ← Nat.div_div_eq_div_mul]
      exact (Nat.le_div_iff_mul_le hpos).2 (by omega)
  · have e : or r (shl j (lt (2 ^ 2 ^ j - 1) (x / 2 ^ r))) = r := by
      unfold lt shl Evm.or
      rw [ite_eq_right h, ite_eq_left (by omega), Nat.zero_mul, Nat.zero_mod, Nat.or_zero]
    rw [e]
    exact ⟨Or.inl rfl, by omega, id⟩

theorem shiftClass_spec {x : Nat} (hx : x < W) :
    shiftClass x ≤ 248 ∧ x / 2 ^ shiftClass x < 256 ∧ (256 ≤ x → 8 ≤ shiftClass x ∧ 1 ≤ x / 2 ^ shiftClass x) := by
  have h0 : x / 2 ^ 0 = x := by simp
  have e0 : shl 7 (lt 0xffffffffffffffffffffffffffffffff x) =
      or 0 (shl 7 (lt (2 ^ 2 ^ 7 - 1) (shr 0 x))) := by
    rw [shr_of_lt (by decide), h0]; unfold Evm.or; rw [Nat.zero_or]
  obtain ⟨o1, b1, l1⟩ := shift_spec (x := x) (r := 0) (j := 7) (by decide) (by decide) (by decide)
    (by rw [h0]; exact hx)
  rw [← e0] at o1 b1 l1
  unfold shiftClass
  simp only []
  generalize shl 7 (lt 0xffffffffffffffffffffffffffffffff x) = r1 at *
  obtain ⟨o2, b2, l2⟩ := shift_spec (x := x) (r := r1) (j := 6) (by decide) (by omega) (by omega) b1
  rw [show (2 : Nat) ^ 2 ^ 6 - 1 = 0xffffffffffffffff from rfl] at o2 b2 l2
  generalize or r1 (shl 6 (lt 0xffffffffffffffff (shr r1 x))) = r2 at *
  obtain ⟨o3, b3, l3⟩ := shift_spec (x := x) (r := r2) (j := 5) (by decide) (by omega) (by omega) b2
  rw [show (2 : Nat) ^ 2 ^ 5 - 1 = 0xffffffff from rfl] at o3 b3 l3
  generalize or r2 (shl 5 (lt 0xffffffff (shr r2 x))) = r3 at *
  obtain ⟨o4, b4, l4⟩ := shift_spec (x := x) (r := r3) (j := 4) (by decide) (by omega) (by omega) b3
  rw [show (2 : Nat) ^ 2 ^ 4 - 1 = 0xffff from rfl] at o4 b4 l4
  generalize or r3 (shl 4 (lt 0xffff (shr r3 x))) = r4 at *
  obtain ⟨o5, b5, l5⟩ := shift_spec (x := x) (r := r4) (j := 3) (by decide) (by omega) (by omega) b4
  rw [show (2 : Nat) ^ 2 ^ 3 - 1 = 0xff from rfl] at o5 b5 l5
  generalize or r4 (shl 3 (lt 0xff (shr r4 x))) = r5 at *
  refine ⟨by omega, b5, fun h => ⟨?_, l5 (l4 (l3 (l2 (l1 (by rw [h0]; omega)))))⟩⟩
  by_cases hr : r5 = 0
  · rw [hr, h0] at b5
    have : x < 256 := b5
    omega
  · omega

/-! ## The seed -/

theorem seed_eq {x r : Nat} (hr : r ≤ 248) :
    seed x r = (if 15 < x / 2 ^ r then 30 else 15) * 2 ^ (r / 3) / (7 - r % 3) := by
  have hx7 : xor 7 (mod r 3) = 7 - r % 3 := by
    unfold mod Evm.xor
    rw [ite_eq_right (by decide)]
    have : r % 3 = 0 ∨ r % 3 = 1 ∨ r % 3 = 2 := by omega
    rcases this with h | h | h <;> rw [h] <;> decide
  have hK : 2 ^ (r / 3) ≤ 2 ^ 82 := Nat.pow_le_pow_right (by decide) (by omega)
  unfold seed
  rw [hx7, shr_of_lt (by omega)]
  unfold div
  congr 1
  unfold lt
  split
  · rw [show shl 1 0xf = 30 by decide]
    unfold shl
    rw [ite_eq_left (by omega), Nat.mod_eq_of_lt]
    exact Nat.lt_of_le_of_lt (Nat.mul_le_mul_left _ hK) (by decide)
  · rw [show shl 0 0xf = 15 by decide]
    unfold shl
    rw [ite_eq_left (by omega), Nat.mod_eq_of_lt]
    exact Nat.lt_of_le_of_lt (Nat.mul_le_mul_left _ hK) (by decide)

/-- The root is below `b/100 * K` for a shifted word whose upper end is at most `(b/100)³ / M`. -/
theorem root_lt {x s K M y b : Nat} (hs1 : s * s * s ≤ x) (hx : x < M * (K * K * K) * (y + 1))
    (hb : (y + 1) * M * 1000000 ≤ b * b * b) : 100 * s < b * K := by
  apply cube_lt
  have h := Nat.mul_le_mul_right (K * K * K) hb
  have e1 : 100 * s * (100 * s) * (100 * s) = 1000000 * (s * s * s) := by grind
  have e2 : b * K * (b * K) * (b * K) = b * b * b * (K * K * K) := by grind
  have e3 : (y + 1) * M * 1000000 * (K * K * K) = 1000000 * (M * (K * K * K) * (y + 1)) := by grind
  rw [e1, e2]
  omega

/-- The seed over `d` is below `43/20` of the next root for a shifted word of at least `8000 a³ / (79507 d³ M)`. -/
theorem seed_lt {x u K M y a d : Nat} (hs2 : x < u * u * u) (hx : M * (K * K * K) * y ≤ x)
    (hd : 0 < d) (ha : 8000 * (a * a * a) ≤ 79507 * (d * d * d) * M * y) : 20 * (a * K) < 43 * (d * u) := by
  apply cube_lt
  have h := Nat.mul_le_mul_right (K * K * K) ha
  have e1 : 20 * (a * K) * (20 * (a * K)) * (20 * (a * K)) = 8000 * (a * a * a) * (K * K * K) := by grind
  have e2 : 43 * (d * u) * (43 * (d * u)) * (43 * (d * u)) = 79507 * (d * d * d) * (u * u * u) := by grind
  have e3 : 79507 * (d * d * d) * M * y * (K * K * K) = 79507 * (d * d * d) * (M * (K * K * K) * y) := by grind
  have p : 0 < 79507 * (d * d * d) := Nat.mul_pos (by decide) (Nat.mul_pos (Nat.mul_pos hd hd) hd)
  have h2 := Nat.mul_lt_mul_of_pos_left (Nat.lt_of_le_of_lt hx hs2) p
  rw [e1, e2]
  omega

theorem seed_ratio {x r s : Nat} (hr : 8 ≤ r) (hy1 : 1 ≤ x / 2 ^ r) (hy2 : x / 2 ^ r < 256)
    (hs1 : s * s * s ≤ x) (hs2 : x < (s + 1) * (s + 1) * (s + 1)) :
    11 * (s + 1) ≤ 20 * ((if 15 < x / 2 ^ r then 30 else 15) * 2 ^ (r / 3) / (7 - r % 3)) ∧
      20 * ((if 15 < x / 2 ^ r then 30 else 15) * 2 ^ (r / 3) / (7 - r % 3)) ≤ 43 * (s + 1) := by
  have hpos : 0 < 2 ^ r := Nat.pow_pos (by decide)
  have hK : 4 ≤ 2 ^ (r / 3) := Nat.pow_le_pow_right (show 0 < 2 by decide) (show 2 ≤ r / 3 by omega)
  have hrK : 2 ^ r = 2 ^ (r % 3) * (2 ^ (r / 3) * 2 ^ (r / 3) * 2 ^ (r / 3)) := by
    rw [← Nat.pow_add, ← Nat.pow_add, ← Nat.pow_add]; congr 1; omega
  have hxy : 2 ^ r * (x / 2 ^ r) ≤ x := Nat.mul_div_le _ _
  have hxy2 : x < 2 ^ r * (x / 2 ^ r + 1) := Nat.lt_mul_div_succ _ hpos
  generalize x / 2 ^ r = y at *
  rw [hrK] at hxy hxy2
  generalize 2 ^ (r / 3) = K at *
  have hm : r % 3 = 0 ∨ r % 3 = 1 ∨ r % 3 = 2 := by omega
  by_cases hy : 15 < y
  · rw [ite_eq_left hy]
    rcases hm with h | h | h <;> rw [h] at hxy hxy2 ⊢
    · have A := root_lt (b := 635) hs1 hxy2 (by omega)
      have B := seed_lt (a := 30) (d := 7) hs2 hxy (by decide) (by omega)
      constructor <;> omega
    · have A := root_lt (b := 800) hs1 hxy2 (by omega)
      have B := seed_lt (a := 30) (d := 6) hs2 hxy (by decide) (by omega)
      constructor <;> omega
    · have A := root_lt (b := 1008) hs1 hxy2 (by omega)
      have B := seed_lt (a := 30) (d := 5) hs2 hxy (by decide) (by omega)
      constructor <;> omega
  · rw [ite_eq_right hy]
    rcases hm with h | h | h <;> rw [h] at hxy hxy2 ⊢
    · have A := root_lt (b := 252) hs1 hxy2 (by omega)
      have B := seed_lt (a := 15) (d := 7) hs2 hxy (by decide) (by omega)
      constructor <;> omega
    · have A := root_lt (b := 318) hs1 hxy2 (by omega)
      have B := seed_lt (a := 15) (d := 6) hs2 hxy (by decide) (by omega)
      constructor <;> omega
    · have A := root_lt (b := 400) hs1 hxy2 (by omega)
      have B := seed_lt (a := 15) (d := 5) hs2 hxy (by decide) (by omega)
      constructor <;> omega

theorem seed_cubic {z u : Nat} (h1 : 11 * u ≤ 20 * z) (h2 : 20 * z ≤ 43 * u) :
    100 * (((z : Int) - u) * ((z : Int) - u) * (2 * z + u)) ≤ 153 * ((z : Int) * z * u) := by
  have hp : (0 : Int) ≤ (20 * z - 11 * u) * (43 * u - 20 * z) * (200 * z + 87 * u) :=
    Int.mul_nonneg (Int.mul_nonneg (by omega) (by omega)) (by omega)
  have hq : (0 : Int) ≤ z * u * u := Int.mul_nonneg (Int.mul_nonneg (by omega) (by omega)) (by omega)
  have hc : (0 : Int) ≤ u * u * u := Int.mul_nonneg (Int.mul_nonneg (by omega) (by omega)) (by omega)
  grind

/-! ## The iteration -/

theorem newton_eq {x z u : Nat} (hx : x < u * u * u) (hz : 0 < z) (h1 : u ≤ 2 * z) (h2 : z ≤ 3 * u)
    (hu : u ≤ 2 ^ 86) : newton x z = (x / (z * z) + z + z) / 3 ∧ z * z < W := by
  have hzz : z * z < W := by
    have := Nat.mul_le_mul (show z ≤ 2 ^ 88 by omega) (show z ≤ 2 ^ 88 by omega)
    exact Nat.lt_of_le_of_lt this (by decide)
  have hq : x / (z * z) < 4 * u := by
    apply (Nat.div_lt_iff_lt_mul (Nat.mul_pos hz hz)).2
    have := Nat.mul_le_mul_right u (Nat.mul_le_mul h1 h1)
    have e : 2 * z * (2 * z) * u = 4 * u * (z * z) := by grind
    omega
  have hW : 2 ^ 90 < W := by decide
  refine ⟨?_, hzz⟩
  unfold newton add mul div
  rw [Nat.mod_eq_of_lt hzz, Nat.mod_eq_of_lt (show x / (z * z) + z < W by omega),
    Nat.mod_eq_of_lt (show x / (z * z) + z + z < W by omega)]

theorem first_step {x s z : Nat} (hs1 : s * s * s ≤ x) (hs2 : x < (s + 1) * (s + 1) * (s + 1))
    (hu : s + 1 ≤ 2 ^ 86) (h1 : 11 * (s + 1) ≤ 20 * z) (h2 : 20 * z ≤ 43 * (s + 1)) :
    s ≤ newton x z ∧ ((newton x z : Int) - (s + 1)) * 100 ≤ 51 * (s + 1) := by
  have hz : 0 < z := by omega
  rw [(newton_eq hs2 hz (by omega) (by omega) hu).1]
  refine ⟨step_lower hz hs1, ?_⟩
  have hup := step_upper (z := z) (u := s + 1) hs2
  have hc := seed_cubic h1 h2
  generalize (x / (z * z) + z + z) / 3 = z' at *
  push_cast at hup hc
  have hzz : (0 : Int) < z * z := Int.mul_pos (by omega) (by omega)
  have key : (z : Int) * z * (3 * (((z' : Int) - (s + 1)) * 100)) ≤ z * z * (3 * (51 * (s + 1))) := by grind
  have := Int.le_of_mul_le_mul_left key hzz
  omega

theorem next_step {x s z P Q P' Q' : Nat} (hs1 : s * s * s ≤ x) (hs2 : x < (s + 1) * (s + 1) * (s + 1))
    (hs : 2 ≤ s) (hu : s + 1 ≤ 2 ^ 86) (hz : s ≤ z) (hPQ : P ≤ Q) (hQ : 0 < Q)
    (hf : ((z : Int) - (s + 1)) * Q ≤ P * (s + 1))
    (cert : P * P * (3 * Q + 2 * P) * Q' ≤ P' * (3 * Q * ((Q + P) * (Q + P)))) :
    s ≤ newton x z ∧ ((newton x z : Int) - (s + 1)) * Q' ≤ P' * (s + 1) := by
  have hz2 : z ≤ 2 * (s + 1) := by
    have : ((z : Int) - (s + 1)) * Q ≤ (s + 1) * Q := by
      have := Int.mul_le_mul_of_nonneg_right (show (P : Int) ≤ Q by omega) (show (0 : Int) ≤ s + 1 by omega)
      grind
    have := Int.le_of_mul_le_mul_right this (by omega)
    omega
  rw [(newton_eq hs2 (by omega) (by omega) (by omega) hu).1]
  refine ⟨step_lower (by omega) hs1, ?_⟩
  have hup := step_upper (z := z) (u := s + 1) hs2
  generalize (x / (z * z) + z + z) / 3 = z' at *
  push_cast at hup
  by_cases hf0 : (0 : Int) ≤ (z : Int) - (s + 1)
  · refine rung (f := (z : Int) - (s + 1)) (P := P) (Q := Q) hf0 (by omega) (by omega) (by omega) (by omega) hf ?_
      (by exact_mod_cast cert)
    have e : (s : Int) + 1 + ((z : Int) - (s + 1)) = z := by omega
    rw [e]
    have e2 : 3 * ((s : Int) + 1) + 2 * ((z : Int) - (s + 1)) = 2 * z + (s + 1) := by omega
    rw [e2]
    omega
  · have hzs : (z : Int) = s := by omega
    rw [hzs] at hup
    have h0 : (z' : Int) - (s + 1) ≤ 0 := by
      by_cases h : (z' : Int) - (s + 1) ≤ 0
      · exact h
      · have a : (s : Int) * s * 1 ≤ s * s * ((z' : Int) - (s + 1)) :=
          Int.mul_le_mul_of_nonneg_left (by omega) (sq_nonneg _)
        have b : 2 * (s : Int) ≤ s * s := Int.mul_le_mul_of_nonneg_right (by omega) (by omega)
        grind
    have a := Int.mul_le_mul_of_nonneg_right h0 (show (0 : Int) ≤ Q' by omega)
    have b : (0 : Int) ≤ P' * (s + 1) := Int.mul_nonneg (by omega) (by omega)
    omega

/-! ## The specification -/

theorem small : ∀ x, x < 256 → cbrt x * cbrt x * cbrt x ≤ x ∧ x < (cbrt x + 1) * (cbrt x + 1) * (cbrt x + 1) := by
  decide +kernel

theorem cbrt_IsTheRootRoundedDown {x : Nat} (hx : x < W) :
    cbrt x * cbrt x * cbrt x ≤ x ∧ x < (cbrt x + 1) * (cbrt x + 1) * (cbrt x + 1) := by
  by_cases hsmall : x < 256
  · exact small x hsmall
  obtain ⟨s, hs1, hs2⟩ := exists_icbrt x
  suffices h : cbrt x = s by rw [h]; exact ⟨hs1, hs2⟩
  obtain ⟨hr248, hy2, hy⟩ := shiftClass_spec hx
  obtain ⟨hr8, hy1⟩ := hy (by omega)
  have hs6 : 6 ≤ s := by
    have := cube_lt (a := 6) (b := s + 1) (by omega)
    omega
  have hu : s + 1 ≤ 2 ^ 86 := by
    have h : s * s * s < 2 ^ 86 * 2 ^ 86 * 2 ^ 86 :=
      Nat.lt_of_le_of_lt hs1 (Nat.lt_of_lt_of_le hx (by decide +kernel))
    exact cube_lt h
  unfold cbrt
  simp only []
  generalize shiftClass x = r at *
  rw [seed_eq hr248]
  obtain ⟨h1, h2⟩ := seed_ratio hr8 hy1 hy2 hs1 hs2
  generalize (if 15 < x / 2 ^ r then 30 else 15) * 2 ^ (r / 3) / (7 - r % 3) = z0 at *
  obtain ⟨a1, b1⟩ := first_step hs1 hs2 hu h1 h2
  generalize newton x z0 = z1 at *
  obtain ⟨a2, b2⟩ := next_step (P := 51) (Q := 100) (P' := 16) (Q' := 100) hs1 hs2 (by omega) hu a1 (by decide)
    (by decide) b1 (by decide)
  generalize newton x z1 = z2 at *
  obtain ⟨a3, b3⟩ := next_step (P' := 22) (Q' := 10 ^ 3) hs1 hs2 (by omega) hu a2 (by decide) (by decide) b2 (by decide)
  generalize newton x z2 = z3 at *
  obtain ⟨a4, b4⟩ := next_step (P' := 48) (Q' := 10 ^ 5) hs1 hs2 (by omega) hu a3 (by decide) (by decide) b3 (by decide)
  generalize newton x z3 = z4 at *
  obtain ⟨a5, b5⟩ := next_step (P' := 24) (Q' := 10 ^ 8) hs1 hs2 (by omega) hu a4 (by decide) (by decide) b4 (by decide)
  generalize newton x z4 = z5 at *
  obtain ⟨a6, b6⟩ := next_step (P' := 6) (Q' := 10 ^ 14) hs1 hs2 (by omega) hu a5 (by decide) (by decide) b5 (by decide)
  generalize newton x z5 = z6 at *
  obtain ⟨a7, b7⟩ := next_step (P' := 1) (Q' := 2 ^ 87) hs1 hs2 (by omega) hu a6 (by decide) (by decide) b6 (by decide)
  generalize newton x z6 = z7 at *
  have h7 : z7 = s ∨ z7 = s + 1 := by omega
  refine correct_eq hs1 hs2 h7 (by omega) ?_
  have := Nat.mul_le_mul (show z7 ≤ 2 ^ 87 by omega) (show z7 ≤ 2 ^ 87 by omega)
  exact Nat.lt_of_le_of_lt this (by decide)

end Cbrt
