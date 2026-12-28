# Metadex03PoolAM.getRiskFactors

Code: `src/asset-modules/Aerodrome-Finance/AerodromePoolAM.sol` `getRiskFactors` (:387-419). Any creditor, asset, id, risk factor of the creditor and two stored tokens. The registry returns any factors of both tokens or reverts with any word.

| Claim | Status | Evidence |
|---|---|---|
| each factor is the lowest factor of both tokens times the risk factor of the creditor over 10,000, rounded down | proven | test/symbolic/asset-modules/Metadex03PoolAM/Metadex03PoolAM.symbolic.t.sol:434 `prove_getRiskFactors_AreTheLowestOfBothTokensTimesTheRiskFactorOfTheCreditor`, test/symbolic/asset-modules/DefaultUniswapV4AM/summaries/SummarisedLibraries.symbolic.t.sol:112 `prove_mulDivDown_OverTenThousandIsTheQuotient` |
| reverts only with the reason of the registry | proven | test/symbolic/asset-modules/Metadex03PoolAM/Metadex03PoolAM.symbolic.t.sol:434 `prove_getRiskFactors_AreTheLowestOfBothTokensTimesTheRiskFactorOfTheCreditor` |
