# AbstractAM._getKeyFromAsset

Code: `src/asset-modules/abstracts/AbstractAM.sol` `_getKeyFromAsset` (:97-103). Any address and id. Two ids that are equal modulo 2^96 share a key.

| Claim | Status | Evidence |
|---|---|---|
| the key is the address in its lowest 160 bits and the id modulo 2^96 in the others | proven | test/symbolic/asset-modules/AbstractAM.symbolic.t.sol:64 `prove_getKeyFromAsset_IsTheAddressAndTheIdModuloTwoPow96` |
| for an id below 2^96, `_getAssetFromKey` returns the asset and the id, so two such assets never share a key | proven | test/symbolic/asset-modules/AbstractAM.symbolic.t.sol:84 `prove_getAssetFromKey_getKeyFromAsset_AreInverseForIdsBelowTwoPow96` |
