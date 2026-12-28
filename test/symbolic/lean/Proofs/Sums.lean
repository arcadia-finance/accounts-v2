/-!
The sum of a list of naturals when one entry is replaced.
-/

namespace Sums

theorem getD_le_sum (entries : List Nat) (i : Nat) : entries.getD i 0 ≤ entries.sum := by
  induction entries generalizing i with
  | nil => simp
  | cons entry entries ih =>
    cases i with
    | zero => simp
    | succ i =>
      have := ih i
      simp only [List.getD_cons_succ, List.sum_cons]
      omega

theorem sum_set {entries : List Nat} {i : Nat} (hi : i < entries.length) (entry : Nat) :
    (entries.set i entry).sum = entries.sum - entries.getD i 0 + entry := by
  induction entries generalizing i with
  | nil => simp at hi
  | cons head entries ih =>
    cases i with
    | zero => simp; omega
    | succ i =>
      have hle := getD_le_sum entries i
      have := ih (i := i) (by simpa using hi)
      simp only [List.set_cons_succ, List.getD_cons_succ, List.sum_cons]
      omega

theorem map_set_sum {α : Type} (f : α → Nat) {entries : List α} {i : Nat} (hi : i < entries.length)
    (default entry : α) :
    ((entries.set i entry).map f).sum + f (entries.getD i default) = (entries.map f).sum + f entry := by
  have hi' : i < (entries.map f).length := by simpa using hi
  have hget : (entries.map f).getD i 0 = f (entries.getD i default) := by
    simp [List.getD_eq_getElem?_getD, List.getElem?_eq_getElem hi]
  have hle := getD_le_sum (entries.map f) i
  rw [List.map_set, sum_set hi', hget]
  rw [hget] at hle
  omega

end Sums
