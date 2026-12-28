# AbstractPrimaryAM.getRiskFactors

Code: `src/asset-modules/abstracts/AbstractPrimaryAM.sol` `getRiskFactors` (:151-160). Any creditor, asset, id and stored words. The proofs run on `PrimaryAMMock`, which adds no line to the function.

| Claim | Status | Evidence |
|---|---|---|
| it never reverts and returns the stored factors of the creditor for the asset | proven | test/symbolic/asset-modules/AbstractPrimaryAM.symbolic.t.sol:224 `prove_getRiskFactors_ReturnsTheStoredFactors` |
