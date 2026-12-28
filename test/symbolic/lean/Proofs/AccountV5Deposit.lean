import Proofs.Registry

/-!
The collateral value of an account before and after a deposit, for any number of stored and deposited assets.

`Deposited` relates the assets that `generateAssetData` (`src/accounts/AccountV5.sol:1467-1516`) lists before and after
`deposit`: a deposited asset has a larger amount or is new, every other asset keeps its place and its amount. This
restates the stored words of `prove_deposit_StoresAnERC20Once`, `prove_deposit_StoresAnERC721` and
`prove_deposit_StoresAnERC1155Once`. Its hypothesis is that the asset modules do not value a larger amount of an asset
lower and give it the same collateral factor. The values are those of `Registry`.
-/

open AssetValuationLib Registry

namespace AccountV5Deposit

inductive Deposited : List Asset → List Asset → Prop where
  | none : Deposited [] []
  | kept {asset asset' : Asset} {assets assets' : List Asset} (hvalue : asset.value ≤ asset'.value)
      (hfactor : asset.collateralFactor = asset'.collateralFactor) (h : Deposited assets assets') :
      Deposited (asset :: assets) (asset' :: assets')
  | added {asset : Asset} {assets assets' : List Asset} (h : Deposited assets assets') :
      Deposited assets (asset :: assets')

theorem products_le {minUsdValue : Nat} {assets assets' : List Asset} (h : Deposited assets assets') :
    products Asset.collateralFactor (assets.map (valueInUsd minUsdValue)) ≤
      products Asset.collateralFactor (assets'.map (valueInUsd minUsdValue)) := by
  induction h with
  | none => exact Nat.le_refl _
  | @kept asset asset' _ _ hvalue hfactor _ ih =>
    have hdust : (valueInUsd minUsdValue asset).value ≤ (valueInUsd minUsdValue asset').value := by
      simp only [valueInUsd]
      omega
    have hhead := Nat.mul_le_mul_right asset.collateralFactor hdust
    simp only [products, List.map_cons, List.sum_cons] at ih ⊢
    simp only [valueInUsd, ← hfactor] at hhead ih ⊢
    omega
  | added _ ih =>
    simp only [products, List.map_cons, List.sum_cons] at ih ⊢
    omega

/-- In USD and in every numeraire, a deposit does not lower the collateral value of the account. -/
theorem deposit_DoesNotLowerTheCollateralValue {rate : Option Nat} {minUsdValue : Nat} {assets assets' : List Asset}
    {value value' : Nat} (h : Deposited assets assets')
    (hbefore : collateralValue rate (assets.map (valueInUsd minUsdValue)) = some value)
    (hafter : collateralValue rate (assets'.map (valueInUsd minUsdValue)) = some value') : value ≤ value' := by
  unfold collateralValue at hbefore hafter
  obtain ⟨inUsd, hb, hb'⟩ := Option.bind_eq_some_iff.mp hbefore
  obtain ⟨inUsd', ha, ha'⟩ := Option.bind_eq_some_iff.mp hafter
  rw [calculate_IsTheSumOfTheProductsOverTenThousandOrReverts] at hb ha
  split at hb <;> split at ha <;> simp only [Option.some.injEq, reduceCtorEq] at hb ha
  have := Nat.div_le_div_right (c := 10000) (products_le (minUsdValue := minUsdValue) h)
  exact convert_mono (by omega) hb' ha'

end AccountV5Deposit
