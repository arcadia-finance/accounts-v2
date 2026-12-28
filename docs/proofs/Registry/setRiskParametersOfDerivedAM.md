# Registry.setRiskParametersOfDerivedAM

Code: `src/registries/RegistryL1.sol` `setRiskParametersOfDerivedAM` (:342-349); `src/registries/RegistryL2.sol` `setRiskParametersOfDerivedAM` (:417-424). Any caller and arguments. The creditor has one fixed address and any risk manager. The asset module is a mock that passes or reverts. `RegistryL1_Symbolic_Test` and `RegistryL2_Symbolic_Test` both run each proof of `Registry.symbolic.t.sol`.

| Claim | Status | Evidence |
|---|---|---|
| it reverts with `Unauthorized` for a caller that is not the risk manager of the creditor, then when the module reverts | proven | test/symbolic/registries/Registry.symbolic.t.sol:755 `prove_setRiskParametersOfDerivedAM_ForwardsTheCallOfTheRiskManager` |
| else the given asset module gets one call of `setRiskParameters` with the same arguments | proven | test/symbolic/registries/Registry.symbolic.t.sol:755 `prove_setRiskParametersOfDerivedAM_ForwardsTheCallOfTheRiskManager` |
