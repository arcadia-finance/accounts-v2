# StakedMetadex03CLAM.isAllowed

Code: `src/asset-modules/Slipstream/StakedSlipstreamAM.sol` `isAllowed` (:198-201). Any asset and id, and any owner of the id.

| Claim | Status | Evidence |
|---|---|---|
| it returns true exactly for the asset module itself with an id that has an owner | proven | test/symbolic/asset-modules/StakedMetadex03CLAM/StakedMetadex03CLAM_Value.symbolic.t.sol:195 `prove_isAllowed_IsTrueForItsOwnIdsWithAnOwner` |
