# Emissions.isMintable

Code: `src/asset-modules/Metadex03/libraries/Emissions.sol` `isMintable` (:52-55), called through a harness. The leaf voter returns any word or reverts with any word.

| Claim | Status | Evidence |
|---|---|---|
| is true exactly for the statuses `Active` and `Sunset` | proven | test/symbolic/asset-modules/Emissions/Emissions.symbolic.t.sol:159 `prove_isMintable_IsTrueOnlyForAnActiveOrSunsetChain` |
| reverts only with the reason of the leaf voter, or without data for a word that is not a status | proven | test/symbolic/asset-modules/Emissions/Emissions.symbolic.t.sol:159 `prove_isMintable_IsTrueOnlyForAnActiveOrSunsetChain` |
