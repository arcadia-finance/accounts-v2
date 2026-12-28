/-!
Solidity's checked arithmetic on 256-bit words, read as natural numbers below `W`. `none` is a revert.
The opcodes have their Yellow Paper meaning for word operands.
-/

namespace Evm

def W : Nat := 2 ^ 256

def add (a b : Nat) : Nat := (a + b) % W
def mul (a b : Nat) : Nat := a * b % W
def sub (a b : Nat) : Nat := (a + (W - b)) % W
def div (a b : Nat) : Nat := a / b
def mod (a b : Nat) : Nat := if b = 0 then 0 else a % b
def mulmod (a b m : Nat) : Nat := if m = 0 then 0 else a * b % m
def lt (a b : Nat) : Nat := if a < b then 1 else 0
def gt (a b : Nat) : Nat := if a > b then 1 else 0
def iszero (a : Nat) : Nat := if a = 0 then 1 else 0
def and (a b : Nat) : Nat := a &&& b
def or (a b : Nat) : Nat := a ||| b
def xor (a b : Nat) : Nat := a ^^^ b
def not (a : Nat) : Nat := W - 1 - a
def shl (s a : Nat) : Nat := if s < 256 then a * 2 ^ s % W else 0
def shr (s a : Nat) : Nat := if s < 256 then a / 2 ^ s else 0

def checkedAdd (a b : Nat) : Option Nat := if a + b < W then some (a + b) else none
def checkedMul (a b : Nat) : Option Nat := if a * b < W then some (a * b) else none

/-- solmate's `mulDivDown`: the product must fit a word and the denominator must not be zero. -/
def mulDivDown (x y d : Nat) : Option Nat := if d ≠ 0 ∧ x * y < W then some (x * y / d) else none

theorem W_pos : 0 < W := Nat.pow_pos (by decide)

theorem pow_lt_W {k : Nat} (hk : k < 256) : 2 ^ k < W := Nat.pow_lt_pow_right (by decide) hk

theorem sub_of_le {a b : Nat} (hab : b ≤ a) (ha : a < W) : sub a b = a - b := by
  unfold sub
  have : a + (W - b) = (a - b) + W := by omega
  rw [this, Nat.add_mod_right, Nat.mod_eq_of_lt (by omega)]

theorem shr_of_lt {k : Nat} (hk : k < 256) (a : Nat) : shr k a = a / 2 ^ k := by
  simp [shr, hk]

theorem checkedAdd_some {a b c : Nat} (h : checkedAdd a b = some c) : c = a + b ∧ c < W := by
  unfold checkedAdd at h; split at h
  · exact ⟨(Option.some.inj h).symm, (Option.some.inj h) ▸ by assumption⟩
  · exact nomatch h

theorem mulDivDown_some {x y d z : Nat} (h : mulDivDown x y d = some z) : z = x * y / d := by
  unfold mulDivDown at h; split at h
  · exact (Option.some.inj h).symm
  · exact nomatch h

theorem mulDivDown_mono {x1 x2 y d z1 z2 : Nat} (hx : x1 ≤ x2) (h1 : mulDivDown x1 y d = some z1)
    (h2 : mulDivDown x2 y d = some z2) : z1 ≤ z2 := by
  rw [mulDivDown_some h1, mulDivDown_some h2]
  exact Nat.div_le_div_right (Nat.mul_le_mul_right _ hx)

theorem sq_nonneg (a : Int) : 0 ≤ a * a := by simpa [Int.pow_succ] using Int.sq_nonneg a

end Evm
