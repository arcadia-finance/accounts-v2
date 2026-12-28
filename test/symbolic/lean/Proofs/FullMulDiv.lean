import Proofs.Evm

/-!
`FixedPointMathLib.fullMulDivUnchecked` of solady (lib/solady/src/utils/FixedPointMathLib.sol:521-545) is the quotient
of the 512-bit product, for a divisor above zero and a quotient that fits a word. The steps transcribe
`test/symbolic/libraries/CbrtSteps.sol`, which `prove_binding_fullMulDivUnchecked` binds to the library.
-/

open Evm

namespace FullMulDiv

/-! ## Steps -/

def highWord (x y : Nat) : Nat :=
  let z := mul x y
  let mm := mulmod x y (Evm.not 0)
  sub mm (add z (lt mm z))

def lowestBit (d : Nat) : Nat := and d (sub 0 d)

def invert (d inv : Nat) : Nat := mul inv (sub 2 (mul d inv))

def inverse (d : Nat) : Nat :=
  let inv := xor 2 (mul 3 d)
  let inv := invert d inv
  let inv := invert d inv
  let inv := invert d inv
  let inv := invert d inv
  invert d inv

/-- Divides the exact product, high word `p1` less the borrow and low word `z` less `r`, by the power of two `t`. -/
def shiftOut (p1 z r t : Nat) : Nat := or (mul (sub p1 (gt r z)) (add (div (sub 0 t) t) 1)) (div (sub z r) t)

/-! ## Composition -/

def fullMulDivUnchecked (x y d : Nat) : Nat :=
  let t := lowestBit d
  let odd := div d t
  let inv := inverse odd
  mul (shiftOut (highWord x y) (mul x y) (mulmod x y d) t) (mul (sub 2 (mul odd inv)) inv)

/-! ## The high word -/

theorem highWord_eq {x y : Nat} (hx : x < W) (hy : y < W) : highWord x y = x * y / W := by
  have hN : x * y ≤ (W - 1) * (W - 1) := Nat.mul_le_mul (by omega) (by omega)
  unfold highWord mulmod mul Evm.not
  simp only []
  generalize x * y = N at *
  have hdm := Nat.div_add_mod N W
  have hz := Nat.mod_lt N W_pos
  have hp : N / W ≤ W - 2 := by
    have : N / W < W - 1 := (Nat.div_lt_iff_lt_mul W_pos).2 (Nat.lt_of_le_of_lt hN (by decide))
    omega
  generalize N / W = p at *
  generalize N % W = z at *
  have hmm : N % (W - 1 - 0) = (p + z) % (W - 1) := by
    rw [Nat.sub_zero, show N = p + z + (W - 1) * p by
      have : W * p = (W - 1) * p + p := by rw [← Nat.succ_mul]; rfl
      omega, Nat.add_mul_mod_self_left]
  have hW : 2 < W := by decide
  rw [ite_eq_right (by omega), hmm]
  by_cases h : p + z < W - 1
  · rw [Nat.mod_eq_of_lt h]
    unfold lt add
    rw [ite_eq_right (by omega), Nat.add_zero, Nat.mod_eq_of_lt hz, sub_of_le (by omega) (by omega)]
    omega
  · have e : (p + z) % (W - 1) = p + z - (W - 1) := by
      rw [Nat.mod_eq_sub_mod (by omega), Nat.mod_eq_of_lt (by omega)]
    rw [e]
    unfold lt
    rw [ite_eq_left (by omega)]
    by_cases hz1 : z = W - 1
    · have : add z 1 = 0 := by
        unfold add; rw [hz1, show W - 1 + 1 = W from rfl, Nat.mod_self]
      rw [this, sub_of_le (Nat.zero_le _) (by omega)]
      omega
    · unfold add sub
      rw [Nat.mod_eq_of_lt (show z + 1 < W by omega), Nat.mod_eq_of_lt (by omega)]
      omega

/-! ## The power of two -/

theorem exists_odd {d : Nat} (hd : 0 < d) : ∃ k o, d = 2 ^ k * o ∧ o % 2 = 1 := by
  induction d using Nat.strongRecOn with
  | _ d ih =>
    by_cases h : d % 2 = 1
    · exact ⟨0, d, by simp, h⟩
    · obtain ⟨k, o, h1, h2⟩ := ih (d / 2) (by omega) (by omega)
      refine ⟨k + 1, o, ?_, h2⟩
      rw [Nat.pow_succ, Nat.mul_right_comm, ← h1]
      omega

theorem odd_and_complement {o n : Nat} (ho : o % 2 = 1) (hn : o < 2 ^ (n + 1)) : o &&& (2 ^ (n + 1) - o) = 1 := by
  apply Nat.eq_of_testBit_eq
  intro i
  rw [Nat.testBit_and]
  have hp : 2 ^ (n + 1) = 2 * 2 ^ n := by rw [Nat.pow_succ, Nat.mul_comm]
  cases i with
  | zero =>
    rw [Nat.testBit_zero, Nat.testBit_zero, Nat.testBit_zero]
    have : (2 ^ (n + 1) - o) % 2 = 1 := by omega
    simp [ho, this]
  | succ i =>
    rw [Nat.testBit_succ, Nat.testBit_succ, Nat.testBit_succ]
    have : (2 ^ (n + 1) - o) / 2 = 2 ^ n - (o / 2 + 1) := by omega
    rw [this, Nat.testBit_two_pow_sub_succ (by omega)]
    cases (o / 2).testBit i <;> simp

theorem lowestBit_eq {k o : Nat} (ho : o % 2 = 1) (hd : 2 ^ k * o < W) :
    lowestBit (2 ^ k * o) = 2 ^ k ∧ k < 256 := by
  have hpos : 0 < 2 ^ k := Nat.pow_pos (by decide)
  have hk : k < 256 := by
    by_cases h : 256 ≤ k
    · have a := Nat.pow_le_pow_right (show 0 < 2 by decide) h
      have b := Nat.le_mul_of_pos_right (2 ^ k) (show 0 < o by omega)
      unfold W at hd
      omega
    · omega
  have hW : W = 2 ^ k * 2 ^ (255 - k + 1) := by
    rw [← Nat.pow_add, show k + (255 - k + 1) = 256 by omega]; rfl
  have hoW : o < 2 ^ (255 - k + 1) := by
    rw [hW] at hd; exact Nat.lt_of_mul_lt_mul_left hd
  refine ⟨?_, hk⟩
  have hs : sub 0 (2 ^ k * o) = 2 ^ k * (2 ^ (255 - k + 1) - o) := by
    have : 0 < 2 ^ k * o := Nat.mul_pos hpos (by omega)
    unfold sub
    rw [Nat.zero_add, Nat.mod_eq_of_lt (by omega), Nat.mul_sub, ← hW]
  unfold lowestBit Evm.and
  rw [hs]
  apply Nat.eq_of_testBit_eq
  intro i
  rw [Nat.testBit_and, Nat.testBit_two_pow_mul, Nat.testBit_two_pow_mul]
  have h1 := congrArg (fun m => m.testBit (i - k)) (odd_and_complement ho hoW)
  simp only [Nat.testBit_and] at h1
  rw [show 2 ^ k = 2 ^ k * 1 by omega, Nat.testBit_two_pow_mul, ← h1]
  cases decide (i ≥ k) <;> simp

/-! ## The inverse of the odd part -/

theorem mul_dvd (a b : Nat) : (W : Int) ∣ (mul a b : Int) - a * b := by
  unfold mul
  have := Nat.div_add_mod (a * b) W
  refine ⟨-((a * b / W : Nat) : Int), ?_⟩
  have h : ((W * (a * b / W) + a * b % W : Nat) : Int) = (a * b : Nat) := by exact_mod_cast this
  push_cast at h ⊢
  grind

theorem sub_dvd {a b : Nat} (hb : b ≤ W) : (W : Int) ∣ (sub a b : Int) - (a - b) := by
  unfold sub
  have := Nat.div_add_mod (a + (W - b)) W
  refine ⟨1 - ((a + (W - b)) / W : Nat), ?_⟩
  have h : ((W * ((a + (W - b)) / W) + (a + (W - b)) % W : Nat) : Int) = (a + (W - b) : Nat) := by exact_mod_cast this
  have e : ((a + (W - b) : Nat) : Int) = a + (W - b) := by omega
  rw [e] at h
  push_cast at h ⊢
  grind

theorem mul_lt (a b : Nat) : mul a b < W := Nat.mod_lt _ W_pos

/-- One step doubles the number of correct bits. -/
theorem invert_dvd {o inv b : Nat} (hb : 2 * b ≤ 256) (h : ((2 ^ b : Nat) : Int) ∣ o * inv - 1) :
    ((2 ^ (2 * b) : Nat) : Int) ∣ o * (invert o inv : Nat) - 1 := by
  have hW : ((2 ^ (2 * b) : Nat) : Int) ∣ (W : Int) := by
    refine ⟨((2 ^ (256 - 2 * b) : Nat) : Int), ?_⟩
    rw [← Int.natCast_mul, ← Nat.pow_add, show 2 * b + (256 - 2 * b) = 256 by omega]; rfl
  obtain ⟨c1, e1⟩ := mul_dvd o inv
  obtain ⟨c2, e2⟩ := sub_dvd (a := 2) (Nat.le_of_lt (mul_lt o inv))
  obtain ⟨c3, e3⟩ := mul_dvd inv (sub 2 (mul o inv))
  obtain ⟨m, em⟩ := h
  obtain ⟨w, ew⟩ := hW
  unfold invert
  generalize mul inv (sub 2 (mul o inv)) = i' at *
  generalize sub 2 (mul o inv) = s at *
  generalize mul o inv = p at *
  have ep : ((2 ^ (2 * b) : Nat) : Int) = ((2 ^ b : Nat) : Int) * ((2 ^ b : Nat) : Int) := by
    rw [← Int.natCast_mul, ← Nat.pow_add]; congr 2; omega
  rw [ep] at ew ⊢
  generalize ((2 ^ b : Nat) : Int) = B at *
  generalize (W : Int) = V at *
  refine ⟨w * (o * c3 + o * inv * (c2 - c1)) - m * m, ?_⟩
  have hp : (p : Int) = o * inv + V * c1 := by omega
  have hs : (s : Int) = 2 - (o * inv + V * c1) + V * c2 := by push_cast at e2; omega
  have hi : (i' : Int) = inv * (2 - (o * inv + V * c1) + V * c2) + V * c3 := by rw [← hs]; omega
  have key : (o : Int) * (inv * (2 - (o * inv + V * c1) + V * c2) + V * c3) - 1 =
      V * (o * c3 + o * inv * (c2 - c1)) - (o * inv - 1) * (o * inv - 1) := by grind
  rw [hi, key, em, ew]
  grind

theorem seed_dvd {o : Nat} (ho : o % 2 = 1) : ((2 ^ 4 : Nat) : Int) ∣ o * (xor 2 (mul 3 o) : Nat) - 1 := by
  have h16 : xor 2 (mul 3 o) % 16 = (2 ^^^ (3 * (o % 16) % 16)) % 16 := by
    unfold Evm.xor mul
    have a := Nat.xor_mod_two_pow (a := 2) (b := 3 * o % W) (n := 4)
    have b := Nat.xor_mod_two_pow (a := 2) (b := 3 * (o % 16) % 16) (n := 4)
    rw [show (2 : Nat) ^ 4 = 16 from rfl] at a b
    have c : 3 * o % 16 = 3 * (o % 16) % 16 := by omega
    rw [a, b, Nat.mod_mod_of_dvd _ (show 16 ∣ W by decide), Nat.mod_mod, c]
  generalize xor 2 (mul 3 o) = i at *
  have hm : o * i % 16 = 1 := by
    rw [Nat.mul_mod, h16]
    have h : o % 16 < 16 := Nat.mod_lt _ (by decide)
    have hodd : o % 16 % 2 = 1 := by omega
    clear h16
    generalize o % 16 = m at *
    revert m
    decide
  have := Nat.div_add_mod (o * i) 16
  refine ⟨((o * i / 16 : Nat) : Int), ?_⟩
  have h : ((16 * (o * i / 16) + o * i % 16 : Nat) : Int) = (o * i : Nat) := by exact_mod_cast this
  rw [hm] at h
  push_cast at h ⊢
  omega

theorem inverse_mod {o : Nat} (ho : o % 2 = 1) : o * mul (sub 2 (mul o (inverse o))) (inverse o) % W = 1 := by
  have h4 := seed_dvd ho
  have h8 := invert_dvd (b := 4) (by decide) h4
  have h16 := invert_dvd (b := 8) (by decide) h8
  have h32 := invert_dvd (b := 16) (by decide) h16
  have h64 := invert_dvd (b := 32) (by decide) h32
  have h128 := invert_dvd (b := 64) (by decide) h64
  have h256 := invert_dvd (b := 128) (by decide) h128
  have e : mul (sub 2 (mul o (inverse o))) (inverse o) = invert o (inverse o) := by
    unfold invert mul; rw [Nat.mul_comm]
  rw [e]
  have h : ((2 ^ (2 * 128) : Nat) : Int) ∣ o * (invert o (inverse o) : Nat) - 1 := h256
  generalize invert o (inverse o) = i at *
  obtain ⟨c, hc⟩ := h
  have hW : ((2 ^ (2 * 128) : Nat) : Int) = (W : Int) := rfl
  rw [hW] at hc
  have hcast : ((o * i : Nat) : Int) = 1 + W * c := by push_cast; omega
  have : ((o * i % W : Nat) : Int) = 1 := by
    rw [Int.natCast_emod, hcast, Int.add_mul_emod_self_left]; rfl
  omega

/-! ## The quotient -/

theorem flip_eq {k : Nat} (hk : k < 256) (n : Nat) :
    mul n (add (div (sub 0 (2 ^ k)) (2 ^ k)) 1) = 2 ^ (256 - k) * (n % 2 ^ k) := by
  have hpos : 0 < 2 ^ k := Nat.pow_pos (by decide)
  have hW : W = 2 ^ k * 2 ^ (256 - k) := by rw [← Nat.pow_add, show k + (256 - k) = 256 by omega]; rfl
  have hkW : 2 ^ k < W := pow_lt_W hk
  have hq : 0 < 2 ^ (256 - k) := Nat.pow_pos (by decide)
  have hs : div (sub 0 (2 ^ k)) (2 ^ k) = 2 ^ (256 - k) - 1 := by
    unfold sub div
    rw [Nat.zero_add, Nat.mod_eq_of_lt (by omega)]
    have : W - 2 ^ k = 2 ^ k * (2 ^ (256 - k) - 1) := by rw [Nat.mul_sub, ← hW, Nat.mul_one]
    rw [this, Nat.mul_div_cancel_left _ hpos]
  rw [hs]
  have hf : mul n (add (2 ^ (256 - k) - 1) 1) = n * 2 ^ (256 - k) % W := by
    unfold mul add
    rw [show 2 ^ (256 - k) - 1 + 1 = 2 ^ (256 - k) by omega, Nat.mul_mod n (2 ^ (256 - k) % W), Nat.mod_mod,
      ← Nat.mul_mod]
  rw [hf, Nat.mul_comm n, show W = 2 ^ (256 - k) * 2 ^ k by rw [Nat.mul_comm, ← hW], Nat.mul_mod_mul_left]

/-- The power of two leaves the exact product, modulo a word. -/
theorem shiftOut_eq {N q o k : Nat} (hk : k < 256) (hr : N % (2 ^ k * o) < W) (hN : N / W < W)
    (hq : q = N / (2 ^ k * o)) : shiftOut (N / W) (N % W) (N % (2 ^ k * o)) (2 ^ k) % W = q * o % W := by
  have hpos : 0 < 2 ^ k := Nat.pow_pos (by decide)
  have hW : W = 2 ^ (256 - k) * 2 ^ k := by rw [← Nat.pow_add, show 256 - k + k = 256 by omega]; rfl
  have hdm := Nat.div_add_mod N W
  have hz := Nat.mod_lt N W_pos
  have hdq := Nat.div_add_mod N (2 ^ k * o)
  rw [← hq] at hdq
  generalize N % (2 ^ k * o) = r at *
  generalize N / W = p at *
  generalize N % W = z at *
  have hexact : ∃ n1 n0, sub p (gt r z) = n1 ∧ sub z r = n0 ∧ n0 < W ∧ W * n1 + n0 = 2 ^ k * (q * o) := by
    have e : 2 ^ k * o * q = 2 ^ k * (q * o) := by rw [Nat.mul_assoc, Nat.mul_comm o q]
    rw [e] at hdq
    by_cases h : r ≤ z
    · refine ⟨p, z - r, ?_, sub_of_le h hz, by omega, by omega⟩
      unfold gt
      rw [ite_eq_right (by omega), sub_of_le (Nat.zero_le _) hN, Nat.sub_zero]
    · have hp1 : 1 ≤ p := by
        by_cases h0 : p = 0
        · subst h0; omega
        · omega
      have hWp : W * p = W * (p - 1) + W := by
        rw [← Nat.mul_succ]; congr 1; omega
      refine ⟨p - 1, z + (W - r), ?_, ?_, by omega, by omega⟩
      · unfold gt
        rw [ite_eq_left (by omega), sub_of_le hp1 hN]
      · unfold sub
        exact Nat.mod_eq_of_lt (by omega)
  obtain ⟨n1, n0, h1, h0, hn0, hsum⟩ := hexact
  unfold shiftOut
  rw [h1, h0, flip_eq hk]
  unfold div Evm.or
  have hlow : n0 / 2 ^ k < 2 ^ (256 - k) := (Nat.div_lt_iff_lt_mul hpos).2 (by rw [← hW]; exact hn0)
  rw [← Nat.two_pow_add_eq_or_of_lt hlow]
  have hqo : q * o = 2 ^ (256 - k) * n1 + n0 / 2 ^ k := by
    have a : q * o = (W * n1 + n0) / 2 ^ k := by rw [hsum, Nat.mul_div_cancel_left _ hpos]
    rw [a, hW, show 2 ^ (256 - k) * 2 ^ k * n1 = 2 ^ k * (2 ^ (256 - k) * n1) by
      rw [Nat.mul_comm (2 ^ (256 - k)) (2 ^ k), Nat.mul_assoc], Nat.mul_add_div hpos]
  rw [hqo]
  have hn1 := Nat.div_add_mod n1 (2 ^ k)
  have hsplit : 2 ^ (256 - k) * n1 + n0 / 2 ^ k =
      2 ^ (256 - k) * (n1 % 2 ^ k) + n0 / 2 ^ k + W * (n1 / 2 ^ k) := by
    have : 2 ^ (256 - k) * n1 = 2 ^ (256 - k) * (2 ^ k * (n1 / 2 ^ k)) + 2 ^ (256 - k) * (n1 % 2 ^ k) := by
      rw [← Nat.mul_add, hn1]
    rw [this, ← Nat.mul_assoc, ← hW]
    omega
  rw [hsplit, Nat.add_mul_mod_self_left]

theorem fullMulDivUnchecked_IsTheQuotient {x y d : Nat} (hx : x < W) (hy : y < W) (hd : 0 < d) (hdW : d < W)
    (hq : x * y / d < W) : fullMulDivUnchecked x y d = x * y / d := by
  obtain ⟨k, o, rfl, ho⟩ := exists_odd hd
  obtain ⟨hl, hk⟩ := lowestBit_eq ho hdW
  have hpos : 0 < 2 ^ k := Nat.pow_pos (by decide)
  have hN : x * y / W < W := by
    apply (Nat.div_lt_iff_lt_mul W_pos).2
    exact Nat.lt_of_le_of_lt (Nat.mul_le_mul_left x (Nat.le_of_lt hy)) (Nat.mul_lt_mul_of_pos_right hx W_pos)
  have hr : x * y % (2 ^ k * o) < W := Nat.lt_trans (Nat.mod_lt _ hd) hdW
  unfold fullMulDivUnchecked
  simp only []
  rw [hl, highWord_eq hx hy]
  have hodd : div (2 ^ k * o) (2 ^ k) = o := by unfold div; exact Nat.mul_div_cancel_left _ hpos
  have hm : mulmod x y (2 ^ k * o) = x * y % (2 ^ k * o) := by unfold mulmod; rw [ite_eq_right (by omega)]
  rw [hodd, hm, show mul x y = x * y % W from rfl]
  have hs := shiftOut_eq hk hr hN rfl
  have hi := inverse_mod ho
  generalize shiftOut (x * y / W) (x * y % W) (x * y % (2 ^ k * o)) (2 ^ k) = S at *
  generalize mul (sub 2 (mul o (inverse o))) (inverse o) = i at *
  generalize x * y / (2 ^ k * o) = q at *
  unfold mul
  rw [Nat.mul_mod, hs, ← Nat.mul_mod, Nat.mul_assoc, Nat.mul_mod, hi, Nat.mul_one, Nat.mod_mod, Nat.mod_eq_of_lt hq]

end FullMulDiv
