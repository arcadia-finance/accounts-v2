import Proofs.AssetValuationLib

/-!
The values of an account in `RegistryL1` (:594-618, :671-776) and `RegistryL2` (:671-695, :749-857), on a list of any
length. `valueInUsd` transcribes one step of the for-loop of `getValuesInUsd`, `sumLoop` the for-loop of
`getTotalValue`, and `convert` the numeraire branch of `getTotalValue`, `getCollateralValue` and `getLiquidationValue`
with `_convertValueInUsdToValueInNumeraire`. A `rate` of `none` is a value in USD. The transcription is checked against
the code for lists of up to three assets by the forge proofs
`prove_getValuesInUsd_ReturnsTheValuesOfTheAssetModulesMinusMinUsdValueDownToZero`,
`prove_getTotalValue_IsTheSumOfTheValuesInUsdInTheNumeraire`,
`prove_getCollateralValue_IsTheSumOfTheValuesInUsdTimesTheirCollateralFactorsInTheNumeraire` and
`prove_getLiquidationValue_IsTheSumOfTheValuesInUsdTimesTheirLiquidationFactorsInTheNumeraire`.
-/

open Evm AssetValuationLib

namespace Registry

def valueInUsd (minUsdValue : Nat) (asset : Asset) : Asset :=
  { asset with value := asset.value - minUsdValue }

def sumLoop (sum : Nat) : List Asset → Option Nat
  | [] => some sum
  | asset :: assets => (checkedAdd sum asset.value).bind fun sum' => sumLoop sum' assets

def convert (rate : Option Nat) (value : Nat) : Option Nat :=
  match rate with
  | none => some value
  | some rate => mulDivDown value (10 ^ 18) rate

def totalValue (rate : Option Nat) (values : List Asset) : Option Nat := (sumLoop 0 values).bind (convert rate)
def collateralValue (rate : Option Nat) (values : List Asset) : Option Nat :=
  (calculate Asset.collateralFactor values).bind (convert rate)
def liquidationValue (rate : Option Nat) (values : List Asset) : Option Nat :=
  (calculate Asset.liquidationFactor values).bind (convert rate)

theorem sumLoop_eq (values : List Asset) (sum : Nat) :
    sumLoop sum values =
      if sum + (values.map Asset.value).sum < W ∨ values = [] then some (sum + (values.map Asset.value).sum)
      else none := by
  induction values generalizing sum with
  | nil => simp [sumLoop]
  | cons asset assets ih =>
    simp only [sumLoop, checkedAdd, List.map_cons, List.sum_cons]
    by_cases h1 : sum + asset.value < W
    · simp only [h1, ite_true, Option.bind_some, ih]
      by_cases h2 : assets = []
      · subst h2; simp [h1]
      · simp [h2, Nat.add_assoc]
    · simp only [h1, ite_false, Option.bind_none]
      rw [ite_eq_right]; simp; omega

/-- On a list of any length, the total value in USD is the sum of the values, each minus `minUsdValue` down to
zero. It reverts iff that sum exceeds a word. -/
theorem totalValue_InUsdIsTheSumOfTheValuesMinusMinUsdValueDownToZero (minUsdValue : Nat) (assets : List Asset) :
    totalValue none (assets.map (valueInUsd minUsdValue)) =
      let sum := (assets.map fun asset => asset.value - minUsdValue).sum
      if sum < W then some sum else none := by
  have hmap : (assets.map (valueInUsd minUsdValue)).map Asset.value =
      assets.map fun asset => asset.value - minUsdValue := by
    simp [List.map_map, Function.comp_def, valueInUsd]
  simp only [totalValue, sumLoop_eq, hmap, Nat.zero_add]
  by_cases h : assets = []
  · subst h; simp [convert, W]
  · by_cases h2 : (assets.map fun asset => asset.value - minUsdValue).sum < W <;>
      simp [h, h2, convert]

theorem convert_mono {rate : Option Nat} {value value' result result' : Nat} (h : value ≤ value')
    (h1 : convert rate value = some result) (h2 : convert rate value' = some result') : result ≤ result' := by
  cases rate with
  | none => simp only [convert, Option.some.injEq] at h1 h2; omega
  | some rate => exact mulDivDown_mono h h1 h2

/-- With `collateralFactor <= liquidationFactor <= 10,000` for every asset, the collateral value is at most the
liquidation value, and that at most the total value, in USD and in every numeraire. -/
theorem values_CollateralIsAtMostLiquidationIsAtMostTotalInEveryNumeraire {rate : Option Nat} {values : List Asset}
    {collateral liquidation total : Nat}
    (hfactors : ∀ asset ∈ values, asset.collateralFactor ≤ asset.liquidationFactor ∧ asset.liquidationFactor ≤ 10000)
    (hcollateral : collateralValue rate values = some collateral)
    (hliquidation : liquidationValue rate values = some liquidation)
    (htotal : totalValue rate values = some total) :
    collateral ≤ liquidation ∧ liquidation ≤ total := by
  unfold collateralValue at hcollateral
  unfold liquidationValue at hliquidation
  unfold totalValue at htotal
  obtain ⟨collateralInUsd, hc, hc'⟩ := Option.bind_eq_some_iff.mp hcollateral
  obtain ⟨liquidationInUsd, hl, hl'⟩ := Option.bind_eq_some_iff.mp hliquidation
  obtain ⟨totalInUsd, ht, ht'⟩ := Option.bind_eq_some_iff.mp htotal
  have horder := calculate_CollateralIsAtMostLiquidationIsAtMostTotal hfactors hc hl
  rw [sumLoop_eq, Nat.zero_add] at ht
  split at ht
  · have := Option.some.inj ht
    exact ⟨convert_mono horder.1 hc' hl', convert_mono (by omega) hl' ht'⟩
  · exact nomatch ht

/-- When the liquidation value returns, so does the collateral value. -/
theorem collateralValue_ReturnsWhenLiquidationValueDoes {rate : Option Nat} {values : List Asset} {liquidation : Nat}
    (hfactors : ∀ asset ∈ values, asset.collateralFactor ≤ asset.liquidationFactor ∧ asset.liquidationFactor ≤ 10000)
    (hliquidation : liquidationValue rate values = some liquidation) :
    ∃ collateral, collateralValue rate values = some collateral := by
  unfold liquidationValue at hliquidation
  obtain ⟨liquidationInUsd, hl, hl'⟩ := Option.bind_eq_some_iff.mp hliquidation
  obtain ⟨collateralInUsd, hc⟩ := calculate_CollateralReturnsWhenLiquidationDoes (fun a ha => (hfactors a ha).1) hl
  have hle := (calculate_CollateralIsAtMostLiquidationIsAtMostTotal hfactors hc hl).1
  unfold collateralValue
  rw [hc, Option.bind_some]
  cases rate with
  | none => exact ⟨_, rfl⟩
  | some rate =>
    simp only [convert, mulDivDown] at hl' ⊢
    split at hl'
    · rename_i h
      have := Nat.mul_le_mul_right (10 ^ 18) hle
      rw [ite_eq_left ⟨h.1, by omega⟩]
      exact ⟨_, rfl⟩
    · exact nomatch hl'

end Registry
