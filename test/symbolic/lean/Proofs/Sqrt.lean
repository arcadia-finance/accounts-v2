import Proofs.Evm

/-!
`FixedPointMathLib.sqrt` of solmate (lib/solmate/src/utils/FixedPointMathLib.sol:164-226) is the square root rounded
down. The steps and `sqrt` transcribe `test/symbolic/libraries/SqrtSteps.sol`, which `prove_binding_sqrt` binds to the
library.
-/

open Evm

set_option allowUnsafeReducibility true in attribute [local semireducible] Nat.add Nat.mul Nat.sub

namespace Sqrt

/-! ## Steps -/

/-- Shifts the word by `k` bits and the seed by `half` bits when the word is at least the limit. -/
def shrink (limit k half : Nat) (p : Nat × Nat) : Nat × Nat :=
  if iszero (lt p.1 limit) = 0 then p else (shr k p.1, shl half p.2)

def shrunk (x : Nat) : Nat × Nat :=
  let p := shrink 0x10000000000000000000000000000000000 128 64 (x, 181)
  let p := shrink 0x1000000000000000000 64 32 p
  let p := shrink 0x10000000000 32 16 p
  shrink 0x1000000 16 8 p

def seed (x : Nat) : Nat := shr 18 (mul (shrunk x).2 (add (shrunk x).1 65536))

def babylonian (x z : Nat) : Nat := shr 1 (add z (div x z))

def correct (x z : Nat) : Nat := sub z (lt (div x z) z)

/-! ## Composition -/

def sqrt (x : Nat) : Nat :=
  let z := seed x
  let z := babylonian x z
  let z := babylonian x z
  let z := babylonian x z
  let z := babylonian x z
  let z := babylonian x z
  let z := babylonian x z
  let z := babylonian x z
  correct x z

/-! ## Integer facts -/

theorem exists_isqrt (n : Nat) : ∃ s, s * s ≤ n ∧ n < (s + 1) * (s + 1) := by
  induction n with
  | zero => exact ⟨0, by decide, by decide⟩
  | succ n ih =>
    obtain ⟨s, h1, h2⟩ := ih
    by_cases h : (s + 1) * (s + 1) ≤ n + 1
    · exact ⟨s + 1, h, by grind⟩
    · exact ⟨s, by omega, by omega⟩

/-- One Babylonian step from `z`, against `u = s + 1`: `2 z (z' − u) ≤ (z − u)² − 1`. -/
theorem step_upper {x z u : Nat} (hx : x < u * u) :
    2 * (z : Int) * (((z + x / z) / 2 : Nat) - u) ≤ ((z : Int) - u) * ((z : Int) - u) - 1 := by
  have h1 : 2 * ((z + x / z) / 2) ≤ z + x / z := Nat.mul_div_le _ _
  have h2 : z * (x / z) ≤ x := Nat.mul_div_le _ _
  have h3 : z * (2 * ((z + x / z) / 2)) ≤ z * (z + x / z) := Nat.mul_le_mul_left _ h1
  generalize (z + x / z) / 2 = z' at *
  generalize x / z = q at *
  have h4 : (z : Int) * (2 * z') ≤ z * (z + q) := by exact_mod_cast h3
  have h5 : (z : Int) * q ≤ x := by exact_mod_cast h2
  have h6 : (x : Int) < u * u := by exact_mod_cast hx
  grind

/-- The step never goes below the root: `s ≤ (z + x/z)/2`. -/
theorem step_lower {x z s : Nat} (hz : 0 < z) (hs : s * s ≤ x) : s ≤ (z + x / z) / 2 := by
  have hq := Nat.lt_mul_div_succ x hz
  suffices h : 2 * s ≤ z + x / z by omega
  generalize x / z = q at *
  by_cases hc : 2 * s ≤ z + q
  · exact hc
  exfalso
  have hlt : (q : Int) + 1 ≤ 2 * s - z := by omega
  have hsq : (0 : Int) ≤ ((s : Int) - z) * ((s : Int) - z) := sq_nonneg _
  have hm : (z : Int) * (q + 1) ≤ z * (2 * s - z) := Int.mul_le_mul_of_nonneg_left hlt (by omega)
  have hq' : (x : Int) < z * (q + 1) := by exact_mod_cast hq
  have hs' : ((s : Int) * s) ≤ x := by exact_mod_cast hs
  grind

/-- A rung of the relative error: from `f ≤ (P/Q) u` to `f' ≤ (P²/(2Q(Q+P))) u`. -/
theorem rung {f f' P Q u : Int} (hf : 0 ≤ f) (hu : 0 < u) (hQ : 0 < Q) (hP : 0 ≤ P) (h1 : f * Q ≤ P * u)
    (h2 : 2 * (u + f) * f' ≤ f * f - 1) : f' * (2 * Q * (Q + P)) ≤ P * P * u := by
  have hfQ : 0 ≤ f * Q := Int.mul_nonneg hf (by omega)
  have hPu : 0 ≤ P * u := Int.mul_nonneg hP (by omega)
  have hfP : 0 ≤ f * P := Int.mul_nonneg hf hP
  have hQQP : 0 ≤ Q * (Q + P) := Int.mul_nonneg (by omega) (by omega)
  have a : f * Q * (f * Q) ≤ P * u * (P * u) := Int.mul_le_mul h1 h1 hfQ hPu
  have b : f * Q * (f * P) ≤ P * u * (f * P) := Int.mul_le_mul_of_nonneg_right h1 hfP
  have c : 2 * (u + f) * f' * (Q * (Q + P)) ≤ (f * f - 1) * (Q * (Q + P)) :=
    Int.mul_le_mul_of_nonneg_right h2 hQQP
  have key : (u + f) * (f' * (2 * Q * (Q + P))) ≤ (u + f) * (P * P * u) := by grind
  exact Int.le_of_mul_le_mul_left key (by omega)

/-- The correction returns the root from `s` or `s + 1`. -/
theorem correct_eq {x z s : Nat} (hs1 : s * s ≤ x) (hs2 : x < (s + 1) * (s + 1))
    (hz : z = s ∨ z = s + 1) (hzW : z < W) : correct x z = s := by
  unfold correct lt div
  rcases hz with rfl | rfl
  · by_cases hz0 : z = 0
    · subst hz0; simp [sub]
    · have : z ≤ x / z := (Nat.le_div_iff_mul_le (Nat.pos_of_ne_zero hz0)).2 hs1
      rw [ite_eq_right (by omega), sub_of_le (Nat.zero_le _) hzW, Nat.sub_zero]
  · have : x / (s + 1) < s + 1 := (Nat.div_lt_iff_lt_mul (by omega)).2 hs2
    rw [ite_eq_left this, sub_of_le (by omega) hzW]; omega


/-! ## The seed -/

theorem cert_upper {t : Nat} (h1 : 16 ≤ t) (h2 : t ≤ 4095) :
    18100 * (t * t + 2 * t + 65536) ≤ 75759616 * t := by
  have e : (0 : Int) ≤ ((t : Int) - 16) * (4095 - t) := Int.mul_nonneg (by omega) (by omega)
  have : (18100 * (t * t + 2 * t + 65536) : Int) ≤ 75759616 * t := by grind
  omega

theorem cert_lower (t : Nat) : 262144000 + 90701824 * (t + 1) ≤ 181000 * (t * t + 65536) := by
  have e := sq_nonneg (362000 * (t : Int) - 90701824)
  have : (262144000 + 90701824 * (t + 1) : Int) ≤ 181000 * (t * t + 65536) := by grind
  omega

theorem seed_ratio {x r s : Nat} (hr : r % 16 = 0) (hy1 : 256 ≤ x / 2 ^ r) (hy2 : x / 2 ^ r < 2 ^ 24)
    (hs1 : s * s ≤ x) (hs2 : x < (s + 1) * (s + 1)) :
    346 * (s + 1) ≤ 1000 * (181 * 2 ^ (r / 2) * (x / 2 ^ r + 65536) / 2 ^ 18) ∧
      100 * (181 * 2 ^ (r / 2) * (x / 2 ^ r + 65536) / 2 ^ 18) ≤ 289 * (s + 1) := by
  have hKK : 2 ^ (r / 2) * 2 ^ (r / 2) = 2 ^ r := by rw [← Nat.pow_add]; congr 1; omega
  have hK : 1 ≤ 2 ^ (r / 2) := Nat.one_le_two_pow
  have hpos : 0 < 2 ^ r := Nat.pow_pos (by decide)
  have hxy : 2 ^ r * (x / 2 ^ r) ≤ x := Nat.mul_div_le _ _
  have hxy2 : x < 2 ^ r * (x / 2 ^ r + 1) := Nat.lt_mul_div_succ _ hpos
  rw [show (2 : Nat) ^ 18 = 262144 from rfl, show (2 : Nat) ^ 24 = 16777216 from rfl] at *
  generalize x / 2 ^ r = y at *
  rw [← hKK] at hxy hxy2
  generalize 2 ^ (r / 2) = K at *
  obtain ⟨t, ht1, ht2⟩ := exists_isqrt y
  have htl : 16 ≤ t := by
    by_cases h : t ≤ 15
    · have := Nat.mul_le_mul (Nat.add_le_add_right h 1) (Nat.add_le_add_right h 1); omega
    · omega
  have htu : t ≤ 4095 := by
    by_cases h : 4096 ≤ t
    · have := Nat.mul_le_mul h h; omega
    · omega
  have hKt : K * t ≤ s := by
    by_cases h : s + 1 ≤ K * t
    · have a := Nat.mul_le_mul h h
      have b : K * t * (K * t) = K * K * (t * t) := by rw [Nat.mul_mul_mul_comm]
      have c := Nat.mul_le_mul_left (K * K) ht1
      omega
    · omega
  have hst : s + 1 ≤ K * (t + 1) := by
    by_cases h : K * (t + 1) ≤ s
    · have a := Nat.mul_le_mul h h
      have b : K * (t + 1) * (K * (t + 1)) = K * K * ((t + 1) * (t + 1)) := by rw [Nat.mul_mul_mul_comm]
      have c := Nat.mul_le_mul_left (K * K) (show y + 1 ≤ (t + 1) * (t + 1) from ht2)
      omega
    · omega
  have hz1 := Nat.div_mul_le_self (181 * K * (y + 65536)) 262144
  have hz2 := Nat.lt_mul_div_succ (181 * K * (y + 65536)) (b := 262144) (by decide)
  generalize 181 * K * (y + 65536) / 262144 = z1 at *
  have cu := cert_upper htl htu
  have cl := cert_lower t
  have kcu := Nat.mul_le_mul_left K cu
  have kcl := Nat.mul_le_mul_left K cl
  have kyu := Nat.mul_le_mul_left K (show y + 1 ≤ (t + 1) * (t + 1) from ht2)
  have kt1 := Nat.mul_le_mul_left K ht1
  have e1 : K * (18100 * (t * t + 2 * t + 65536)) = 18100 * (K * (t * t)) + 36200 * (K * t) + 1186201600 * K := by
    grind
  have e2 : K * (75759616 * t) = 75759616 * (K * t) := by grind
  have e3 : K * (y + 1) = K * y + K := by grind
  have e4 : K * ((t + 1) * (t + 1)) = K * (t * t) + 2 * (K * t) + K := by grind
  have e5 : 181 * K * (y + 65536) = 181 * (K * y) + 11862016 * K := by grind
  have e6 : K * (262144000 + 90701824 * (t + 1)) = 352845824 * K + 90701824 * (K * t) := by grind
  have e7 : K * (181000 * (t * t + 65536)) = 181000 * (K * (t * t)) + 11862016000 * K := by grind
  have e8 : K * (t + 1) = K * t + K := by grind
  rw [e1, e2] at kcu
  rw [e6, e7] at kcl
  rw [e3, e4] at kyu
  rw [e5] at hz1 hz2
  rw [e8] at hst
  constructor
  · omega
  · omega


theorem seed_quadratic {z u : Nat} (h1 : 346 * u ≤ 1000 * z) (h2 : 100 * z ≤ 289 * u) :
    50 * (((z : Int) - u) * ((z : Int) - u)) ≤ 62 * ((z : Int) * u) := by
  have hp : (0 : Int) ≤ (1000 * z - 346 * u) * (289 * u - 100 * z) := Int.mul_nonneg (by omega) (by omega)
  have hq : (0 : Int) ≤ u * (400 * z - 6 * u) := Int.mul_nonneg (by omega) (by omega)
  have e1 : ((1000 : Int) * z - 346 * u) * (289 * u - 100 * z) = 323600 * (z * u) - 100000 * (z * z) - 99994 * (u * u) := by
    grind
  have e2 : (u : Int) * (400 * z - 6 * u) = 400 * (z * u) - 6 * (u * u) := by grind
  have e3 : ((z : Int) - u) * ((z : Int) - u) = z * z - 2 * (z * u) + u * u := by grind
  rw [e1] at hp
  rw [e2] at hq
  rw [e3]
  omega

/-! ## Opcode readings -/

theorem small_mul_pow_lt_W {k n : Nat} (hk : k ≤ 2 ^ 8) (hn : n ≤ 247) : k * 2 ^ n < W := by
  have : k * 2 ^ n ≤ 2 ^ 8 * 2 ^ n := Nat.mul_le_mul_right _ hk
  rw [← Nat.pow_add] at this
  exact Nat.lt_of_le_of_lt this (pow_lt_W (by omega))

theorem babylonian_eq {x z : Nat} (hsum : z + x / z < W) : babylonian x z = (z + x / z) / 2 := by
  unfold babylonian add div
  rw [Nat.mod_eq_of_lt hsum, shr_of_lt (by decide)]

/-- One shift keeps the word at `x / 2^r` and the seed at `181 * 2^(r/2)`, and halves the bound on the exponent. -/
theorem shrink_spec {x r k : Nat} (hr : r % 2 = 0) (hk : k % 2 = 0) (hrk : r + k ≤ 240)
    (hy : x / 2 ^ r < 2 ^ (2 * k) * 2 ^ 8) (h256 : 256 ≤ x → 256 ≤ x / 2 ^ r) :
    ∃ r', (r' = r ∨ r' = r + k) ∧
      shrink (2 ^ (k + 8)) k (k / 2) (x / 2 ^ r, 181 * 2 ^ (r / 2)) = (x / 2 ^ r', 181 * 2 ^ (r' / 2)) ∧
      x / 2 ^ r' < 2 ^ (k + 8) ∧ (256 ≤ x → 256 ≤ x / 2 ^ r') := by
  unfold shrink lt iszero
  by_cases h : x / 2 ^ r < 2 ^ (k + 8)
  · exact ⟨r, Or.inl rfl, by simp [h], h, h256⟩
  refine ⟨r + k, Or.inr rfl, ?_, ?_, ?_⟩
  · have hz : 181 * 2 ^ (r / 2) * 2 ^ (k / 2) = 181 * 2 ^ ((r + k) / 2) := by
      rw [Nat.mul_assoc, ← Nat.pow_add]; congr 2; omega
    have hzW : 181 * 2 ^ ((r + k) / 2) < W := small_mul_pow_lt_W (by decide) (by omega)
    simp only [h, ite_false, ite_true, Nat.one_ne_zero, shr_of_lt (show k < 256 by omega)]
    rw [Nat.div_div_eq_div_mul, ← Nat.pow_add]
    simp only [shl, show k / 2 < 256 by omega, ite_true]
    rw [hz, Nat.mod_eq_of_lt hzW]
  · rw [Nat.pow_add, ← Nat.div_div_eq_div_mul]
    apply (Nat.div_lt_iff_lt_mul (Nat.pow_pos (by decide))).2
    exact Nat.lt_of_lt_of_eq hy (by rw [← Nat.pow_add, ← Nat.pow_add]; congr 1; omega)
  · intro _
    rw [Nat.pow_add, ← Nat.div_div_eq_div_mul]
    apply (Nat.le_div_iff_mul_le (Nat.pow_pos (by decide))).2
    have : 2 ^ (k + 8) = 256 * 2 ^ k := by rw [Nat.pow_add, Nat.mul_comm]
    omega

/-- The shifts take a multiple of 16 bits, and leave 9 to 24 bits of a word of at least 256. -/
theorem shrunk_spec {x : Nat} (hx : x < W) :
    ∃ r, r % 16 = 0 ∧ r ≤ 240 ∧ shrunk x = (x / 2 ^ r, 181 * 2 ^ (r / 2)) ∧ x / 2 ^ r < 2 ^ 24 ∧
      (256 ≤ x → 256 ≤ x / 2 ^ r) := by
  have h0 : x / 2 ^ 0 = x := by simp
  obtain ⟨r1, o1, e1, b1, l1⟩ := shrink_spec (x := x) (r := 0) (k := 128) (by decide) (by decide) (by decide)
    (by rw [h0]; exact Nat.lt_of_lt_of_le hx (Nat.le_mul_of_pos_right _ (by decide))) (by rw [h0]; exact id)
  obtain ⟨r2, o2, e2, b2, l2⟩ := shrink_spec (x := x) (r := r1) (k := 64) (by omega) (by decide) (by omega) b1 l1
  obtain ⟨r3, o3, e3, b3, l3⟩ := shrink_spec (x := x) (r := r2) (k := 32) (by omega) (by decide) (by omega) b2 l2
  obtain ⟨r4, o4, e4, b4, l4⟩ := shrink_spec (x := x) (r := r3) (k := 16) (by omega) (by decide) (by omega) b3 l3
  refine ⟨r4, by omega, by omega, ?_, b4, l4⟩
  rw [h0] at e1
  unfold shrunk
  simp only []
  rw [show (0x10000000000000000000000000000000000 : Nat) = 2 ^ (128 + 8) from rfl,
    show (0x1000000000000000000 : Nat) = 2 ^ (64 + 8) from rfl,
    show (0x10000000000 : Nat) = 2 ^ (32 + 8) from rfl, show (0x1000000 : Nat) = 2 ^ (16 + 8) from rfl]
  rw [show (181 : Nat) = 181 * 2 ^ (0 / 2) from rfl, show (64 : Nat) = 128 / 2 from rfl] at *
  simp only [Nat.reduceDiv, Nat.reduceAdd, Nat.reducePow, Nat.reduceMul] at *
  rw [e1, e2, e3, e4]

theorem seed_eq {x r : Nat} (hr : r ≤ 240) (hy : x / 2 ^ r < 2 ^ 24)
    (hs : shrunk x = (x / 2 ^ r, 181 * 2 ^ (r / 2))) :
    seed x = 181 * 2 ^ (r / 2) * (x / 2 ^ r + 65536) / 2 ^ 18 := by
  have hK : 2 ^ (r / 2) ≤ 2 ^ 120 := Nat.pow_le_pow_right (by decide) (by omega)
  have h2 : x / 2 ^ r + 65536 < W := Nat.lt_trans (by omega : x / 2 ^ r + 65536 < 2 ^ 25)
    (pow_lt_W (by decide))
  have h3 : 181 * 2 ^ (r / 2) * (x / 2 ^ r + 65536) < W := by
    have : 181 * 2 ^ (r / 2) * (x / 2 ^ r + 65536) ≤ 181 * 2 ^ 120 * 2 ^ 25 :=
      Nat.mul_le_mul (Nat.mul_le_mul_left _ hK) (by omega)
    rw [show 181 * 2 ^ 120 * 2 ^ 25 = 181 * 2 ^ 145 by rw [Nat.mul_assoc, ← Nat.pow_add]] at this
    exact Nat.lt_of_le_of_lt this (small_mul_pow_lt_W (by decide) (by decide))
  unfold seed
  rw [hs]
  simp only []
  unfold add mul
  rw [Nat.mod_eq_of_lt h2, Nat.mod_eq_of_lt h3, shr_of_lt (by decide)]

/-! ## The iteration -/

theorem div_le_s_add_two {x s z : Nat} (hs : 1 ≤ s) (hz : s ≤ z) (hx : x < (s + 1) * (s + 1)) :
    x / z ≤ s + 2 := by
  have h1 : x / z ≤ x / s := Nat.div_le_div_left hz hs
  have h2 : x / s < s + 3 := by
    apply (Nat.div_lt_iff_lt_mul hs).2
    have : (s + 1) * (s + 1) ≤ (s + 3) * s := by grind
    omega
  omega

theorem first_step {x s z : Nat} (hs1 : s * s ≤ x) (hs2 : x < (s + 1) * (s + 1)) (hu : s + 1 ≤ 2 ^ 128)
    (h1 : 346 * (s + 1) ≤ 1000 * z) (h2 : 100 * z ≤ 289 * (s + 1)) :
    s ≤ babylonian x z ∧ ((babylonian x z : Int) - (s + 1)) * 50 ≤ 31 * (s + 1) := by
  have hz : 0 < z := by omega
  have hdiv : x / z < 3 * (s + 1) := by
    apply (Nat.div_lt_iff_lt_mul hz).2
    have : (s + 1) * (s + 1) ≤ 3 * (s + 1) * z := by
      have := Nat.mul_le_mul_left (s + 1) (show s + 1 ≤ 3 * z by omega)
      grind
    omega
  have hsum : z + x / z < W := by
    have : z + x / z < 6 * 2 ^ 128 := by omega
    exact Nat.lt_trans this (small_mul_pow_lt_W (by decide) (by decide))
  rw [babylonian_eq hsum]
  refine ⟨step_lower hz hs1, ?_⟩
  have hup := step_upper (z := z) (u := s + 1) hs2
  have hq := seed_quadratic h1 h2
  generalize (z + x / z) / 2 = z' at *
  have key : (z : Int) * (100 * ((z' : Int) - (s + 1))) < z * (62 * (s + 1)) := by
    have e : (z : Int) * (100 * ((z' : Int) - (s + 1))) = 50 * (2 * z * ((z' : Int) - (s + 1))) := by grind
    have e2 : (z : Int) * (62 * (s + 1)) = 62 * (z * (s + 1)) := by grind
    rw [e, e2]
    push_cast at hup hq
    omega
  have := Int.lt_of_mul_lt_mul_left key (by omega)
  omega

theorem next_step {x s z P Q : Nat} (hs1 : s * s ≤ x) (hs2 : x < (s + 1) * (s + 1)) (hs : 16 ≤ s)
    (hu : s + 1 ≤ 2 ^ 128) (hz : s ≤ z) (hPQ : P ≤ Q) (hQ : 0 < Q)
    (hf : ((z : Int) - (s + 1)) * Q ≤ P * (s + 1)) :
    s ≤ babylonian x z ∧
      ((babylonian x z : Int) - (s + 1)) * ((2 * Q * (Q + P) : Nat) : Int) ≤ ((P * P : Nat) : Int) * (s + 1) := by
  have hz0 : 0 < z := by omega
  have hz2 : z ≤ 2 * (s + 1) := by
    have : ((z : Int) - (s + 1)) * Q ≤ (s + 1) * Q := by
      have := Int.mul_le_mul_of_nonneg_right (show (P : Int) ≤ Q by omega) (show (0 : Int) ≤ s + 1 by omega)
      grind
    have := Int.le_of_mul_le_mul_right this (by omega)
    omega
  have hsum : z + x / z < W := by
    have := div_le_s_add_two (by omega) hz hs2
    have : z + x / z < 4 * 2 ^ 128 := by omega
    exact Nat.lt_trans this (small_mul_pow_lt_W (by decide) (by decide))
  rw [babylonian_eq hsum]
  refine ⟨step_lower hz0 hs1, ?_⟩
  have hup := step_upper (z := z) (u := s + 1) hs2
  generalize (z + x / z) / 2 = z' at *
  by_cases hf0 : (0 : Int) ≤ (z : Int) - (s + 1)
  · have := rung (f := (z : Int) - (s + 1)) (f' := (z' : Int) - (s + 1)) (P := P) (Q := Q) (u := s + 1) hf0
      (by omega) (by omega) (by omega) (by push_cast; exact hf)
      (by have e : (s : Int) + 1 + ((z : Int) - (s + 1)) = z := by omega
          rw [e]; push_cast at hup; exact hup)
    push_cast at this ⊢
    exact this
  · have hzs : (z : Int) = s := by omega
    have : 2 * (z : Int) * ((z' : Int) - (s + 1)) ≤ 0 := by
      push_cast at hup; rw [hzs] at hup ⊢; grind
    have : (z' : Int) - (s + 1) ≤ 0 := by
      by_cases h : (z' : Int) - (s + 1) ≤ 0
      · exact h
      · have := Int.mul_pos (show (0 : Int) < 2 * z by omega) (show (0 : Int) < (z' : Int) - (s + 1) by omega)
        omega
    have h0 : (0 : Int) ≤ P * P * (s + 1) :=
      Int.mul_nonneg (Int.mul_nonneg (by omega) (by omega)) (by omega)
    have hQ' : (0 : Int) ≤ 2 * Q * (Q + P) := Int.mul_nonneg (by omega) (by omega)
    have := Int.mul_le_mul_of_nonneg_right this hQ'
    push_cast
    omega


theorem final_step {x s z P Q : Nat} (hs1 : s * s ≤ x) (hs2 : x < (s + 1) * (s + 1)) (hs : 16 ≤ s)
    (hu : s + 1 ≤ 2 ^ 128) (hz : s ≤ z) (hPQ : P ≤ Q) (hQ : 0 < Q)
    (hf : ((z : Int) - (s + 1)) * Q ≤ P * (s + 1)) (hfin : P * P * 2 ^ 128 ≤ 2 * (Q * Q)) :
    babylonian x z = s ∨ babylonian x z = s + 1 := by
  have hz0 : 0 < z := by omega
  have hz2 : z ≤ 2 * (s + 1) := by
    have : ((z : Int) - (s + 1)) * Q ≤ (s + 1) * Q := by
      have := Int.mul_le_mul_of_nonneg_right (show (P : Int) ≤ Q by omega) (show (0 : Int) ≤ s + 1 by omega)
      grind
    have := Int.le_of_mul_le_mul_right this (by omega)
    omega
  have hsum : z + x / z < W := by
    have := div_le_s_add_two (by omega) hz hs2
    have : z + x / z < 4 * 2 ^ 128 := by omega
    exact Nat.lt_trans this (small_mul_pow_lt_W (by decide) (by decide))
  rw [babylonian_eq hsum]
  have hlow := step_lower hz0 hs1
  have hup := step_upper (z := z) (u := s + 1) hs2
  generalize (z + x / z) / 2 = z' at *
  suffices h : (z' : Int) ≤ s + 1 by omega
  push_cast at hup
  generalize hf' : (z : Int) - (s + 1) = f at hup hf
  have hzf : (z : Int) = s + 1 + f := by omega
  by_cases hf0 : f ≤ 0
  · have hf1 : f = 0 ∨ f = -1 := by omega
    have hff : f * f ≤ 1 := by rcases hf1 with rfl | rfl <;> decide
    have : 2 * (z : Int) * ((z' : Int) - (s + 1)) ≤ 0 := by omega
    by_cases h : (z' : Int) - (s + 1) ≤ 0
    · omega
    · have := Int.mul_pos (show (0 : Int) < 2 * z by omega) (show (0 : Int) < (z' : Int) - (s + 1) by omega)
      omega
  · have hfQ : (0 : Int) ≤ f * Q := Int.mul_nonneg (by omega) (by omega)
    have hsq := Int.mul_le_mul hf hf hfQ (Int.mul_nonneg (by omega) (by omega))
    have hfinI : ((P : Int) * P) * 2 ^ 128 ≤ 2 * (Q * Q) := by exact_mod_cast hfin
    have hPP : (0 : Int) ≤ P * P := Int.mul_nonneg (by omega) (by omega)
    have hu' : (s : Int) + 1 ≤ 2 ^ 128 := by exact_mod_cast hu
    have m1 := Int.mul_le_mul_of_nonneg_left hu' hPP
    have m2 := Int.mul_le_mul_of_nonneg_left (Int.le_trans m1 hfinI) (show (0 : Int) ≤ s + 1 by omega)
    have key : ((Q : Int) * Q) * (f * f) ≤ ((Q : Int) * Q) * (2 * (s + 1)) := by grind
    have hQQ : (0 : Int) < Q * Q := Int.mul_pos (by omega) (by omega)
    have hff := Int.le_of_mul_le_mul_left key hQQ
    have hlt : 2 * (z : Int) * ((z' : Int) - (s + 1)) < 2 * (z : Int) * 1 := by omega
    have := Int.lt_of_mul_lt_mul_left hlt (by omega)
    omega

/-! ## The specification -/

theorem small : ∀ x, x < 256 → sqrt x * sqrt x ≤ x ∧ x < (sqrt x + 1) * (sqrt x + 1) := by decide +kernel

theorem sqrt_IsTheRootRoundedDown {x : Nat} (hx : x < W) :
    sqrt x * sqrt x ≤ x ∧ x < (sqrt x + 1) * (sqrt x + 1) := by
  by_cases hsmall : x < 256
  · exact small x hsmall
  obtain ⟨s, hs1, hs2⟩ := exists_isqrt x
  suffices h : sqrt x = s by rw [h]; exact ⟨hs1, hs2⟩
  obtain ⟨r, hr16, hr240, hsh, hy2, hy⟩ := shrunk_spec hx
  have hy1 := hy (by omega)
  have hs16 : 16 ≤ s := by
    by_cases h : s ≤ 15
    · have := Nat.mul_le_mul (Nat.add_le_add_right h 1) (Nat.add_le_add_right h 1); omega
    · omega
  have hu : s + 1 ≤ 2 ^ 128 := by
    by_cases h : 2 ^ 128 ≤ s
    · have := Nat.mul_le_mul h h
      rw [show 2 ^ 128 * 2 ^ 128 = W from rfl] at this
      omega
    · omega
  unfold sqrt
  simp only []
  rw [seed_eq hr240 hy2 hsh]
  obtain ⟨h1, h2⟩ := seed_ratio hr16 hy1 hy2 hs1 hs2
  generalize 181 * 2 ^ (r / 2) * (x / 2 ^ r + 65536) / 2 ^ 18 = z1 at *
  obtain ⟨a2, b2⟩ := first_step hs1 hs2 hu h1 h2
  generalize babylonian x z1 = z2 at *
  obtain ⟨a3, b3⟩ := next_step (P := 31) (Q := 50) hs1 hs2 hs16 hu a2 (by decide) (by decide) b2
  generalize babylonian x z2 = z3 at *
  obtain ⟨a4, b4⟩ := next_step hs1 hs2 hs16 hu a3 (by decide +kernel) (by decide +kernel) b3
  generalize babylonian x z3 = z4 at *
  obtain ⟨a5, b5⟩ := next_step hs1 hs2 hs16 hu a4 (by decide +kernel) (by decide +kernel) b4
  generalize babylonian x z4 = z5 at *
  obtain ⟨a6, b6⟩ := next_step hs1 hs2 hs16 hu a5 (by decide +kernel) (by decide +kernel) b5
  generalize babylonian x z5 = z6 at *
  obtain ⟨a7, b7⟩ := next_step hs1 hs2 hs16 hu a6 (by decide +kernel) (by decide +kernel) b6
  generalize babylonian x z6 = z7 at *
  have h8 := final_step hs1 hs2 hs16 hu a7 (by decide +kernel) (by decide +kernel) b7 (by decide +kernel)
  generalize babylonian x z7 = z8 at *
  have hz8W : z8 < W := by
    have : z8 ≤ 2 ^ 128 := by omega
    exact Nat.lt_of_le_of_lt this (pow_lt_W (by decide))
  exact correct_eq hs1 hs2 h8 hz8W

theorem sqrt_IsBelowTwoPow128 {x : Nat} (hx : x < W) : sqrt x < 2 ^ 128 := by
  have h := (sqrt_IsTheRootRoundedDown hx).1
  by_cases hc : 2 ^ 128 ≤ sqrt x
  · have := Nat.mul_le_mul hc hc
    rw [show 2 ^ 128 * 2 ^ 128 = W from rfl] at this
    omega
  · omega

end Sqrt
