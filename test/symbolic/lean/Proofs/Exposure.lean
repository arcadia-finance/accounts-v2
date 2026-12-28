import Proofs.Evm
import Proofs.Sums

/-!
The exposure of one creditor to one asset, against what its accounts hold and what derived assets hold for them.

`State.exposure` is `lastExposureAsset` of the asset, `State.balance` the amount the accounts of the creditor deposited
less the amount they withdrew, and `State.synced` the `lastExposureAssetToUnderlyingAsset` of every derived asset and
index with this asset as its underlying asset. The steps restate the stored words of these forge proofs:
- of a primary asset (`src/asset-modules/abstracts/AbstractPrimaryAM.sol`):
  `prove_processDirectDeposit_PassesOnlyBelowMaxExposureAndAddsTheAmount`,
  `prove_processDirectWithdrawal_NeverRevertsAndSubtractsTheAmountDownToZero`,
  `prove_processIndirectDeposit_PassesOnlyBelowMaxExposureAndAddsTheDelta` and
  `prove_processIndirectWithdrawal_IsNotBlockedByMaxExposureAndAddsTheDelta`;
- of a derived asset (`src/asset-modules/abstracts/AbstractDerivedAM.sol`):
  `prove_getAndUpdateExposureAsset_AddsTheDeltaDownToZeroAndFitsUint112`, with `2 ^ 112` as the limit. There a direct
  deposit and withdrawal read the amount as an int256, so their step holds below `2 ^ 255`.
The delta of an indirect step is the one a derived asset module passes, by the forge proofs
`prove_processDeposit_SyncsEveryExposureAndPassesOnlyBelowMaxUsdExposureProtocol` and
`prove_processWithdrawal_SyncsEveryExposureAndIsNotBlockedByMaxUsdExposureProtocol`.
-/

open Evm Sums

namespace Exposure

def M : Nat := 2 ^ 112

structure State where
  exposure : Nat
  balance : Nat
  synced : List Nat
  deriving DecidableEq

inductive Step where
  | directDeposit (amount limit : Nat)
  | directWithdrawal (amount : Nat)
  | indirect (index exposureUpperAssetToAsset limit : Nat)

/-- A word read as two's complement. -/
def int256 (w : Nat) : Int := if w < 2 ^ 255 then w else (w : Int) - W

def step (state : State) : Step → Option State
  | .directDeposit amount limit =>
    if state.exposure + amount < limit then
      some ⟨state.exposure + amount, state.balance + amount, state.synced⟩
    else none
  | .directWithdrawal amount => some ⟨state.exposure - amount, state.balance - amount, state.synced⟩
  | .indirect index new limit =>
    let delta := int256 new - int256 (state.synced.getD index 0)
    if delta < -2 ^ 255 ∨ 2 ^ 255 ≤ delta then none
    else if ((state.exposure : Int) + delta).toNat < limit then
      some ⟨((state.exposure : Int) + delta).toNat, state.balance, state.synced.set index new⟩
    else none

/-- The exposure is what the accounts hold plus what the derived assets hold, and fits a uint112. -/
def Invariant (state : State) : Prop :=
  state.exposure = state.balance + state.synced.sum ∧ state.exposure < M

/-- The limits are at most `2 ^ 112`, accounts withdraw at most their balance, amounts and exposures of an asset to an
underlying asset are below `2 ^ 255`. -/
def Valid (state : State) : Step → Prop
  | .directDeposit amount limit => amount < 2 ^ 255 ∧ limit ≤ M
  | .directWithdrawal amount => amount ≤ state.balance
  | .indirect index new limit => index < state.synced.length ∧ new < 2 ^ 255 ∧ limit ≤ M

/-- Every step keeps the sum: no subtraction is cut off at zero. -/
theorem step_KeepsTheSum {state state' : State} (h : Invariant state) {s : Step} (hs : Valid state s)
    (hstep : step state s = some state') : Invariant state' := by
  obtain ⟨hsum, hM⟩ := h
  cases s with
  | directDeposit amount limit =>
    simp only [step] at hstep
    split at hstep
    · rw [← Option.some.inj hstep]
      simp only [Valid] at hs
      exact ⟨by simp only; omega, by simp only; omega⟩
    · exact nomatch hstep
  | directWithdrawal amount =>
    simp only [step] at hstep
    rw [← Option.some.inj hstep]
    simp only [Valid] at hs
    exact ⟨by simp only; omega, by simp only; omega⟩
  | indirect index new limit =>
    obtain ⟨hi, hnew, hlimit⟩ := hs
    have hle := getD_le_sum state.synced index
    have hset := sum_set hi new
    have hM' : M = 2 ^ 112 := rfl
    simp only [step] at hstep
    have hlast : state.synced.getD index 0 < 2 ^ 255 := by omega
    rw [int256, int256, ite_eq_left hnew, ite_eq_left hlast] at hstep
    split at hstep
    · exact nomatch hstep
    · split at hstep
      · rw [← Option.some.inj hstep]
        exact ⟨by simp only; omega, by simp only; omega⟩
      · exact nomatch hstep

/-- One call after the other. A call that reverts leaves the state as it was. -/
def run (state : State) : List Step → State
  | [] => state
  | s :: steps => run ((step state s).getD state) steps

def ValidRun (state : State) : List Step → Prop
  | [] => True
  | s :: steps => Valid state s ∧ ValidRun ((step state s).getD state) steps

/-- From no exposure, the exposure is what the accounts and the derived assets hold after every sequence of steps. -/
theorem run_TheExposureIsWhatAccountsAndDerivedAssetsHold (n : Nat) (steps : List Step)
    (hsteps : ValidRun ⟨0, 0, List.replicate n 0⟩ steps) : Invariant (run ⟨0, 0, List.replicate n 0⟩ steps) := by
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

/-- Without a balance of the accounts and without exposure of a derived asset, the exposure is zero. -/
theorem invariant_NothingHeldIsNoExposure {state : State} (h : Invariant state) (hbalance : state.balance = 0)
    (hsynced : ∀ exposure ∈ state.synced, exposure = 0) : state.exposure = 0 := by
  have : state.synced.sum = 0 := by
    have hs := h.1
    clear h hs
    generalize state.synced = synced at hsynced
    induction synced with
    | nil => rfl
    | cons head synced ih =>
      have := hsynced head (by simp)
      have := ih fun e he => hsynced e (by simp [he])
      simp only [List.sum_cons]; omega
  have := h.1
  omega

/-- When the sum holds, an indirect withdrawal reverts only when the exact exposure exceeds a uint112. -/
theorem step_IndirectWithdrawalRevertsOnlyAboveUint112 {state : State} (h : Invariant state) {index new : Nat}
    (hs : Valid state (.indirect index new M)) (hstep : step state (.indirect index new M) = none) :
    M ≤ state.exposure - state.synced.getD index 0 + new := by
  obtain ⟨hsum, hM⟩ := h
  obtain ⟨hi, hnew, -⟩ := hs
  have hle := getD_le_sum state.synced index
  have hM' : M = 2 ^ 112 := rfl
  have hlast : state.synced.getD index 0 < 2 ^ 255 := by omega
  simp only [step] at hstep
  rw [int256, int256, ite_eq_left hnew, ite_eq_left hlast] at hstep
  split at hstep
  · omega
  · split at hstep
    · exact nomatch hstep
    · omega

end Exposure
