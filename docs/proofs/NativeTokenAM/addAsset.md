# NativeTokenAM.addAsset

Code: `src/asset-modules/native-token/NativeTokenAM.sol` `addAsset` (:58-69). Any caller, owner, sequence and stored words, for an asset without a stored sequence. The asset has one fixed address. The registry is a mock that gives any answer to the sequence check and any revert.

| Claim | Status | Evidence |
|---|---|---|
| reverts at its first failing check: `UNAUTHORIZED` unless the owner calls, a revert of the sequence check, `BadOracleSequence` for a failed check, a revert of `addAsset` of the registry | proven | test/symbolic/asset-modules/NativeTokenAM/NativeTokenAM.symbolic.t.sol:69 `prove_addAsset_RevertsAtItsFirstFailingCheckAndElseStoresTheAsset` |
| adds the asset to the registry, sets its flag and its sequence, and changes nothing else | proven | test/symbolic/asset-modules/NativeTokenAM/NativeTokenAM.symbolic.t.sol:69 `prove_addAsset_RevertsAtItsFirstFailingCheckAndElseStoresTheAsset` |
| stores the unit of the module | proven | test/symbolic/asset-modules/NativeTokenAM/NativeTokenAM.symbolic.t.sol:97 `prove_addAsset_StoresTheUnitOfTheModule` |
