/-!
The lists of stored assets of an account against its balances, for lists of any length.

An entry of `State.entries` is an address for an ERC20 (`erc20Stored`) and an address with an id for an ERC721
(`erc721Stored`, `erc721TokenIds`) and an ERC1155 (`erc1155Stored`, `erc1155TokenIds`). `State.balance` is the stored
balance of an ERC20 or ERC1155, and one for an ERC721 that the account holds. The steps restate the stored words of
these forge proofs (`src/accounts/AccountV5.sol`):
- `prove_deposit_StoresAnERC20Once`, `prove_deposit_StoresAnERC721` and `prove_deposit_StoresAnERC1155Once`;
- `prove_withdraw_RemovesAnERC20FromAnyPlaceOfItsList`, `prove_withdraw_RemovesAnERC721FromAnyPlaceOfItsList`,
  `prove_withdraw_RemovesAnERC1155FromAnyPlaceOfItsList` and `prove_withdraw_RevertsForAnERC721ThatIsNotInItsList`.
-/

namespace AccountV5Assets

variable {α : Type} [DecidableEq α]

/-- The loop from an index: the last entry takes the place of the asset. -/
def removeFrom (asset : α) (entries : List α) (i : Nat) : Option (List α) :=
  if h : i < entries.length then
    if entries[i] = asset then
      some ((entries.set i (entries[entries.length - 1]'(by omega))).dropLast)
    else removeFrom asset entries (i + 1)
  else none
termination_by entries.length - i

omit [DecidableEq α] in
theorem set_last_perm {entries : List α} {i : Nat} (h : i < entries.length) :
    (entries[i] :: (entries.set i (entries[entries.length - 1]'(by omega))).dropLast).Perm entries := by
  induction entries generalizing i with
  | nil => simp at h
  | cons head entries ih =>
    match entries, i with
    | [], 0 => simp
    | [], i + 1 => simp at h
    | next :: rest, 0 =>
      have hlast : (head :: next :: rest)[(head :: next :: rest).length - 1] = (next :: rest).getLast (by simp) := by
        rw [List.getLast_eq_getElem]
        simp
      simp only [hlast, List.getElem_cons_zero, List.set_cons_zero, List.dropLast_cons_cons]
      refine List.Perm.cons _ ?_
      have hsplit := List.dropLast_concat_getLast (l := next :: rest) (by simp)
      exact (List.perm_append_singleton _ _).symm.trans (.of_eq hsplit)
    | next :: rest, i + 1 =>
      have h' : i < (next :: rest).length := by simpa using h
      have hrec := ih h'
      simp only [List.getElem_cons_succ, List.set_cons_succ, List.length_cons, Nat.add_sub_cancel] at hrec ⊢
      have hne : (next :: rest).set i ((next :: rest)[rest.length]) ≠ [] := by
        intro hnil
        have := congrArg List.length hnil
        simp at this
      rw [List.dropLast_cons_of_ne_nil hne]
      exact (List.Perm.swap _ _ _).trans (List.Perm.cons _ hrec)

/-- The list without the asset has every other entry as often as before. -/
theorem removeFrom_perm {asset : α} {entries entries' : List α} {i : Nat}
    (h : removeFrom asset entries i = some entries') : (asset :: entries').Perm entries := by
  induction i using removeFrom.induct asset entries with
  | case1 i hi heq =>
    rw [removeFrom, dite_eq_left hi, ite_eq_left heq] at h
    rw [← Option.some.inj h, ← heq]
    exact set_last_perm hi
  | case2 i hi hne ih =>
    rw [removeFrom, dite_eq_left hi, ite_eq_right hne] at h
    exact ih h
  | case3 i hi =>
    rw [removeFrom, dite_eq_right hi] at h
    exact nomatch h

theorem removeFrom_eq_none {asset : α} {entries : List α} {i : Nat} :
    removeFrom asset entries i = none ↔ asset ∉ entries.drop i := by
  induction i using removeFrom.induct asset entries with
  | case1 i hi heq =>
    rw [removeFrom, dite_eq_left hi, ite_eq_left heq, List.drop_eq_getElem_cons hi]
    simp [heq]
  | case2 i hi hne ih =>
    rw [removeFrom, dite_eq_left hi, ite_eq_right hne, ih, List.drop_eq_getElem_cons hi, List.mem_cons, not_or]
    exact ⟨fun hrest => ⟨fun heq => hne heq.symm, hrest⟩, fun hboth => hboth.2⟩
  | case3 i hi =>
    rw [removeFrom, dite_eq_right hi, List.drop_eq_nil_of_le (by omega)]
    simp

/-- A withdrawal of an ERC721 reverts with `UnknownAsset` exactly when the list does not have it. -/
theorem remove_RevertsExactlyForAnUnknownAsset {asset : α} {entries : List α} :
    removeFrom asset entries 0 = none ↔ asset ∉ entries := by
  simpa using removeFrom_eq_none (asset := asset) (entries := entries) (i := 0)

structure State (α : Type) where
  balance : α → Nat
  entries : List α

inductive Step (α : Type) where
  | deposit (asset : α) (amount : Nat)
  | withdraw (asset : α) (amount : Nat)

def setBalance (balance : α → Nat) (asset : α) (amount : Nat) : α → Nat :=
  fun other => if other = asset then amount else balance other

def step (state : State α) : Step α → State α
  | .deposit asset amount =>
    ⟨setBalance state.balance asset (state.balance asset + amount),
      if state.balance asset = 0 then state.entries ++ [asset] else state.entries⟩
  | .withdraw asset amount =>
    ⟨setBalance state.balance asset (state.balance asset - amount),
      if state.balance asset - amount = 0 then
        if state.entries.length = 1 then state.entries.dropLast
        else (removeFrom asset state.entries 0).getD state.entries
      else state.entries⟩

/-- No asset is in the list twice, and the list has exactly the assets with a balance. -/
def Invariant (state : State α) : Prop :=
  state.entries.Nodup ∧ ∀ asset, asset ∈ state.entries ↔ 0 < state.balance asset

/-- Amounts are above zero, a withdrawal is at most the balance. -/
def Valid (state : State α) : Step α → Prop
  | .deposit _ amount => 0 < amount
  | .withdraw asset amount => 0 < amount ∧ amount ≤ state.balance asset

/-- An asset that leaves the list is the only one that does, wherever it is. -/
theorem withdraw_RemovesOnlyTheAsset {state : State α} (h : Invariant state) {asset : α} {amount : Nat}
    (hs : Valid state (.withdraw asset amount)) (hzero : amount = state.balance asset) :
    (asset :: (step state (.withdraw asset amount)).entries).Perm state.entries := by
  have hin : asset ∈ state.entries := (h.2 asset).2 (by simp only [Valid] at hs; omega)
  have hsub : state.balance asset - amount = 0 := by omega
  simp only [step, ite_eq_left hsub]
  by_cases hone : state.entries.length = 1
  · rw [ite_eq_left hone]
    obtain ⟨entry, hentry⟩ := List.length_eq_one_iff.1 hone
    rw [hentry] at hin ⊢
    simp only [List.mem_singleton] at hin
    simp [hin]
  · rw [ite_eq_right hone]
    cases hremove : removeFrom asset state.entries 0 with
    | none => exact absurd hin (remove_RevertsExactlyForAnUnknownAsset.1 hremove)
    | some entries' => exact removeFrom_perm hremove

theorem step_KeepsTheListOfTheAssetsWithABalance {state : State α} (h : Invariant state) {s : Step α}
    (hs : Valid state s) : Invariant (step state s) := by
  obtain ⟨hnodup, hmem⟩ := h
  cases s with
  | deposit asset amount =>
    simp only [Valid] at hs
    by_cases hzero : state.balance asset = 0
    · have hnot : asset ∉ state.entries := by
        rw [hmem]
        omega
      refine ⟨?_, fun other => ?_⟩
      · simp only [step, ite_eq_left hzero]
        exact List.nodup_append.2 ⟨hnodup, by simp, fun a ha b hb hab => by
          simp only [List.mem_singleton] at hb
          exact hnot (hb ▸ hab ▸ ha)⟩
      · by_cases heq : other = asset
        · simp [step, setBalance, hzero, heq, hs]
        · simp [step, setBalance, hzero, heq, hmem]
    · refine ⟨by simpa only [step, ite_eq_right hzero] using hnodup, fun other => ?_⟩
      by_cases heq : other = asset
      · subst heq
        simp only [step, setBalance, ite_eq_right hzero, ite_true, hmem]
        omega
      · simp [step, setBalance, hzero, heq, hmem]
  | withdraw asset amount =>
    simp only [Valid] at hs
    have hin : asset ∈ state.entries := (hmem asset).2 (by omega)
    by_cases hzero : state.balance asset - amount = 0
    · obtain ⟨entries', hentries, hperm⟩ : ∃ entries', (step state (.withdraw asset amount)).entries = entries' ∧
          (asset :: entries').Perm state.entries :=
        ⟨_, rfl, withdraw_RemovesOnlyTheAsset ⟨hnodup, hmem⟩ hs (by omega)⟩
      have hnodup' := List.nodup_cons.1 (hperm.nodup_iff.2 hnodup)
      refine ⟨hentries ▸ hnodup'.2, fun other => ?_⟩
      rw [hentries]
      by_cases heq : other = asset
      · subst heq
        simp [step, setBalance, hzero, hnodup'.1]
      · have := hperm.mem_iff (a := other)
        simp only [List.mem_cons, heq, false_or] at this
        simp [step, setBalance, heq, this, hmem]
    · refine ⟨by simpa only [step, ite_eq_right hzero] using hnodup, fun other => ?_⟩
      by_cases heq : other = asset
      · subst heq
        simp only [step, setBalance, ite_eq_right hzero, ite_true, hmem]
        omega
      · simp [step, setBalance, hzero, heq, hmem]

end AccountV5Assets
