# AbstractDerivedAM._getAndUpdateExposureAsset

Code: `src/asset-modules/abstracts/AbstractDerivedAM.sol` `_getAndUpdateExposureAsset` (:532-545). Any creditor, key, delta and stored words. The proofs run on `DerivedAMHarness`, where a mock answers any words for the functions without a body here (`_getUnderlyingAssets`, `_getUnderlyingAssetsAmounts`, `_calculateValueAndRiskFactors`).

| Claim | Status | Evidence |
|---|---|---|
| it returns and stores `lastExposureAsset` plus the delta, or zero when that is negative | proven | test/symbolic/asset-modules/AbstractDerivedAM.symbolic.t.sol:443 `prove_getAndUpdateExposureAsset_AddsTheDeltaDownToZeroAndFitsUint112` |
| it reverts exactly for a delta of `type(int256).min` (a panic) and for a new exposure above `type(uint112).max`: the cast loses no bit | proven | test/symbolic/asset-modules/AbstractDerivedAM.symbolic.t.sol:443 `prove_getAndUpdateExposureAsset_AddsTheDeltaDownToZeroAndFitsUint112` |
| `lastUsdExposureAsset` of the same word and every other slot stay the same (`otherSlot` is any slot but the one that is written) | proven | test/symbolic/asset-modules/AbstractDerivedAM.symbolic.t.sol:443 `prove_getAndUpdateExposureAsset_AddsTheDeltaDownToZeroAndFitsUint112` |
