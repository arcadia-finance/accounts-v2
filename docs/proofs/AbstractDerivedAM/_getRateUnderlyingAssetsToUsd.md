# AbstractDerivedAM._getRateUnderlyingAssetsToUsd

Code: `src/asset-modules/abstracts/AbstractDerivedAM.sol` `_getRateUnderlyingAssetsToUsd` (:96-116). Any creditor and keys. No module in src has more than three underlying assets. The registry does not revert. The proofs run on `DerivedAMHarness`, where a mock answers any words for the functions without a body here (`_getUnderlyingAssets`, `_getUnderlyingAssetsAmounts`, `_calculateValueAndRiskFactors`).

| Claim | Status | Evidence |
|---|---|---|
| for up to three underlying assets, it returns what `getValuesInUsdRecursive` of the registry returns for the address and id of each key and an amount of 1e18 of each, in order | proven | test/symbolic/asset-modules/AbstractDerivedAM.symbolic.t.sol:347 `prove_getRateUnderlyingAssetsToUsd_AsksTheRegistryForTheValueOfOneEther` |
