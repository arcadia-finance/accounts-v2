# StakedMetadex03AM.getRiskFactors

Code: `src/asset-modules/abstracts/AbstractStakingAM.sol` `getRiskFactors` (:229-250), `_calculateValueAndRiskFactors` (:262-294). Any creditor, module, id below 2^96, amount staked and risk factor of the creditor. The registry returns any rates, with risk factors of at most 10,000, or reverts with any word. `FixedPointMathLib` is a summary that answers a free word for the same inputs, on the facts of [summaries.md](summaries.md), so the claims hold for any such function.

| Claim | Status | Evidence |
|---|---|---|
| the risk factors are those of the value of one position, and it reverts only when that value does | proven | test/symbolic/asset-modules/StakedMetadex03AM/StakedMetadex03AMValue.symbolic.t.sol:273 `prove_getRiskFactors_AreThoseOfOnePosition`, test/symbolic/asset-modules/StakedMetadex03AM/StakedMetadex03AMValue.symbolic.t.sol:211 `prove_calculateValueAndRiskFactors_AreTheValueOfBothAmountsAndTheFactorsWeightedByValue` |
| the collateral factor is at most the liquidation factor, and both are at most 10,000, for a risk factor of at most 10,000, factors of both assets in that order and of at most 10,000, and a value below 2^256 / 10,000 | proven | test/symbolic/asset-modules/StakedMetadex03AM/StakedMetadex03AMValue.symbolic.t.sol:211 `prove_calculateValueAndRiskFactors_AreTheValueOfBothAmountsAndTheFactorsWeightedByValue`, test/symbolic/lean/Proofs/Factors.lean:38 `Factors.weighted_CollateralIsAtMostLiquidationIsAtMostTenThousand` |
