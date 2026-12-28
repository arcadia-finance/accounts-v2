# Registry.setRiskParametersOfPrimaryAsset

Code: `src/registries/RegistryL1.sol` `setRiskParametersOfPrimaryAsset` (:321-331); `src/registries/RegistryL2.sol` `setRiskParametersOfPrimaryAsset` (:396-406). Any caller and arguments, an asset with an asset module or none. The creditor has one fixed address and any risk manager. The asset module is a mock that passes or reverts. `RegistryL1_Symbolic_Test` and `RegistryL2_Symbolic_Test` both run each proof of `Registry.symbolic.t.sol`.

| Claim | Status | Evidence |
|---|---|---|
| it reverts with `Unauthorized` for a caller that is not the risk manager of the creditor, then for an asset without an asset module, then when the module reverts | proven | test/symbolic/registries/Registry.symbolic.t.sol:705 `prove_setRiskParametersOfPrimaryAsset_ForwardsTheCallOfTheRiskManager` |
| else the asset module of the asset gets one call of `setRiskParameters` with the same arguments | proven | test/symbolic/registries/Registry.symbolic.t.sol:705 `prove_setRiskParametersOfPrimaryAsset_ForwardsTheCallOfTheRiskManager` |
