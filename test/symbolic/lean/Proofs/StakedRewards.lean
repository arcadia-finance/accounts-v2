/-!
The reward tokens of `StakedMetadex03CLAM` over any number of calls.

`Rewards.received` counts the reward tokens the asset module receives, `owners` those it pays to owners of positions,
`recipient` those it pays to the surplus recipient, and `balance` is its balance. `held` is what the emissions handler
holds for the asset module. `released` counts the held amounts the handler pays out, and `transferred` the tokens that
anyone sends to the asset module. `earned` and `paid` are the emissions the gauge claims for a position, after penalty
and referral, and the rewards its owner gets.
A step is one call that does not revert (`src/asset-modules/Slipstream/StakedSlipstreamAM.sol` :422-631). `claim` is
`claimReward`, and `burn` on a chain that mints, with the least amount the handler pays out, zero on a leaf chain. The
handler pays all it holds or nothing. `rewards` restates `_getSurplus` and the difference of the balances, checked by
the forge proofs of `claimReward` and `burn`, and `claim` the balances after them, checked by
`prove_claimReward_PaysWhatRewardOfReturnsBeforeIt` and
`prove_burn_SucceedsInEveryStatusOfTheChainAndPaysOnlyTheEmissionsOfThePosition`. `mint` receives the uncollected fees
of a liquidity position with the reward token, and pays them to the caller. `burn` on a chain that does not mint and
`emergencyBurn` move no reward tokens.
-/

namespace StakedRewards

structure Rewards where
  received : Nat
  owners : Nat
  recipient : Nat
  balance : Nat
  held : Nat
  released : Nat
  transferred : Nat
  earned : Nat → Nat
  paid : Nat → Nat

inductive Step where
  | claim (id emissions minimum : Nat)
  | mint (fee : Nat)
  | claimSurplus
  | transfer (amount : Nat)

/-- What the emissions handler pays when a claim adds emissions to what it holds. -/
def payment (held emissions minimum : Nat) : Nat :=
  if emissions = 0 ∨ held + emissions < minimum then 0 else held + emissions

/-- What the emissions handler holds after the claim. -/
def heldAfter (held emissions minimum : Nat) : Nat :=
  if emissions = 0 then held else if held + emissions < minimum then held + emissions else 0

/-- The released amount: what the handler held, when it holds nothing after the claim. -/
def surplus (held after : Nat) : Nat := if 0 < held ∧ after = 0 then held else 0

/-- The received amount without the released amount. -/
def rewards (held emissions minimum : Nat) : Nat :=
  payment held emissions minimum - surplus held (heldAfter held emissions minimum)

def add (amounts : Nat → Nat) (id amount : Nat) : Nat → Nat :=
  fun other => if other = id then amounts other + amount else amounts other

def step (s : Rewards) : Step → Rewards
  | .claim id emissions minimum =>
    { s with
      received := s.received + payment s.held emissions minimum
      owners := s.owners + rewards s.held emissions minimum
      balance := s.balance + payment s.held emissions minimum - rewards s.held emissions minimum
      held := heldAfter s.held emissions minimum
      released := s.released + surplus s.held (heldAfter s.held emissions minimum)
      earned := add s.earned id emissions
      paid := add s.paid id (rewards s.held emissions minimum) }
  | .mint fee => { s with received := s.received + fee, owners := s.owners + fee }
  | .claimSurplus => { s with recipient := s.recipient + s.balance, balance := 0 }
  | .transfer amount =>
    { s with
      received := s.received + amount
      balance := s.balance + amount
      transferred := s.transferred + amount }

def empty : Rewards := ⟨0, 0, 0, 0, 0, 0, 0, fun _ => 0, fun _ => 0⟩

/-- The owner gets the emissions of the position, or nothing when the handler holds them. -/
theorem rewards_AreTheEmissionsOrNothing (held emissions minimum : Nat) :
    rewards held emissions minimum = emissions ∨ rewards held emissions minimum = 0 := by
  unfold rewards payment heldAfter surplus
  repeat' split
  all_goals omega

/-- The received amount is what the owner gets and the released amount. -/
theorem payment_IsTheRewardsAndTheReleasedAmount (held emissions minimum : Nat) :
    payment held emissions minimum =
      rewards held emissions minimum + surplus held (heldAfter held emissions minimum) := by
  unfold rewards payment heldAfter surplus
  repeat' split
  all_goals omega

def Conserved (s : Rewards) : Prop :=
  s.received = s.owners + s.recipient + s.balance ∧ s.recipient + s.balance = s.released + s.transferred

theorem step_KeepsTheRewardsConserved (s : Rewards) (call : Step) (h : Conserved s) : Conserved (step s call) := by
  unfold Conserved at *
  cases call with
  | claim id emissions minimum =>
    have h1 := payment_IsTheRewardsAndTheReleasedAmount s.held emissions minimum
    simp only [step]
    omega
  | _ => simp only [step]; omega

/-- The received reward tokens are those paid to owners, those paid to the surplus recipient and the balance, and all
that does not go to owners is what the handler released and what was sent to the asset module. -/
theorem run_TheReceivedRewardsArePaidOrInTheBalance (calls : List Step) : Conserved (calls.foldl step empty) := by
  suffices h : ∀ s, Conserved s → Conserved (calls.foldl step s) from h empty (by simp [Conserved, empty])
  induction calls with
  | nil => exact fun _ h => h
  | cons call calls ih => exact fun s h => ih _ (step_KeepsTheRewardsConserved s call h)

theorem step_PaysAPositionAtMostItsEmissions (s : Rewards) (call : Step) (h : ∀ id, s.paid id ≤ s.earned id) :
    ∀ id, (step s call).paid id ≤ (step s call).earned id := by
  intro other
  have h1 := h other
  cases call with
  | claim id emissions minimum =>
    have h2 := rewards_AreTheEmissionsOrNothing s.held emissions minimum
    simp only [step, add]
    split <;> omega
  | _ => simpa only [step] using h1

/-- After any number of calls the owner of a position got at most the emissions the gauge claimed for it. -/
theorem run_APositionIsPaidAtMostItsEmissions (calls : List Step) (id : Nat) :
    (calls.foldl step empty).paid id ≤ (calls.foldl step empty).earned id := by
  suffices h : ∀ s : Rewards, (∀ id, s.paid id ≤ s.earned id) →
      ∀ id, (calls.foldl step s).paid id ≤ (calls.foldl step s).earned id from h empty (by simp [empty]) id
  induction calls with
  | nil => exact fun _ h => h
  | cons call calls ih => exact fun s h => ih _ (step_PaysAPositionAtMostItsEmissions s call h)

end StakedRewards
