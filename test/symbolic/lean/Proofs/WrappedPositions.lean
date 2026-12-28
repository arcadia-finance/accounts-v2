import Proofs.Sums

/-!
The fees of one token of one pool that `WrappedMetadex03AM` wraps, and those of its positions.

`Side.counter` is `fee0PerLiquidity` or `fee1PerLiquidity` of the pool, `Side.total` its `totalWrapped`, `Side.held` the
fees the pool paid less the fees paid to owners, `Side.stake` the balance of the asset module in the pool token, and
`Side.positions` every position the steps touch, with its `amountWrapped`, its fees per liquidity and its stored fees.
A step is one call that does not revert (`src/asset-modules/Aerodrome-Finance/WrappedAerodromeAM.sol` :308-520), with
the fees the pool pays in that call, or a transfer of pool tokens to the asset module. The pool token moves the amount
of each transfer, and is not a token the fees are paid in.
`accrue` and `settled` restate `_getFeeBalances` (:599-650), checked by
`prove_getFeeBalances_AddsTheFeesPerLiquidityToThePoolAndToThePosition` and
`prove_getFeeBalances_WithoutWrappedLiquidityAddsNoFeesToThePosition`, and `step` the words stored in the forge proofs
of `mint`, `increaseLiquidity`, `decreaseLiquidity`, `burn`, `claimFees` and `skim`. A claim is a decrease by zero.
-/

open Sums

namespace WrappedPositions

def E : Nat := 10 ^ 18
def M : Nat := 2 ^ 128

structure Position where
  amount : Nat
  counter : Nat
  fee : Nat
  deriving DecidableEq

structure Side where
  counter : Nat
  total : Nat
  held : Nat
  stake : Nat
  positions : List Position
  deriving DecidableEq

inductive Step where
  | mint (amount : Nat)
  | increase (index amount : Nat)
  | decrease (index amount : Nat)
  | skim
  | transfer (amount : Nat)

def none' : Position := ⟨0, 0, 0⟩

/-- The growth of the fees per liquidity since a counter, on a uint128. -/
def growth (counter last : Nat) : Nat := (counter + M - last) % M

/-- The growth of the fees per liquidity when the pool pays fees. -/
def delta (total fee : Nat) : Nat := min (fee * E / total) (M - 1)

def accrue (side : Side) (fee : Nat) : Side :=
  { side with
    counter := if 0 < side.total then (side.counter + delta side.total fee) % M else side.counter
    held := side.held + fee }

/-- The position with the fees since its last interaction, for a pool that has already accrued. -/
def settled (side : Side) (position : Position) : Position :=
  ⟨position.amount, side.counter,
    if 0 < side.total then position.fee + growth side.counter position.counter * position.amount / E
    else position.fee⟩

/-- `feesOf` of a position, for fees the pool has not paid yet. -/
def feesOf (side : Side) (fee : Nat) (position : Position) : Nat := (settled (accrue side fee) position).fee

def step (side : Side) (fee : Nat) : Step → Side
  | .mint amount =>
    let side := accrue side fee
    { side with
      total := side.total + amount
      stake := side.stake + amount
      positions := side.positions ++ [⟨amount, side.counter, 0⟩] }
  | .increase index amount =>
    let side := accrue side fee
    let position := settled side (side.positions.getD index none')
    { side with
      total := side.total + amount
      stake := side.stake + amount
      positions := side.positions.set index { position with amount := position.amount + amount } }
  | .decrease index amount =>
    let side := accrue side fee
    let position := settled side (side.positions.getD index none')
    { side with
      total := side.total - amount
      held := side.held - position.fee
      stake := side.stake - amount
      positions := side.positions.set index
        (if 0 < amount ∧ amount = position.amount then none'
          else { position with amount := position.amount - amount, fee := 0 }) }
  | .skim => { accrue side fee with stake := side.stake - (side.stake - side.total) }
  | .transfer amount => { side with stake := side.stake + amount }

/-- The position is in the list, and a decrease takes at most its amount. -/
def Valid (side : Side) : Step → Prop
  | .mint _ => True
  | .increase index _ => index < side.positions.length
  | .decrease index amount => index < side.positions.length ∧ amount ≤ (side.positions.getD index none').amount
  | .skim => True
  | .transfer _ => True

/-- What a position is owed, times 1e18 and without rounding. -/
def owed (counter : Nat) (position : Position) : Nat :=
  position.fee * E + growth counter position.counter * position.amount

/-- The wrapped amounts add up and are held, the counters fit a uint128 and the fees held cover what is owed. -/
def Invariant (side : Side) : Prop :=
  (side.total = (side.positions.map Position.amount).sum ∧ side.total ≤ side.stake) ∧ side.counter < M ∧
    (∀ position ∈ side.positions, position.counter < M) ∧
      (side.positions.map (owed side.counter)).sum ≤ side.held * E

theorem growth_self {counter : Nat} : growth counter counter = 0 := by
  unfold growth
  rw [show counter + M - counter = M by omega, Nat.mod_self]

theorem growth_accrue {counter last d : Nat} (hlast : last < M) :
    growth ((counter + d) % M) last ≤ growth counter last + d := by
  unfold growth
  have h : ((counter + d) % M + M - last) % M = (counter + M - last + d) % M := by
    rw [show (counter + d) % M + M - last = (counter + d) % M + (M - last) by omega, Nat.mod_add_mod,
      show counter + d + (M - last) = counter + M - last + d by omega]
  rw [h, Nat.add_mod]
  refine Nat.le_trans (Nat.mod_le _ _) ?_
  exact Nat.add_le_add_left (Nat.mod_le _ _) _

theorem delta_mul_total (total fee : Nat) : delta total fee * total ≤ fee * E := by
  unfold delta
  exact Nat.le_trans (Nat.mul_le_mul_right _ (Nat.min_le_left _ _)) (Nat.div_mul_le_self _ _)

theorem owed_accrue {counter d : Nat} (positions : List Position) (h : ∀ p ∈ positions, p.counter < M) :
    (positions.map (owed ((counter + d) % M))).sum ≤
      (positions.map (owed counter)).sum + d * (positions.map Position.amount).sum := by
  induction positions with
  | nil => simp
  | cons p positions ih =>
    have h1 := ih fun q hq => h q (List.mem_cons_of_mem _ hq)
    have h2 := Nat.mul_le_mul_right p.amount (growth_accrue (counter := counter) (d := d) (h p List.mem_cons_self))
    simp only [List.map_cons, List.sum_cons, owed, Nat.add_mul, Nat.mul_add] at *
    omega

/-- Fees the pool pays keep the invariant. -/
theorem accrue_KeepsTheFeesCovered {side : Side} (h : Invariant side) (fee : Nat) : Invariant (accrue side fee) := by
  obtain ⟨⟨hsum, hstake⟩, hcounter, hpositions, howed⟩ := h
  have hM : 0 < M := Nat.two_pow_pos 128
  unfold accrue
  split
  · refine ⟨⟨hsum, hstake⟩, Nat.mod_lt _ hM, hpositions, ?_⟩
    have h1 := owed_accrue (counter := side.counter) (d := delta side.total fee) side.positions hpositions
    have h2 := delta_mul_total side.total fee
    rw [← hsum] at h1
    simp only [Nat.add_mul]
    omega
  · refine ⟨⟨hsum, hstake⟩, hcounter, hpositions, ?_⟩
    simp only [Nat.add_mul]
    omega

theorem owed_settled (side : Side) (position : Position) :
    (settled side position).fee * E ≤ owed side.counter position := by
  unfold settled owed
  split
  · simp only [Nat.add_mul]
    exact Nat.add_le_add_left (Nat.div_mul_le_self _ _) _
  · exact Nat.le_add_right _ _

theorem counter_set {positions : List Position} (h : ∀ p ∈ positions, p.counter < M) {position : Position}
    (hposition : position.counter < M) (index : Nat) : ∀ p ∈ positions.set index position, p.counter < M := by
  intro p hp
  rcases List.mem_or_eq_of_mem_set hp with hp | hp
  · exact h p hp
  · exact hp ▸ hposition

/-- Every call keeps the wrapped amounts summed and the fees covered. -/
theorem step_KeepsTheStakeSummedAndTheFeesCovered {side : Side} (h : Invariant side) (fee : Nat) {s : Step}
    (hs : Valid side s) : Invariant (step side fee s) := by
  have hacc := accrue_KeepsTheFeesCovered h fee
  have hpositions : (accrue side fee).positions = side.positions := rfl
  obtain ⟨⟨hsum, hstake⟩, hcounter, hcounters, howed⟩ := hacc
  cases s with
  | mint amount =>
    refine ⟨⟨?_, Nat.add_le_add_right hstake _⟩, hcounter, ?_, ?_⟩
    · simp only [step, List.map_append, List.sum_append, List.map_cons, List.map_nil, List.sum_cons, List.sum_nil]
      omega
    · intro p hp
      rcases List.mem_append.mp hp with hp | hp
      · exact hcounters p hp
      · rw [List.mem_singleton.mp hp]; exact hcounter
    · simp only [step, List.map_append, List.sum_append, List.map_cons, List.map_nil, List.sum_cons, List.sum_nil,
        owed, growth_self, Nat.zero_mul, Nat.add_zero]
      exact howed
  | increase index amount =>
    have hi : index < (accrue side fee).positions.length := hpositions ▸ hs
    have h1 := owed_settled (accrue side fee) ((accrue side fee).positions.getD index none')
    refine ⟨⟨?_, Nat.add_le_add_right hstake _⟩, hcounter, counter_set hcounters (by exact hcounter) index, ?_⟩
    · have := map_set_sum Position.amount hi none'
        { settled (accrue side fee) ((accrue side fee).positions.getD index none') with
          amount := (settled (accrue side fee) ((accrue side fee).positions.getD index none')).amount + amount }
      simp only [step, settled] at *
      omega
    · have := map_set_sum (owed (accrue side fee).counter) hi none'
        { settled (accrue side fee) ((accrue side fee).positions.getD index none') with
          amount := (settled (accrue side fee) ((accrue side fee).positions.getD index none')).amount + amount }
      have h2 : owed (accrue side fee).counter
          { settled (accrue side fee) ((accrue side fee).positions.getD index none') with
            amount := (settled (accrue side fee) ((accrue side fee).positions.getD index none')).amount + amount } =
          (settled (accrue side fee) ((accrue side fee).positions.getD index none')).fee * E := by
        simp only [owed]
        rw [show (settled (accrue side fee) ((accrue side fee).positions.getD index none')).counter =
          (accrue side fee).counter from rfl, growth_self, Nat.zero_mul, Nat.add_zero]
      rw [h2] at this
      show ((List.set _ _ _).map _).sum ≤ _
      simp only [step] at *
      omega
  | decrease index amount =>
    have hi : index < (accrue side fee).positions.length := hpositions ▸ hs.1
    have hamount : amount ≤ ((accrue side fee).positions.getD index none').amount := hpositions ▸ hs.2
    have h1 := owed_settled (accrue side fee) ((accrue side fee).positions.getD index none')
    have key : ∀ position : Position, position.counter < M →
        position.amount + amount = ((accrue side fee).positions.getD index none').amount →
        owed (accrue side fee).counter position = 0 →
        Invariant { accrue side fee with
          total := (accrue side fee).total - amount
          held := (accrue side fee).held -
            (settled (accrue side fee) ((accrue side fee).positions.getD index none')).fee
          stake := (accrue side fee).stake - amount
          positions := (accrue side fee).positions.set index position } := by
      intro position hposition ha ho
      refine ⟨⟨?_, Nat.sub_le_sub_right hstake _⟩, hcounter, counter_set hcounters hposition index, ?_⟩
      · have := map_set_sum Position.amount hi none' position
        simp only at *
        omega
      · have := map_set_sum (owed (accrue side fee).counter) hi none' position
        rw [ho] at this
        simp only [Nat.sub_mul] at *
        omega
    unfold step
    simp only
    split
    · rename_i hall
      refine key none' (Nat.two_pow_pos 128) ?_ (by simp [owed, none'])
      rw [show ((settled (accrue side fee) ((accrue side fee).positions.getD index none')).amount) =
        ((accrue side fee).positions.getD index none').amount from rfl] at hall
      show 0 + amount = _
      omega
    · refine key _ hcounter ?_ ?_
      · simp only [settled]
        omega
      · simp only [owed]
        rw [show (settled (accrue side fee) ((accrue side fee).positions.getD index none')).counter =
          (accrue side fee).counter from rfl, growth_self, Nat.zero_mul, Nat.zero_mul]
  | skim =>
    refine ⟨⟨hsum, ?_⟩, hcounter, hcounters, howed⟩
    have := h.1.2
    show side.total ≤ side.stake - (side.stake - side.total)
    omega
  | transfer amount => exact ⟨⟨h.1.1, Nat.le_trans h.1.2 (Nat.le_add_right _ _)⟩, h.2⟩

/-- One call after the other, each with the fees the pool pays. -/
def run (side : Side) : List (Nat × Step) → Side
  | [] => side
  | (fee, s) :: steps => run (step side fee s) steps

def ValidRun (side : Side) : List (Nat × Step) → Prop
  | [] => True
  | (fee, s) :: steps => Valid side s ∧ ValidRun (step side fee s) steps

/-- From a pool without positions, after every sequence of calls the wrapped amounts add up and the fees are covered. -/
theorem run_TheStakeAddsUpAndTheFeesAreCovered (steps : List (Nat × Step))
    (hsteps : ValidRun ⟨0, 0, 0, 0, []⟩ steps) :
    Invariant (run ⟨0, 0, 0, 0, []⟩ steps) := by
  suffices hall : ∀ side, Invariant side → ValidRun side steps → Invariant (run side steps) from
    hall _ ⟨⟨rfl, Nat.le_refl _⟩, Nat.two_pow_pos 128, by simp, by simp⟩ hsteps
  clear hsteps
  induction steps with
  | nil => exact fun side h _ => h
  | cons s steps ih => exact fun side h hs => ih _ (step_KeepsTheStakeSummedAndTheFeesCovered h s.1 hs.1) hs.2

/-- The fees of all positions of a pool are at most the fees held and those the pool still pays. -/
theorem feesOf_AreCovered {side : Side} (h : Invariant side) (fee : Nat) :
    (side.positions.map (feesOf side fee)).sum ≤ side.held + fee := by
  have howed := (accrue_KeepsTheFeesCovered h fee).2.2.2
  have hE : 0 < E := by decide
  refine Nat.le_of_mul_le_mul_right (Nat.le_trans ?_ howed) hE
  show _ ≤ (side.positions.map (owed (accrue side fee).counter)).sum
  induction side.positions with
  | nil => simp
  | cons p positions ih =>
    have := owed_settled (accrue side fee) p
    simp only [List.map_cons, List.sum_cons, Nat.add_mul, feesOf] at *
    omega

/-- The fees of all positions in all pools with a token are at most the fees held and those the pools still pay. -/
theorem feesOf_AreCoveredOverAllPools (sides : List (Side × Nat)) (h : ∀ side ∈ sides, Invariant side.1) :
    (sides.map fun side => (side.1.positions.map (feesOf side.1 side.2)).sum).sum ≤
      (sides.map fun side => side.1.held + side.2).sum := by
  induction sides with
  | nil => simp
  | cons side sides ih =>
    have h1 := feesOf_AreCovered (h side List.mem_cons_self) side.2
    have h2 := ih fun s hs => h s (List.mem_cons_of_mem _ hs)
    simp only [List.map_cons, List.sum_cons]
    omega

theorem delta_lt (total fee : Nat) : delta total fee < M :=
  Nat.lt_of_le_of_lt (Nat.min_le_right _ _) (by decide)

theorem growth_since {counter d : Nat} (hcounter : counter < M) (hd : d < M) :
    growth ((counter + d) % M) counter = d := by
  unfold growth
  by_cases h : counter + d < M
  · rw [Nat.mod_eq_of_lt h, show counter + d + M - counter = d + M by omega, Nat.add_mod_right, Nat.mod_eq_of_lt hd]
  · rw [show (counter + d) % M = counter + d - M by
      rw [Nat.mod_eq_sub_mod (by omega), Nat.mod_eq_of_lt (by omega)],
      show counter + d - M + M - counter = d by omega, Nat.mod_eq_of_lt hd]

/-- A position with the counter of its pool is owed its stored fees and its share of the fees paid from then on. -/
theorem feesOf_AreTheShareOfNewFees {side : Side} (hcounter : side.counter < M) (fee : Nat) {position : Position}
    (hposition : position.counter = side.counter) (htotal : position.amount ≤ side.total) :
    feesOf side fee position = position.fee + delta side.total fee * position.amount / E := by
  unfold feesOf settled accrue
  by_cases h : 0 < side.total
  · simp only [h, ite_true, hposition, growth_since hcounter (delta_lt _ _)]
  · simp only [h, ite_false]
    rw [show position.amount = 0 by omega, Nat.mul_zero, Nat.zero_div, Nat.add_zero]

/-- A new position is owed its share of the fees paid after the mint, and nothing of the fees from before. -/
theorem mint_OwesNoFeesFromBefore {side : Side} (h : Invariant side) (fee amount feeAfter : Nat) :
    feesOf (step side fee (.mint amount)) feeAfter ⟨amount, (accrue side fee).counter, 0⟩ =
      delta (side.total + amount) feeAfter * amount / E := by
  rw [feesOf_AreTheShareOfNewFees (side := step side fee (.mint amount)) (accrue_KeepsTheFeesCovered h fee).2.1
    feeAfter rfl (Nat.le_add_left _ _)]
  exact Nat.zero_add _

/-- Added liquidity is owed its share of the fees paid after it, and nothing of the fees from before. -/
theorem increase_OwesNoFeesFromBefore {side : Side} (h : Invariant side) (fee amount feeAfter : Nat) {index : Nat}
    (hi : index < side.positions.length) :
    feesOf (step side fee (.increase index amount)) feeAfter
        ((step side fee (.increase index amount)).positions.getD index none') =
      feesOf side fee (side.positions.getD index none') +
        delta (side.total + amount) feeAfter * ((side.positions.getD index none').amount + amount) / E := by
  have hle : (side.positions.getD index none').amount ≤ side.total := by
    have := map_set_sum Position.amount hi none' none'
    rw [h.1.1]
    simp only [none'] at *
    omega
  have hget : (step side fee (.increase index amount)).positions.getD index none' =
      { settled (accrue side fee) (side.positions.getD index none') with
        amount := (side.positions.getD index none').amount + amount } := by
    simp only [step, List.getD_eq_getElem?_getD]
    rw [List.getElem?_set_self (by exact hi)]
    rfl
  rw [hget, feesOf_AreTheShareOfNewFees (side := step side fee (.increase index amount))
    (accrue_KeepsTheFeesCovered h fee).2.1 feeAfter rfl (Nat.add_le_add_right hle _)]
  rfl

theorem growth_add {counter last d : Nat} (hlast : last < M) (h : growth counter last + d < M) :
    growth ((counter + d) % M) last = growth counter last + d := by
  unfold growth at *
  rw [show (counter + d) % M + M - last = (counter + d) % M + (M - last) by omega, Nat.mod_add_mod,
    show counter + d + (M - last) = counter + M - last + d by omega, ← Nat.mod_add_mod, Nat.mod_eq_of_lt h]

theorem delta_mono (total : Nat) {fee fee' : Nat} (h : fee ≤ fee') : delta total fee ≤ delta total fee' := by
  have := Nat.div_le_div_right (c := total) (Nat.mul_le_mul_right E h)
  unfold delta
  omega

/-- A claim pays at least what `feesOf` returns for lower fees, while the fees per liquidity do not wrap. -/
theorem feesOf_RiseWithTheFeesOfThePool {side : Side} {position : Position} (hlast : position.counter < M)
    {fee fee' : Nat} (h : fee ≤ fee') (hgrowth : growth side.counter position.counter + delta side.total fee' < M) :
    feesOf side fee position ≤ feesOf side fee' position := by
  have hdelta := delta_mono side.total h
  unfold feesOf settled accrue
  by_cases ht : 0 < side.total
  · simp only [ht, ite_true, growth_add hlast hgrowth,
      growth_add hlast (Nat.lt_of_le_of_lt (Nat.add_le_add_left hdelta _) hgrowth)]
    exact Nat.add_le_add_left (Nat.div_le_div_right (Nat.mul_le_mul_right _ (Nat.add_le_add_left hdelta _))) _
  · simp only [ht, ite_false, Nat.le_refl]

end WrappedPositions
