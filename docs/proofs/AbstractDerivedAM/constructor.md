# AbstractDerivedAM.constructor

Code: `src/asset-modules/abstracts/AbstractDerivedAM.sol` `constructor` (:74-74). Any arguments and any stored words. The proofs run on `DerivedAMHarness`, where a mock answers any words for the functions without a body here (`_getUnderlyingAssets`, `_getUnderlyingAssetsAmounts`, `_calculateValueAndRiskFactors`).

| Claim | Status | Evidence |
|---|---|---|
| the owner, `REGISTRY` and `ASSET_TYPE` are the arguments | proven | test/symbolic/asset-modules/AbstractDerivedAM.symbolic.t.sol:269 `prove_constructor_SetsTheOwnerTheRegistryAndTheAssetType` |
| `riskParams`, `lastExposuresAsset` and `lastExposureAssetToUnderlyingAsset` return each field from its own bits of its own word | proven | test/symbolic/asset-modules/AbstractDerivedAM.symbolic.t.sol:284 `prove_riskParams_lastExposuresAsset_ReadThePackedWords` |
