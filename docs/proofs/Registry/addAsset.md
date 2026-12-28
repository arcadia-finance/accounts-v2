# Registry.addAsset

Code: `src/registries/RegistryL1.sol` `addAsset` (:191-199); `src/registries/RegistryL2.sol` `addAsset` (:261-269). Any caller, flags, type and asset. `RegistryL1_Symbolic_Test` and `RegistryL2_Symbolic_Test` both run each proof of `Registry.symbolic.t.sol`.

| Claim | Status | Evidence |
|---|---|---|
| it reverts with `OnlyAssetModule`, with `InvalidAssetType` for type 0 and with `AssetAlreadyInRegistry`, in this order, and for no other reason | proven | test/symbolic/registries/Registry.symbolic.t.sol:395 `prove_addAsset_AddsANewAssetOnceForItsAssetModule` |
| else it sets the flag of the asset and stores the type and the caller as its asset module, and no other slot changes (`otherSlot` is any slot but these two) | proven | test/symbolic/registries/Registry.symbolic.t.sol:395 `prove_addAsset_AddsANewAssetOnceForItsAssetModule` |
