# Registry.batchGetAssetTypes

Code: `src/registries/RegistryL1.sol` `batchGetAssetTypes` (:365-374); `src/registries/RegistryL2.sol` `batchGetAssetTypes` (:440-449). Any assets, equal ones included, each with any type. `RegistryL1_Symbolic_Test` and `RegistryL2_Symbolic_Test` both run each proof of `Registry.symbolic.t.sol`.

| Claim | Status | Evidence |
|---|---|---|
| for up to three assets, it reverts with `UnknownAsset` exactly when one has type 0, and else returns the stored type of each, in order | proven | test/symbolic/registries/Registry.symbolic.t.sol:531 `prove_batchGetAssetTypes_ReturnsTheTypeOfEveryKnownAsset` |
