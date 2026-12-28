# AbstractAM._getAssetFromKey

Code: `src/asset-modules/abstracts/AbstractAM.sol` `_getAssetFromKey` (:111-120). Any word.

| Claim | Status | Evidence |
|---|---|---|
| for every word, the address is its lowest 160 bits and the id the 96 bits above them | proven | test/symbolic/asset-modules/AbstractAM.symbolic.t.sol:74 `prove_getAssetFromKey_ReadsTheAddressAndTheIdOfAnyWord` |
| `_getKeyFromAsset` of the result is the same word | proven | test/symbolic/asset-modules/AbstractAM.symbolic.t.sol:84 `prove_getAssetFromKey_getKeyFromAsset_AreInverseForIdsBelowTwoPow96` |
