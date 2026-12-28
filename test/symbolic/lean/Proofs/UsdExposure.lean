import Proofs.Evm
import Proofs.Sums

/-!
The USD exposure of one creditor to one derived asset module, and those of the assets of the module.

`State.protocol` is `lastUsdExposureProtocol`, `State.assets` the `lastUsdExposureAsset` of every asset the steps touch.
A step is one `_processDeposit` (`src/asset-modules/abstracts/AbstractDerivedAM.sol` :364-441) or `_processWithdrawal`
(:459-521) that does not revert before its last check. `usdExposureAsset` is the sum of the answers of the registry.
`step` restates the stored words and the last check of the forge proofs
`prove_processDeposit_SyncsEveryExposureAndPassesOnlyBelowMaxUsdExposureProtocol` and
`prove_processWithdrawal_SyncsEveryExposureAndIsNotBlockedByMaxUsdExposureProtocol`. In both the word of the protocol is
the one after the calls to the registry, so an asset of the same module that a call processes is a step before it.
-/

open Evm Sums

namespace UsdExposure

def M : Nat := 2 ^ 112

structure State where
  protocol : Nat
  assets : List Nat
  deriving DecidableEq

inductive Step where
  | deposit (index usdExposureAsset maxUsdExposureProtocol : Nat)
  | withdrawal (index usdExposureAsset : Nat)

/-- The new USD exposure to the protocol, before the check and the cast. -/
def usdExposureProtocol (lastUsdExposureProtocol lastUsdExposureAsset usdExposureAsset : Nat) : Nat :=
  if lastUsdExposureAsset ≤ usdExposureAsset then
    (lastUsdExposureProtocol + (usdExposureAsset - lastUsdExposureAsset)) % W
  else if lastUsdExposureAsset - usdExposureAsset < lastUsdExposureProtocol then
    lastUsdExposureProtocol - (lastUsdExposureAsset - usdExposureAsset)
  else 0

def step (state : State) : Step → Option State
  | .deposit index usd max =>
    let new := usdExposureProtocol state.protocol (state.assets.getD index 0) usd
    if new < max then some ⟨new, state.assets.set index (usd % M)⟩ else none
  | .withdrawal index usd =>
    let new := usdExposureProtocol state.protocol (state.assets.getD index 0) usd
    if new < M then some ⟨new, state.assets.set index (usd % M)⟩ else none

/-- The USD exposure to the protocol is the sum over the assets, and fits a uint112. -/
def Invariant (state : State) : Prop := state.protocol = state.assets.sum ∧ state.protocol < M

/-- The USD exposure to the other assets plus the new one of the asset fits a word. -/
def Fits (state : State) (index usd : Nat) : Prop := state.protocol - state.assets.getD index 0 + usd < W

/-- The asset is in the list, the unchecked addition does not wrap, and the maximum is a uint112. -/
def Valid (state : State) : Step → Prop
  | .deposit index usd max => index < state.assets.length ∧ Fits state index usd ∧ max < M
  | .withdrawal index usd => index < state.assets.length ∧ Fits state index usd

/-- A USD exposure of at most `2 ^ 256 - 2 ^ 112` never wraps the addition. -/
theorem fits_AtMostTwoPow256LessTwoPow112 {state : State} (h : Invariant state) (index : Nat) {usd : Nat}
    (husd : usd + M ≤ W) : Fits state index usd := by
  have := h.2
  unfold Fits
  omega

/-- When the sum holds and the addition does not wrap, the new exposure is exact. -/
theorem usdExposureProtocol_IsExactWhenTheSumHolds {state : State} (h : Invariant state) {index usd : Nat}
    (hfits : Fits state index usd) :
    usdExposureProtocol state.protocol (state.assets.getD index 0) usd =
      state.assets.sum - state.assets.getD index 0 + usd := by
  obtain ⟨hsum, hM⟩ := h
  have hle := getD_le_sum state.assets index
  unfold Fits at hfits
  unfold usdExposureProtocol
  generalize state.assets.getD index 0 = last at *
  split
  · rw [Nat.mod_eq_of_lt (by omega)]; omega
  · split <;> omega

/-- When the sum holds, the branch to zero is reached only when the exact difference is zero. -/
theorem usdExposureProtocol_BranchToZeroIsTheExactDifference {state : State} (h : Invariant state) (index usd : Nat)
    (h1 : ¬ state.assets.getD index 0 ≤ usd) (h2 : ¬ state.assets.getD index 0 - usd < state.protocol) :
    state.protocol = state.assets.getD index 0 - usd := by
  have := getD_le_sum state.assets index
  have := h.1
  omega

/-- Every step keeps the sum, and stores the USD exposure of the asset without loss. -/
theorem step_KeepsTheSum {state state' : State} (h : Invariant state) {s : Step} (hs : Valid state s)
    (hstep : step state s = some state') : Invariant state' := by
  have key : ∀ index usd limit, index < state.assets.length → Fits state index usd → limit ≤ M →
      (if usdExposureProtocol state.protocol (state.assets.getD index 0) usd < limit then
        some (State.mk (usdExposureProtocol state.protocol (state.assets.getD index 0) usd)
          (state.assets.set index (usd % M))) else none) = some state' → Invariant state' := by
    intro index usd limit hi hfits hlimit hif
    rw [usdExposureProtocol_IsExactWhenTheSumHolds h hfits] at hif
    split at hif
    · rw [← Option.some.inj hif]
      refine ⟨?_, by simp only; omega⟩
      simp only
      rw [Nat.mod_eq_of_lt (by omega), sum_set hi]
    · exact nomatch hif
  cases s with
  | deposit index usd max => exact key index usd max hs.1 hs.2.1 (Nat.le_of_lt hs.2.2) hstep
  | withdrawal index usd => exact key index usd M hs.1 hs.2 (Nat.le_refl _) hstep

/-- One call after the other. A call that reverts leaves the state as it was. -/
def run (state : State) : List Step → State
  | [] => state
  | s :: steps => run ((step state s).getD state) steps

def ValidRun (state : State) : List Step → Prop
  | [] => True
  | s :: steps => Valid state s ∧ ValidRun ((step state s).getD state) steps

/-- From no exposure, the USD exposure to the protocol is the sum over its assets after every sequence of steps. -/
theorem run_TheProtocolIsTheSumOverItsAssets (n : Nat) (steps : List Step)
    (hsteps : ValidRun ⟨0, List.replicate n 0⟩ steps) : Invariant (run ⟨0, List.replicate n 0⟩ steps) := by
  suffices hall : ∀ state, Invariant state → ValidRun state steps → Invariant (run state steps) from
    hall _ ⟨by simp, Nat.two_pow_pos 112⟩ hsteps
  clear hsteps
  induction steps with
  | nil => exact fun state h _ => h
  | cons s steps ih =>
    intro state h hs
    refine ih _ ?_ hs.2
    cases hstep : step state s with
    | none => exact h
    | some state' => exact step_KeepsTheSum h hs.1 hstep

/-- A withdrawal that leaves no USD exposure to the asset passes the last check, takes exactly its last USD exposure from
the protocol, and stores zero for the asset. -/
theorem step_AWithdrawalWithoutUsdExposureLeavesNone {state : State} (h : Invariant state) (index : Nat) :
    step state (.withdrawal index 0) =
      some ⟨state.assets.sum - state.assets.getD index 0, state.assets.set index 0⟩ := by
  have hfits : Fits state index 0 := fits_AtMostTwoPow256LessTwoPow112 h index (by decide +kernel)
  have := h.1
  have := h.2
  simp only [step, usdExposureProtocol_IsExactWhenTheSumHolds h hfits, Nat.add_zero, Nat.zero_mod]
  exact ite_eq_left (by omega)

end UsdExposure
