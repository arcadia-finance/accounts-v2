import Proofs.Factors
import Proofs.Sums

/-!
The stake, the rewards and the reward balance of `StakedMetadex03AM` over any sequence of calls.

`Module.total` is `totalStaked` per pool, `Module.surplus` is `bookedSurplus`, `Module.last` is `lastRewardBalance`,
`Module.balance` the balance of the module in the reward token, and `Module.positions` every position ever minted, with
its `amountStaked`, its `lastRewardPosition` and the stake of its staker in the gauge. `Module.received`,
`Module.paidSurplus`, `Position.credited` and `Position.paid` are sums over all earlier calls: the reward tokens the
module received, those paid to the surplus recipient, the own emissions of a position and the rewards paid to its owner.
A step is one call that does not revert, or a transfer of reward tokens or of pool tokens in the gauge from outside.
A claim receives `minted` reward tokens, of which `own` are the emissions of the position. A burned position stays in
the list, without stake and rewards.
`step` restates the words that `mint`, `increaseLiquidity`, `decreaseLiquidity`, `claimReward`, `claimSurplus`
(`src/asset-modules/abstracts/AbstractStakingAM.sol` :306-576) and `emergencyBurn`
(`src/asset-modules/Metadex03/StakedMetadex03AM.sol` :312-339) store and pay, checked by the forge proofs of these
functions in `test/symbolic/asset-modules/StakedMetadex03AM`. A `burn` is a decrease by the whole amount.
-/

open Evm AssetValuationLib Sums

namespace StakedPositions

structure Position where
  pool : Nat
  amount : Nat
  reward : Nat
  stake : Nat
  credited : Nat
  paid : Nat

structure Module where
  total : Nat → Nat
  surplus : Nat
  last : Nat
  balance : Nat
  received : Nat
  paidSurplus : Nat
  positions : List Position

inductive Step where
  | mint (pool amount minted own : Nat)
  | increase (index amount minted own : Nat)
  | decrease (index amount minted own : Nat)
  | claim (index minted own : Nat)
  | emergencyBurn (index : Nat)
  | claimSurplus
  | receive (amount : Nat)
  | stakeFor (index amount : Nat)

def none' : Position := ⟨0, 0, 0, 0, 0, 0⟩

def amountIn (pool : Nat) (position : Position) : Nat := if position.pool = pool then position.amount else 0

/-- `totalStaked` with the stake of one pool replaced. -/
def withTotal (total : Nat → Nat) (pool amount : Nat) : Nat → Nat := fun p => if p = pool then amount else total p

/-- The module after a claim: what it held above the last balance and what it received for others is surplus. -/
def claimed (m : Module) (minted own : Nat) : Module :=
  { m with
    surplus := m.surplus + (m.balance - m.last + (minted - own))
    last := m.balance + minted
    balance := m.balance + minted
    received := m.received + minted }

/-- The module after it pays rewards to the owner of a position. -/
def paidOut (m : Module) (rewards : Nat) : Module := { m with last := m.last - rewards, balance := m.balance - rewards }

def step (m : Module) : Step → Module
  | .mint pool amount minted own =>
    { claimed m minted own with
      total := withTotal m.total pool (m.total pool + amount)
      positions := m.positions ++ [⟨pool, amount, own, amount, own, 0⟩] }
  | .increase index amount minted own =>
    let p := m.positions.getD index none'
    { claimed m minted own with
      total := withTotal m.total p.pool (m.total p.pool + amount)
      positions := m.positions.set index
        ⟨p.pool, p.amount + amount, p.reward + own, p.stake + amount, p.credited + own, p.paid⟩ }
  | .decrease index amount minted own =>
    let p := m.positions.getD index none'
    { paidOut (claimed m minted own) (p.reward + own) with
      total := withTotal m.total p.pool (m.total p.pool - amount)
      positions := m.positions.set index
        ⟨p.pool, p.amount - amount, 0, p.stake - amount, p.credited + own, p.paid + (p.reward + own)⟩ }
  | .claim index minted own =>
    let p := m.positions.getD index none'
    { paidOut (claimed m minted own) (p.reward + own) with
      positions := m.positions.set index
        ⟨p.pool, p.amount, 0, p.stake, p.credited + own, p.paid + (p.reward + own)⟩ }
  | .emergencyBurn index =>
    let p := m.positions.getD index none'
    { paidOut (claimed m 0 0) p.reward with
      total := withTotal m.total p.pool (m.total p.pool - p.amount)
      positions := m.positions.set index ⟨p.pool, 0, 0, p.stake - p.amount, p.credited, p.paid + p.reward⟩ }
  | .claimSurplus =>
    let amount := m.surplus + m.balance - m.last
    { m with
      surplus := 0
      last := m.last - m.surplus
      balance := m.balance - amount
      paidSurplus := m.paidSurplus + amount }
  | .receive amount => { m with balance := m.balance + amount, received := m.received + amount }
  | .stakeFor index amount =>
    let p := m.positions.getD index none'
    { m with positions := m.positions.set index { p with stake := p.stake + amount } }

/-- The position exists, a decrease takes at most its amount, and its own emissions are part of what is received. -/
def Valid (m : Module) : Step → Prop
  | .mint _ _ minted own => own ≤ minted
  | .increase index _ minted own => index < m.positions.length ∧ own ≤ minted
  | .decrease index amount minted own =>
    index < m.positions.length ∧ amount ≤ (m.positions.getD index none').amount ∧ own ≤ minted
  | .claim index minted own => index < m.positions.length ∧ own ≤ minted
  | .emergencyBurn index => index < m.positions.length
  | .claimSurplus => True
  | .receive _ => True
  | .stakeFor index _ => index < m.positions.length

def sumOf (f : Position → Nat) (m : Module) : Nat := (m.positions.map f).sum

structure Invariant (m : Module) : Prop where
  stake : ∀ pool, m.total pool = sumOf (amountIn pool) m
  staked : ∀ p ∈ m.positions, p.amount ≤ p.stake
  rewards : m.last = m.surplus + sumOf Position.reward m
  held : m.last ≤ m.balance
  own : ∀ p ∈ m.positions, p.paid + p.reward = p.credited
  conserved : m.received = sumOf Position.paid m + m.paidSurplus + m.balance

theorem getD_mem {positions : List Position} {index : Nat} (hi : index < positions.length) :
    positions.getD index none' ∈ positions := by
  rw [List.getD_eq_getElem?_getD, List.getElem?_eq_getElem hi]
  exact List.getElem_mem hi

theorem forall_set {P : Position → Prop} {positions : List Position} (h : ∀ p ∈ positions, P p) {p : Position}
    (hp : P p) (index : Nat) : ∀ q ∈ positions.set index p, P q := by
  intro q hq
  rcases List.mem_or_eq_of_mem_set hq with hq | hq
  · exact h q hq
  · exact hq ▸ hp

/-- A step that replaces one position keeps the invariant when its sums move with that position. -/
theorem set_KeepsTheInvariant {m n : Module} (h : Invariant m) {index : Nat} (hi : index < m.positions.length)
    {p : Position} (hpositions : n.positions = m.positions.set index p)
    (htotal : ∀ pool, n.total pool + amountIn pool (m.positions.getD index none') = m.total pool + amountIn pool p)
    (hstaked : p.amount ≤ p.stake)
    (hrewards : n.last + (m.surplus + (m.positions.getD index none').reward) = m.last + (n.surplus + p.reward))
    (hheld : n.last ≤ n.balance)
    (hown : p.paid + p.reward = p.credited)
    (hconserved : n.received + (m.positions.getD index none').paid + m.paidSurplus + m.balance =
      m.received + p.paid + n.paidSurplus + n.balance) : Invariant n := by
  constructor
  · intro pool
    have h1 := map_set_sum (amountIn pool) hi none' p
    have h2 := h.stake pool
    have h3 := htotal pool
    simp only [sumOf, hpositions] at *
    omega
  · rw [hpositions]; exact forall_set h.staked hstaked index
  · have h1 := map_set_sum Position.reward hi none' p
    have h2 := h.rewards
    simp only [sumOf, hpositions] at *
    omega
  · exact hheld
  · rw [hpositions]; exact forall_set h.own hown index
  · have h1 := map_set_sum Position.paid hi none' p
    have h2 := h.conserved
    simp only [sumOf, hpositions] at *
    omega

theorem amount_le_total {m : Module} (h : Invariant m) {index : Nat} (hi : index < m.positions.length) :
    (m.positions.getD index none').amount ≤ m.total (m.positions.getD index none').pool := by
  have h1 := map_set_sum (amountIn (m.positions.getD index none').pool) hi none' none'
  have h2 := h.stake (m.positions.getD index none').pool
  have h3 : amountIn (m.positions.getD index none').pool (m.positions.getD index none') =
      (m.positions.getD index none').amount := by simp [amountIn]
  have h4 : amountIn (m.positions.getD index none').pool none' = 0 := by simp [amountIn, none']
  simp only [sumOf] at *
  omega

theorem reward_le_last {m : Module} (h : Invariant m) {index : Nat} (hi : index < m.positions.length) :
    m.surplus + (m.positions.getD index none').reward ≤ m.last := by
  have h1 := map_set_sum Position.reward hi none' none'
  have h2 := h.rewards
  simp only [sumOf, none'] at *
  omega

/-- Every call and every transfer from outside keeps the stake, the rewards and the reward balance added up. -/
theorem step_KeepsTheInvariant {m : Module} (h : Invariant m) {s : Step} (hs : Valid m s) : Invariant (step m s) := by
  have hheld := h.held
  cases s with
  | mint pool amount minted own =>
    have hs : own ≤ minted := hs
    have h2 := h.rewards
    have h3 := h.conserved
    simp only [sumOf] at h2 h3
    constructor
    · intro q
      have h1 := h.stake q
      simp only [step, sumOf, withTotal, List.map_append, List.sum_append, List.map_cons, List.map_nil, List.sum_cons,
        List.sum_nil, amountIn] at *
      by_cases hq : q = pool
      · subst hq; simp only [ite_true]; omega
      · simp only [hq, Ne.symm hq, ite_false]; omega
    · intro p hp
      rcases List.mem_append.mp hp with hp | hp
      · exact h.staked p hp
      · rw [List.mem_singleton.mp hp]; exact Nat.le_refl _
    · simp only [step, claimed, sumOf, List.map_append, List.sum_append, List.map_cons, List.map_nil, List.sum_cons,
        List.sum_nil]
      omega
    · exact Nat.le_refl _
    · intro p hp
      rcases List.mem_append.mp hp with hp | hp
      · exact h.own p hp
      · rw [List.mem_singleton.mp hp]; exact Nat.zero_add _
    · simp only [step, claimed, sumOf, List.map_append, List.sum_append, List.map_cons, List.map_nil, List.sum_cons,
        List.sum_nil]
      omega
  | increase index amount minted own =>
    obtain ⟨hi, hs⟩ : index < m.positions.length ∧ own ≤ minted := hs
    have h4 := h.staked _ (getD_mem hi)
    have h5 := h.own _ (getD_mem hi)
    have h6 := reward_le_last h hi
    refine set_KeepsTheInvariant h hi rfl ?_ ?_ ?_ (Nat.le_refl _) ?_ ?_
    · intro q
      simp only [step, withTotal, amountIn]
      by_cases hq : q = (m.positions.getD index none').pool
      · subst hq; simp only [ite_true]; omega
      · simp only [hq, Ne.symm hq, ite_false]
    all_goals simp only [step, claimed]; omega
  | decrease index amount minted own =>
    obtain ⟨hi, ha, hs⟩ :
        index < m.positions.length ∧ amount ≤ (m.positions.getD index none').amount ∧ own ≤ minted := hs
    have h4 := h.staked _ (getD_mem hi)
    have h5 := h.own _ (getD_mem hi)
    have h6 := reward_le_last h hi
    have h7 := amount_le_total h hi
    refine set_KeepsTheInvariant h hi rfl ?_ ?_ ?_ (Nat.le_refl _) ?_ ?_
    · intro q
      simp only [step, withTotal, amountIn]
      by_cases hq : q = (m.positions.getD index none').pool
      · subst hq; simp only [ite_true]; omega
      · simp only [hq, Ne.symm hq, ite_false]
    all_goals simp only [step, paidOut, claimed]; omega
  | claim index minted own =>
    obtain ⟨hi, hs⟩ : index < m.positions.length ∧ own ≤ minted := hs
    have h4 := h.staked _ (getD_mem hi)
    have h5 := h.own _ (getD_mem hi)
    have h6 := reward_le_last h hi
    refine set_KeepsTheInvariant h hi rfl (fun _ => rfl) h4 ?_ (Nat.le_refl _) ?_ ?_
    all_goals simp only [step, paidOut, claimed]; omega
  | emergencyBurn index =>
    have hi : index < m.positions.length := hs
    have h4 := h.staked _ (getD_mem hi)
    have h5 := h.own _ (getD_mem hi)
    have h6 := reward_le_last h hi
    have h7 := amount_le_total h hi
    refine set_KeepsTheInvariant h hi rfl ?_ (Nat.zero_le _) ?_ (Nat.le_refl _) ?_ ?_
    · intro q
      simp only [step, withTotal, amountIn]
      by_cases hq : q = (m.positions.getD index none').pool
      · subst hq; simp only [ite_true]; omega
      · simp only [hq, Ne.symm hq, ite_false]
    all_goals simp only [step, paidOut, claimed]; omega
  | claimSurplus =>
    have h2 := h.rewards
    have h3 := h.conserved
    refine ⟨h.stake, h.staked, ?_, ?_, h.own, ?_⟩
    all_goals simp only [step, sumOf] at *; omega
  | receive amount =>
    refine ⟨h.stake, h.staked, h.rewards, Nat.le_trans h.held (Nat.le_add_right _ _), h.own, ?_⟩
    have h3 := h.conserved
    simp only [step, sumOf] at *
    omega
  | stakeFor index amount =>
    have hi : index < m.positions.length := hs
    have h4 := h.staked _ (getD_mem hi)
    have h5 := h.own _ (getD_mem hi)
    refine set_KeepsTheInvariant h hi rfl (fun _ => rfl) ?_ ?_ h.held h5 ?_
    · exact Nat.le_trans h4 (Nat.le_add_right _ _)
    all_goals simp only [step]

/-- The module before its first call. -/
def start : Module := ⟨fun _ => 0, 0, 0, 0, 0, 0, []⟩

def run (m : Module) : List Step → Module
  | [] => m
  | s :: steps => run (step m s) steps

def ValidRun (m : Module) : List Step → Prop
  | [] => True
  | s :: steps => Valid m s ∧ ValidRun (step m s) steps

/-- After every sequence of calls and transfers the stake, the rewards and the reward balance add up. -/
theorem run_KeepsTheInvariant (steps : List Step) (hsteps : ValidRun start steps) : Invariant (run start steps) := by
  suffices hall : ∀ m, Invariant m → ValidRun m steps → Invariant (run m steps) from
    hall _ ⟨fun _ => rfl, by simp [start], rfl, Nat.le_refl _, by simp [start], rfl⟩ hsteps
  clear hsteps
  induction steps with
  | nil => exact fun m h _ => h
  | cons s steps ih => exact fun m h hs => ih _ (step_KeepsTheInvariant h hs.1) hs.2

/-- `claimableSurplus` is the reward balance less the rewards stored for the positions. -/
theorem claimableSurplus_IsWhatIsNotOwed {m : Module} (h : Invariant m) :
    m.surplus + m.balance - m.last + sumOf Position.reward m = m.balance := by
  have h1 := h.rewards
  have h2 := h.held
  omega

/-- After every sequence of calls a position was paid its own emissions, less those still stored for it. -/
theorem run_APositionIsPaidItsOwnEmissions (steps : List Step) (hsteps : ValidRun start steps) :
    ∀ p ∈ (run start steps).positions, p.paid = p.credited - p.reward := by
  intro p hp
  have := (run_KeepsTheInvariant steps hsteps).own p hp
  omega

/-- For factors of at most 10,000 the factor weighted by value, before the risk factor of the module is applied,
is at most 10,000, for every value of the assets. -/
theorem weighted_BeforeTheRiskFactorIsAtMostTenThousand {factor : Asset → Nat} {assets : List Asset}
    (hfactors : ∀ asset ∈ assets, factor asset ≤ 10000) :
    products factor assets % W / (assets.map Asset.value).sum ≤ 10000 := by
  have h := products_mono (factor' := fun _ => 10000) assets hfactors
  rw [products_const] at h
  exact Nat.div_le_of_le_mul (Nat.le_trans (Nat.mod_le _ _) h)

end StakedPositions
