import Proofs.AssetValuationLib

/-!
The risk factors a derived asset module returns from `_calculateValueAndRiskFactors`, given the factors of its
underlying assets. `lowest` transcribes `UniswapV3AM` (:471-480), `DefaultUniswapV4AM` (:415-424), `SlipstreamAM`
(:471-480) and `AerodromePoolAM` (:447-456), and with two equal factors `StargateAM` (:223-226). `weighted` transcribes
`AbstractStakingAM` (:275-293), `WrappedAerodromeAM` (:273-295) and, with the lowest factors of the two principal assets
as the factors of the principal, `StakedSlipstreamAM` (:387-408). The sum of the products is unchecked there, so it is
taken modulo `W`, and a division by a sum of zero is zero here as it is there.
-/

open Evm AssetValuationLib

namespace Factors

def lowered (riskFactor factor : Nat) : Nat := riskFactor * factor / 10000

def lowest (riskFactor factor0 factor1 : Nat) : Nat := lowered riskFactor (min factor0 factor1)

def weighted (riskFactor : Nat) (factor : Asset → Nat) (assets : List Asset) : Nat :=
  lowered riskFactor (products factor assets % W / (assets.map Asset.value).sum)

theorem lowered_mono {riskFactor factor factor' : Nat} (hrisk : riskFactor ≤ 10000) (h : factor ≤ factor')
    (hfactor : factor' ≤ 10000) :
    lowered riskFactor factor ≤ lowered riskFactor factor' ∧ lowered riskFactor factor' ≤ 10000 := by
  refine ⟨Nat.div_le_div_right (Nat.mul_le_mul_left _ h), ?_⟩
  exact Nat.div_le_of_le_mul (Nat.mul_le_mul hrisk hfactor)

/-- The lowest factors of two underlying assets, lowered by the risk factor of the module, stay ordered and at most
10,000. -/
theorem lowest_CollateralIsAtMostLiquidationIsAtMostTenThousand {riskFactor c0 c1 l0 l1 : Nat}
    (hrisk : riskFactor ≤ 10000) (h0 : c0 ≤ l0 ∧ l0 ≤ 10000) (h1 : c1 ≤ l1 ∧ l1 ≤ 10000) :
    lowest riskFactor c0 c1 ≤ lowest riskFactor l0 l1 ∧ lowest riskFactor l0 l1 ≤ 10000 :=
  lowered_mono hrisk (by omega) (by omega)

/-- The factors weighted by value, lowered by the risk factor of the module, stay ordered and at most 10,000 when the
value of the asset times 10,000 fits a word. -/
theorem weighted_CollateralIsAtMostLiquidationIsAtMostTenThousand {riskFactor : Nat} {assets : List Asset}
    (hrisk : riskFactor ≤ 10000)
    (hfactors : ∀ asset ∈ assets, asset.collateralFactor ≤ asset.liquidationFactor ∧ asset.liquidationFactor ≤ 10000)
    (hvalue : (assets.map Asset.value).sum * 10000 < W) :
    weighted riskFactor Asset.collateralFactor assets ≤ weighted riskFactor Asset.liquidationFactor assets ∧
      weighted riskFactor Asset.liquidationFactor assets ≤ 10000 := by
  have h1 := products_mono assets fun a ha => (hfactors a ha).1
  have h2 := products_mono (factor' := fun _ => 10000) assets fun a ha => (hfactors a ha).2
  rw [products_const] at h2
  unfold weighted
  rw [Nat.mod_eq_of_lt (by omega), Nat.mod_eq_of_lt (by omega)]
  exact lowered_mono hrisk (Nat.div_le_div_right h1) (Nat.div_le_of_le_mul h2)

end Factors
