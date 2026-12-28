/-!
The loops of the Factory for an id of any number of decimals and a Merkle proof of any length.

- `fill` and `count` restate the loops of `toString` (`src/libraries/Strings.sol:8-29`), which the forge proof
  `prove_tokenURI_IsTheBaseURIAndTheDecimalsOfTheId` runs for ids below 1000.
- `root` restates the loop of `verify` (`lib/solmate/src/utils/MerkleProofLib.sol:8-47`) for any hash of a sorted pair,
  which the forge proofs `prove_upgradeAccountVersion_AcceptsTheRootOfAPathOfOneNode`,
  `prove_upgradeAccountVersion_AcceptsTheRootOfAPathOfTwoNodes`,
  `prove_upgradeAccountVersion_AcceptsOneVersionRootForAPathOfOneNode` and
  `prove_upgradeAccountVersion_AcceptsOneVersionRootForAPathOfTwoNodes` run for up to two nodes.
-/

namespace Factory

/-- The number of decimals, the first loop. -/
def count (value : Nat) : Nat := if value = 0 then 0 else count (value / 10) + 1

/-- The second loop, which fills the buffer from its end. -/
def fill (value digits : Nat) (buffer : List Nat) : List Nat :=
  if value = 0 then buffer else fill (value / 10) (digits - 1) (buffer.set (digits - 1) (48 + value % 10))

/-- The characters of the decimals of a value above zero. -/
def decimals (value : Nat) : List Nat := if value = 0 then [] else decimals (value / 10) ++ [48 + value % 10]

theorem fill_count (value : Nat) (rest : List Nat) :
    fill value (count value) (List.replicate (count value) 0 ++ rest) = decimals value ++ rest := by
  induction value using count.induct generalizing rest with
  | case1 => simp [fill, count, decimals]
  | case2 value hne ih =>
    have hset : (List.replicate (count (value / 10) + 1) 0 ++ rest).set (count (value / 10)) (48 + value % 10) =
        List.replicate (count (value / 10)) 0 ++ (48 + value % 10) :: rest := by
      rw [List.replicate_succ', List.append_assoc, List.set_append_right _ _ (by simp)]
      simp
    have hcount : count value = count (value / 10) + 1 := by rw [count, ite_eq_right hne]
    have hdecimals : decimals value = decimals (value / 10) ++ [48 + value % 10] := by rw [decimals, ite_eq_right hne]
    rw [hcount, hdecimals]
    unfold fill
    rw [ite_eq_right hne, Nat.add_sub_cancel, hset, ih, List.append_assoc, List.singleton_append]

/-- The buffer holds the decimals: digits, without a leading zero, that add up to the value. -/
theorem toString_ReturnsTheDecimals {value : Nat} (h : value ≠ 0) :
    let buffer := fill value (count value) (List.replicate (count value) 0)
    (∀ character ∈ buffer, 48 ≤ character ∧ character ≤ 57) ∧ buffer.head? ≠ some 48 ∧
      buffer.foldl (fun sum character => 10 * sum + (character - 48)) 0 = value := by
  have hfill := fill_count value []
  simp only [List.append_nil] at hfill
  simp only [hfill]
  clear hfill
  induction value using count.induct with
  | case1 => exact absurd rfl h
  | case2 value hne ih =>
    rw [decimals, ite_eq_right hne]
    by_cases hzero : value / 10 = 0
    · rw [decimals, ite_eq_left hzero]
      refine ⟨by simp; omega, by simp; omega, by simp; omega⟩
    · obtain ⟨hdigits, hhead, hsum⟩ := ih hzero
      refine ⟨fun character hmem => ?_, ?_, ?_⟩
      · rcases List.mem_append.1 hmem with hmem | hmem
        · exact hdigits character hmem
        · simp only [List.mem_singleton] at hmem
          omega
      · cases hdecimals : decimals (value / 10) with
        | nil => rw [decimals, ite_eq_right hzero] at hdecimals; simp at hdecimals
        | cons first others => simpa [hdecimals] using hhead
      · rw [List.foldl_append, hsum]
        simp only [List.foldl_cons, List.foldl_nil]
        omega

/-- The loop over the nodes, which hashes at least once. -/
def rootFrom (hash : α → α → α) (path : List α) (leaf : α) (i : Nat) (h : i < path.length) : α :=
  if h' : i + 1 < path.length then rootFrom hash path (hash leaf path[i]) (i + 1) h' else hash leaf path[i]
termination_by path.length - i

def root (hash : α → α → α) (path : List α) (leaf : α) : α :=
  if h : 0 < path.length then rootFrom hash path leaf 0 h else leaf

theorem rootFrom_eq_foldl (hash : α → α → α) (path : List α) (leaf : α) (i : Nat) (h : i < path.length) :
    rootFrom hash path leaf i h = (path.drop i).foldl hash leaf := by
  induction leaf, i, h using rootFrom.induct hash path with
  | case1 leaf i h h' ih =>
    rw [rootFrom, dite_eq_left h', ih, List.drop_eq_getElem_cons h, List.foldl_cons]
  | case2 leaf i h h' =>
    rw [rootFrom, dite_eq_right h', List.drop_eq_getElem_cons h, List.foldl_cons, List.drop_eq_nil_of_le (by omega),
      List.foldl_nil]

/-- An upgrade passes only for the root that hashes the pair of versions with every node of the path in order. -/
theorem root_IsTheHashOfEveryNodeInOrder (hash : α → α → α) (path : List α) (leaf : α) :
    root hash path leaf = path.foldl hash leaf := by
  rw [root]
  split
  · rw [rootFrom_eq_foldl, List.drop_zero]
  · rw [List.eq_nil_of_length_eq_zero (by omega : path.length = 0), List.foldl_nil]

end Factory
