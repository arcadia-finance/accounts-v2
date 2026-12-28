# StakedMetadex03AM.isAllowed

Code: `src/asset-modules/abstracts/AbstractStakingAM.sol` `isAllowed` (:166-168). Any asset, id and last position.

| Claim | Status | Evidence |
|---|---|---|
| is true exactly for the module itself and an id of at most that of the last position, so also for zero and for a burned position | proven | test/symbolic/asset-modules/StakedMetadex03AM/StakedMetadex03AM.symbolic.t.sol:193 `prove_isAllowed_IsTrueForTheIdsUpToTheLastPosition` |
