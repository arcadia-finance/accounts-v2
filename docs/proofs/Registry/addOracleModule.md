# Registry.addOracleModule

Code: `src/registries/RegistryL1.sol` `addOracleModule` (:158-163); `src/registries/RegistryL2.sol` `addOracleModule` (:228-233). Any owner, caller, module and flag. `RegistryL1_Symbolic_Test` and `RegistryL2_Symbolic_Test` both run each proof of `Registry.symbolic.t.sol`.

| Claim | Status | Evidence |
|---|---|---|
| it reverts for a caller that is not the owner and with `OracleModNotUnique` for a module that is added before, in this order, and for no other reason | proven | test/symbolic/registries/Registry.symbolic.t.sol:365 `prove_addOracleModule_AddsANewModuleOnceForTheOwner` |
| else it sets the flag of the module, and no other slot changes (`otherSlot` is any slot but the one that is written) | proven | test/symbolic/registries/Registry.symbolic.t.sol:365 `prove_addOracleModule_AddsANewModuleOnceForTheOwner` |
