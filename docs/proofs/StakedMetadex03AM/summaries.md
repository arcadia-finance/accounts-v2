# StakedMetadex03AM.summaries

Code: `test/symbolic/asset-modules/StakedMetadex03AM/summaries/FixedPointMathLib.sol`. What this summary takes from the library of solmate. Every other answer and revert is a free word, the same one for the same inputs. `prove_calculateValueAndRiskFactors_*`, `prove_getValue_IsTheValue*` and `prove_getRiskFactors_*` of `StakedMetadex03AMValue_Symbolic_Test` run with `--remappings lib/solmate/src/utils/FixedPointMathLib.sol=test/symbolic/asset-modules/StakedMetadex03AM/summaries/FixedPointMathLib.sol`. On the library itself they do not finish, and give no result. Every other proof runs on the library.

| Claim | Status | Evidence |
|---|---|---|
| `mulDivDown` over 10,000 does not revert for two factors below 2^128 | proven | test/symbolic/asset-modules/DefaultUniswapV4AM/summaries/SummarisedLibraries.symbolic.t.sol:112 `prove_mulDivDown_OverTenThousandIsTheQuotient` |
| the factors it gets over 10,000 are below 2^128: the risk factor of the creditor is a uint16, and a risk factor weighted by value is at most 10,000 for factors of both assets of at most 10,000, also when the products wrap | proven | test/symbolic/lean/Proofs/StakedPositions.lean:321 `StakedPositions.weighted_BeforeTheRiskFactorIsAtMostTenThousand`, on the transcription of `src/asset-modules/abstracts/AbstractStakingAM.sol` (:275-288) |
| `mulDivDown` over 1e18 and `mulDivUp` revert without data when they revert | proven | read in `lib/solmate/src/utils/FixedPointMathLib.sol` (:36-70) |
