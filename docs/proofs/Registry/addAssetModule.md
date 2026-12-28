# Registry.addAssetModule

Code: `src/registries/RegistryL1.sol` `addAssetModule` (:147-152); `src/registries/RegistryL2.sol` `addAssetModule` (:217-222). Any owner, caller, module and flag. `RegistryL1_Symbolic_Test` and `RegistryL2_Symbolic_Test` both run each proof of `Registry.symbolic.t.sol`.

| Claim | Status | Evidence |
|---|---|---|
| it reverts for a caller that is not the owner and with `AssetModNotUnique` for a module that is added before, in this order, and for no other reason | proven | test/symbolic/registries/Registry.symbolic.t.sol:335 `prove_addAssetModule_AddsANewModuleOnceForTheOwner` |
| else it sets the flag of the module, and no other slot changes (`otherSlot` is any slot but the one that is written) | proven | test/symbolic/registries/Registry.symbolic.t.sol:335 `prove_addAssetModule_AddsANewModuleOnceForTheOwner` |
