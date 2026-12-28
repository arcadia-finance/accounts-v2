import Proofs.Evm

/-!
`AssetValuationLib` (`src/libraries/AssetValuationLib.sol`) on a list of any length. `loop` transcribes the for-loops of
`_calculateCollateralValue` (:43-45) and `_calculateLiquidationValue` (:59-61), and `calculate` their division (:46,
:62). `factor` is the member the loop reads. The transcription is checked against the code for lists of up to three
assets by the forge proofs `prove_calculateCollateralValue_IsTheSumOfTheProductsOverTenThousandOrPanicsOnOverflow` and
`prove_calculateLiquidationValue_IsTheSumOfTheProductsOverTenThousandOrPanicsOnOverflow`.
-/

open Evm

namespace AssetValuationLib

structure Asset where
  value : Nat
  collateralFactor : Nat
  liquidationFactor : Nat

def loop (factor : Asset → Nat) (sum : Nat) : List Asset → Option Nat
  | [] => some sum
  | asset :: assets =>
    (checkedMul asset.value (factor asset)).bind fun product =>
      (checkedAdd sum product).bind fun sum' => loop factor sum' assets

def calculate (factor : Asset → Nat) (assets : List Asset) : Option Nat :=
  (loop factor 0 assets).map (· / 10000)

/-- The sum over the list of value times factor. -/
def products (factor : Asset → Nat) (assets : List Asset) : Nat :=
  (assets.map fun asset => asset.value * factor asset).sum

theorem loop_eq (factor : Asset → Nat) (assets : List Asset) (sum : Nat) :
    loop factor sum assets =
      if sum + products factor assets < W ∨ assets = [] then some (sum + products factor assets) else none := by
  induction assets generalizing sum with
  | nil => simp [loop, products]
  | cons asset assets ih =>
    have hp : products factor (asset :: assets) = asset.value * factor asset + products factor assets := by
      simp [products]
    simp only [loop, checkedMul, checkedAdd, hp]
    by_cases h1 : asset.value * factor asset < W
    · by_cases h2 : sum + asset.value * factor asset < W
      · simp only [h1, h2, ite_true, Option.bind_some, ih]
        by_cases h3 : assets = []
        · subst h3; simp [products, h2]
        · simp [h3, Nat.add_assoc]
      · simp only [h1, h2, ite_true, ite_false, Option.bind_some, Option.bind_none]
        rw [ite_eq_right]; simp; omega
    · simp only [h1, ite_false, Option.bind_none]
      rw [ite_eq_right]; simp; omega

/-- On a list of any length, both values are the sum of the products over 10,000, and revert iff the sum exceeds a word. -/
theorem calculate_IsTheSumOfTheProductsOverTenThousandOrReverts (factor : Asset → Nat) (assets : List Asset) :
    calculate factor assets =
      if products factor assets < W then some (products factor assets / 10000) else none := by
  unfold calculate
  rw [loop_eq, Nat.zero_add]
  by_cases h : assets = []
  · subst h; simp [products, W]
  · by_cases h2 : products factor assets < W <;> simp [h, h2]

theorem products_mono {factor factor' : Asset → Nat} (assets : List Asset)
    (h : ∀ asset ∈ assets, factor asset ≤ factor' asset) : products factor assets ≤ products factor' assets := by
  induction assets with
  | nil => simp [products]
  | cons asset assets ih =>
    have hhead := Nat.mul_le_mul_left asset.value (h asset (by simp))
    have htail := ih fun a ha => h a (by simp [ha])
    simp only [products, List.map_cons, List.sum_cons] at *
    omega

theorem products_const (assets : List Asset) (c : Nat) :
    products (fun _ => c) assets = (assets.map Asset.value).sum * c := by
  induction assets with
  | nil => simp [products]
  | cons asset assets ih =>
    simp only [products, List.map_cons, List.sum_cons] at *
    rw [ih, Nat.add_mul]

/-- With `collateralFactor <= liquidationFactor <= 10,000` for every asset, the collateral value is at most the
liquidation value, and that at most the sum of the values. -/
theorem calculate_CollateralIsAtMostLiquidationIsAtMostTotal {assets : List Asset} {collateral liquidation : Nat}
    (hfactors : ∀ asset ∈ assets, asset.collateralFactor ≤ asset.liquidationFactor ∧ asset.liquidationFactor ≤ 10000)
    (hcollateral : calculate Asset.collateralFactor assets = some collateral)
    (hliquidation : calculate Asset.liquidationFactor assets = some liquidation) :
    collateral ≤ liquidation ∧ liquidation ≤ (assets.map Asset.value).sum := by
  rw [calculate_IsTheSumOfTheProductsOverTenThousandOrReverts] at hcollateral hliquidation
  have h1 := products_mono assets fun a ha => (hfactors a ha).1
  have h2 := products_mono (factor' := fun _ => 10000) assets fun a ha => (hfactors a ha).2
  rw [products_const] at h2
  split at hcollateral
  · split at hliquidation
    · rw [← Option.some.inj hcollateral, ← Option.some.inj hliquidation]
      refine ⟨Nat.div_le_div_right h1, ?_⟩
      exact Nat.div_le_of_le_mul (by omega)
    · exact nomatch hliquidation
  · exact nomatch hcollateral

/-- When the liquidation value does not revert, neither does the collateral value. -/
theorem calculate_CollateralReturnsWhenLiquidationDoes {assets : List Asset} {liquidation : Nat}
    (hfactors : ∀ asset ∈ assets, asset.collateralFactor ≤ asset.liquidationFactor)
    (hliquidation : calculate Asset.liquidationFactor assets = some liquidation) :
    ∃ collateral, calculate Asset.collateralFactor assets = some collateral := by
  rw [calculate_IsTheSumOfTheProductsOverTenThousandOrReverts] at hliquidation ⊢
  have h1 := products_mono assets hfactors
  split at hliquidation
  · rw [ite_eq_left (by omega)]; exact ⟨_, rfl⟩
  · exact nomatch hliquidation

end AssetValuationLib
