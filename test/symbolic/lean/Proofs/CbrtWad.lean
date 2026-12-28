import Proofs.Cbrt
import Proofs.FullMulDiv

/-!
`FixedPointMathLib.cbrtWad` of solady (lib/solady/src/utils/FixedPointMathLib.sol:875-899) is the cube root of
`x * 10^36` rounded down. The steps and `cbrtWad` transcribe `test/symbolic/libraries/CbrtSteps.sol`, which
`prove_binding_cbrtWad` binds to the library. The bounds are derived in
docs/proofs/DefaultUniswapV4AM/cbrt.derivation.md.
-/

open Evm

set_option allowUnsafeReducibility true in attribute [local semireducible] Nat.add Nat.mul Nat.sub

namespace CbrtWad

/-! ## Steps -/

def newtonWad (x z : Nat) : Nat :=
  div (add (add (FullMulDiv.fullMulDivUnchecked x (10 ^ 36) (mul z z)) z) z) 3

def modulus (x : Nat) : Nat :=
  if shr 229 x = 0 then (if shr 199 x = 0 then mul x (10 ^ 17) else mul x (10 ^ 8))
  else if shr 249 x = 0 then mul x 100 else x

def correctWad (x z : Nat) : Nat :=
  let p := modulus x
  let t := mulmod (mul z z) z p
  sub z (gt (lt t (shr 1 p)) (iszero t))

/-! ## Composition -/

def cbrtWad (x : Nat) : Nat :=
  if x ≤ div (W - 1) (10 ^ 36) then Cbrt.cbrt (mul x (10 ^ 36))
  else correctWad x (newtonWad x (mul (add 1 (Cbrt.cbrt x)) (10 ^ 12)))

/-! ## The Newton step -/

theorem cube_lt_cube {a b : Nat} (h : a < b) : a * a * a < b * b * b := by
  have h1 : a * a ≤ b * b := Nat.mul_le_mul (by omega) (by omega)
  have h2 : a * a * a ≤ b * b * a := Nat.mul_le_mul_right a h1
  have h3 : b * b * a < b * b * b := Nat.mul_lt_mul_of_pos_left h (Nat.mul_pos (by omega) (by omega))
  omega

/-- The step from a start at most `10^12` above the root ends at the root or one above it. -/
theorem newtonWad_spec {x z s : Nat} (hx : x < W) (hs1 : s * s * s ≤ x * 10 ^ 36)
    (hs2 : x * 10 ^ 36 < (s + 1) * (s + 1) * (s + 1)) (h1 : s + 1 ≤ z) (h2 : z ≤ s + 10 ^ 12) (h3 : 10 ^ 24 ≤ z)
    (h4 : z < 2 ^ 127) : newtonWad x z = s ∨ newtonWad x z = s + 1 := by
  have hzz : z * z < W := by
    have := Nat.mul_le_mul (Nat.le_of_lt h4) (Nat.le_of_lt h4)
    exact Nat.lt_of_le_of_lt this (by decide)
  have hpos : 0 < z * z := Nat.mul_pos (by omega) (by omega)
  have hq : x * 10 ^ 36 / (z * z) < z := by
    apply (Nat.div_lt_iff_lt_mul hpos).2
    have := Nat.mul_le_mul (Nat.mul_le_mul h1 h1) h1
    rw [← Nat.mul_assoc]
    omega
  have hW : 2 ^ 129 < W := by decide
  have e : newtonWad x z = (x * 10 ^ 36 / (z * z) + z + z) / 3 := by
    unfold newtonWad
    rw [show mul z z = z * z from Nat.mod_eq_of_lt hzz,
      FullMulDiv.fullMulDivUnchecked_IsTheQuotient hx (by decide) hpos hzz (by omega)]
    unfold add div
    rw [Nat.mod_eq_of_lt (show x * 10 ^ 36 / (z * z) + z < W by omega),
      Nat.mod_eq_of_lt (show x * 10 ^ 36 / (z * z) + z + z < W by omega)]
  rw [e]
  have hlow := Cbrt.step_lower (z := z) (by omega) hs1
  have hup := Cbrt.step_upper (z := z) (u := s + 1) hs2
  generalize (x * 10 ^ 36 / (z * z) + z + z) / 3 = z' at *
  push_cast at hup
  have hf0 : (0 : Int) ≤ (z : Int) - (s + 1) := by omega
  have hf1 : (z : Int) - (s + 1) ≤ 10 ^ 12 := by omega
  have hff : ((z : Int) - (s + 1)) * ((z : Int) - (s + 1)) ≤ z := by
    have := Int.mul_le_mul hf1 hf1 hf0 (by decide)
    omega
  have hm : ((z : Int) - (s + 1)) * ((z : Int) - (s + 1)) * (2 * z + (s + 1)) ≤ z * (3 * z) :=
    Int.mul_le_mul hff (by omega) (by omega) (by omega)
  by_cases h : z' ≤ s + 1
  · omega
  · exfalso
    have hzz0 : (0 : Int) ≤ 3 * ((z : Int) * z) := by exact_mod_cast Nat.zero_le (3 * (z * z))
    have a := Int.mul_le_mul_of_nonneg_left (show (1 : Int) ≤ (z' : Int) - (s + 1) by omega) hzz0
    have b : (z : Int) * (3 * z) = 3 * ((z : Int) * z) := by grind
    omega

/-! ## The correction -/

/-- The modulus divides the radicand into a cofactor `m` with `729 m² ≤ p`. -/
theorem modulus_spec {x : Nat} (hx : x < W) (hlow : 10 ^ 41 ≤ x) :
    ∃ m, modulus x * m = x * 10 ^ 36 ∧ 729 * (m * m) ≤ modulus x ∧ 0 < m := by
  have hW : W = 2 ^ 256 := rfl
  unfold modulus
  rw [shr_of_lt (by decide), shr_of_lt (by decide), shr_of_lt (by decide)]
  by_cases h229 : x / 2 ^ 229 = 0
  · rw [ite_eq_left h229]
    by_cases h199 : x / 2 ^ 199 = 0
    · rw [ite_eq_left h199]
      have e : mul x (10 ^ 17) = x * 10 ^ 17 := Nat.mod_eq_of_lt (by omega)
      rw [e]
      exact ⟨10 ^ 19, by omega, by omega, by decide⟩
    · rw [ite_eq_right h199]
      have e : mul x (10 ^ 8) = x * 10 ^ 8 := Nat.mod_eq_of_lt (by omega)
      rw [e]
      exact ⟨10 ^ 28, by omega, by omega, by decide⟩
  · rw [ite_eq_right h229]
    by_cases h249 : x / 2 ^ 249 = 0
    · rw [ite_eq_left h249]
      have e : mul x 100 = x * 100 := Nat.mod_eq_of_lt (by omega)
      rw [e]
      exact ⟨10 ^ 34, by omega, by omega, by decide⟩
    · rw [ite_eq_right h249]
      exact ⟨10 ^ 36, by omega, by omega, by decide⟩

/-- The modulus is at least nine times the square of the root. -/
theorem modulus_ge {p m s : Nat} (hs : s * s * s ≤ p * m) (hm : 729 * (m * m) ≤ p) : 9 * (s * s) ≤ p := by
  by_cases h : 9 * (s * s) ≤ p
  · exact h
  exfalso
  have h1 := cube_lt_cube (show p < 9 * (s * s) by omega)
  have h2 := Nat.mul_le_mul_left 729 (Nat.mul_le_mul hs hs)
  have h3 := Nat.mul_le_mul_left (p * p) hm
  have e1 : 9 * (s * s) * (9 * (s * s)) * (9 * (s * s)) = 729 * (s * s * s * (s * s * s)) := by grind
  have e2 : p * p * (729 * (m * m)) = 729 * (p * m * (p * m)) := by grind
  rw [e1] at h1
  rw [e2] at h3
  omega

/-- The residue of the cube is above zero and below half the modulus exactly at `s + 1`. -/
theorem correctWad_eq {x z s m : Nat} (hs1 : s * s * s ≤ modulus x * m)
    (hs2 : modulus x * m < (s + 1) * (s + 1) * (s + 1)) (hm : 729 * (m * m) ≤ modulus x)
    (hm0 : 0 < m) (hs : 10 ≤ s) (hz : z = s ∨ z = s + 1) (hzW : z * z < W) : correctWad x z = s := by
  have h9 := modulus_ge hs1 hm
  have hzz : z < W := Nat.lt_of_le_of_lt (Nat.le_mul_of_pos_left z (by omega)) hzW
  have hss : 10 * s ≤ s * s := Nat.mul_le_mul_right s hs
  have e3 : (s + 1) * (s + 1) * (s + 1) = s * s * s + (3 * (s * s) + 3 * s + 1) := by grind
  unfold correctWad
  simp only []
  generalize modulus x = p at *
  rw [show mul z z = z * z from Nat.mod_eq_of_lt hzW, shr_of_lt (by decide)]
  unfold mulmod
  rw [ite_eq_right (show ¬ p = 0 by omega)]
  rcases hz with rfl | rfl
  · obtain ⟨g, hg⟩ : ∃ g, p * m = z * z * z + g := ⟨p * m - z * z * z, by omega⟩
    have hbit : gt (lt (z * z * z % p) (p / 2 ^ 1)) (iszero (z * z * z % p)) = 0 := by
      by_cases h0 : g = 0
      · have : z * z * z % p = 0 := by
          rw [show z * z * z = p * m by omega]; exact Nat.mul_mod_right p m
        rw [this]
        unfold gt lt iszero
        split <;> simp
      · have : z * z * z % p = p - g := by
          have e : p * m = p * (m - 1) + p := by rw [← Nat.mul_succ]; congr 1; omega
          rw [show z * z * z = p - g + p * (m - 1) by omega, Nat.add_mul_mod_self_left, Nat.mod_eq_of_lt (by omega)]
        rw [this]
        unfold gt lt iszero
        rw [ite_eq_right (show ¬ p - g < p / 2 ^ 1 by omega)]
        simp
    rw [hbit, sub_of_le (Nat.zero_le _) hzz, Nat.sub_zero]
  · obtain ⟨g, hg⟩ : ∃ g, (s + 1) * (s + 1) * (s + 1) = g + p * m :=
      ⟨(s + 1) * (s + 1) * (s + 1) - p * m, by omega⟩
    have : (s + 1) * (s + 1) * (s + 1) % p = g := by
      rw [hg, Nat.add_mul_mod_self_left, Nat.mod_eq_of_lt (by omega)]
    rw [this]
    have hbit : gt (lt g (p / 2 ^ 1)) (iszero g) = 1 := by
      unfold gt lt iszero
      rw [ite_eq_left (show g < p / 2 ^ 1 by omega), ite_eq_right (show ¬ g = 0 by omega)]
      decide
    rw [hbit, sub_of_le (by omega) hzz]
    omega

/-! ## The specification -/

theorem cbrtWad_IsTheRootRoundedDown {x : Nat} (hx : x < W) :
    cbrtWad x * cbrtWad x * cbrtWad x ≤ x * 10 ^ 36 ∧
      x * 10 ^ 36 < (cbrtWad x + 1) * (cbrtWad x + 1) * (cbrtWad x + 1) := by
  have hW : W = 2 ^ 256 := rfl
  unfold cbrtWad div
  by_cases hsmall : x ≤ (W - 1) / 10 ^ 36
  · rw [ite_eq_left hsmall]
    have hN : x * 10 ^ 36 < W := by omega
    have := Cbrt.cbrt_IsTheRootRoundedDown hN
    rwa [show mul x (10 ^ 36) = x * 10 ^ 36 from Nat.mod_eq_of_lt hN]
  rw [ite_eq_right hsmall]
  have hN : W ≤ x * 10 ^ 36 := by omega
  obtain ⟨s, hs1, hs2⟩ := Cbrt.exists_icbrt (x * 10 ^ 36)
  suffices h : correctWad x (newtonWad x (mul (add 1 (Cbrt.cbrt x)) (10 ^ 12))) = s by
    rw [h]; exact ⟨hs1, hs2⟩
  obtain ⟨hc1, hc2⟩ := Cbrt.cbrt_IsTheRootRoundedDown hx
  generalize Cbrt.cbrt x = c at *
  have hc : c < 2 ^ 86 := by
    apply Cbrt.cube_lt
    exact Nat.lt_of_le_of_lt hc1 (Nat.lt_of_lt_of_le hx (by decide +kernel))
  have hz0 : mul (add 1 c) (10 ^ 12) = (c + 1) * 10 ^ 12 := by
    unfold mul add
    rw [Nat.mod_eq_of_lt (show 1 + c < W by omega), Nat.add_comm 1 c, Nat.mod_eq_of_lt (by omega)]
  rw [hz0]
  have hlow : c * 10 ^ 12 < s + 1 := by
    apply Cbrt.cube_lt
    have e : c * 10 ^ 12 * (c * 10 ^ 12) * (c * 10 ^ 12) = c * c * c * 10 ^ 36 := by grind
    rw [e]
    omega
  have hhigh : s < (c + 1) * 10 ^ 12 := by
    apply Cbrt.cube_lt
    have e : (c + 1) * 10 ^ 12 * ((c + 1) * 10 ^ 12) * ((c + 1) * 10 ^ 12) =
        (c + 1) * (c + 1) * (c + 1) * 10 ^ 36 := by grind
    rw [e]
    omega
  have hs : 2 ^ 85 < s + 1 := by
    apply Cbrt.cube_lt
    exact Nat.lt_of_lt_of_le (Nat.lt_of_lt_of_le (by decide +kernel) hN) (Nat.le_of_lt hs2)
  have hz1 := newtonWad_spec (z := (c + 1) * 10 ^ 12) hx hs1 hs2 (by omega) (by omega) (by omega) (by omega)
  generalize newtonWad x ((c + 1) * 10 ^ 12) = z1 at *
  obtain ⟨m, hm, hpm, hm0⟩ := modulus_spec hx (by omega)
  refine correctWad_eq (by rw [hm]; exact hs1) (by rw [hm]; exact hs2) hpm hm0 (by omega) hz1 ?_
  have := Nat.mul_le_mul (show z1 ≤ 2 ^ 127 by omega) (show z1 ≤ 2 ^ 127 by omega)
  exact Nat.lt_of_le_of_lt this (by decide)

theorem cbrtWad_IsBelowTwoPow128 {x : Nat} (hx : x < W) : cbrtWad x < 2 ^ 128 := by
  apply Cbrt.cube_lt
  have h := (cbrtWad_IsTheRootRoundedDown hx).1
  have hN : x * 10 ^ 36 < W * 10 ^ 36 := Nat.mul_lt_mul_of_pos_right hx (by decide)
  exact Nat.lt_of_le_of_lt h (Nat.lt_of_lt_of_le hN (by decide +kernel))

end CbrtWad
