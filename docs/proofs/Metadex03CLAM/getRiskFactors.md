# Metadex03CLAM.getRiskFactors

Code: `src/asset-modules/Slipstream/SlipstreamAM.sol` `getRiskFactors` (:409-443). Any creditor, asset, id, risk factor of the creditor and stored tokens. Without stored tokens the id is at most the maximum uint96. The registry returns any factors of both tokens or reverts with any word. FixedPointMathLib is a summary, on the facts of [summaries.md](../DefaultUniswapV4AM/summaries.md).

| Claim | Status | Evidence |
|---|---|---|
| each factor is the lowest factor of both tokens times the risk factor of the creditor over 10,000, rounded down | proven | test/symbolic/asset-modules/DefaultUniswapV4AM/PositionAM.symbolic.t.sol:351 `prove_getRiskFactors_AreTheLowestOfBothTokensTimesTheRiskFactorOfTheCreditor`, test/symbolic/asset-modules/DefaultUniswapV4AM/summaries/SummarisedLibraries.symbolic.t.sol:112 `prove_mulDivDown_OverTenThousandIsTheQuotient` |
| it takes the stored tokens, and those of the position manager for a position that is not stored | proven | test/symbolic/asset-modules/DefaultUniswapV4AM/PositionAM.symbolic.t.sol:351 `prove_getRiskFactors_AreTheLowestOfBothTokensTimesTheRiskFactorOfTheCreditor` |
| it reverts only with the reason of the registry, or of the position manager for a position that is not stored | proven | test/symbolic/asset-modules/DefaultUniswapV4AM/PositionAM.symbolic.t.sol:351 `prove_getRiskFactors_AreTheLowestOfBothTokensTimesTheRiskFactorOfTheCreditor` |
