# Registry.getUsdValueExposureToUnderlyingAssetAfterDeposit

Code: `src/registries/RegistryL1.sol` `getUsdValueExposureToUnderlyingAssetAfterDeposit` (:471-488); `src/registries/RegistryL2.sol` `getUsdValueExposureToUnderlyingAssetAfterDeposit` (:546-563). Any caller, flag and arguments, an underlying asset with an asset module or none. The asset module is a mock that answers any words or reverts. On `RegistryL2` the sequencer uptime oracle answers that the sequencer is down, and the function does not depend on it. `RegistryL1_Symbolic_Test` and `RegistryL2_Symbolic_Test` both run each proof of `Registry.symbolic.t.sol`.

| Claim | Status | Evidence |
|---|---|---|
| it reverts with `OnlyAssetModule` for another caller, then for an underlying asset without an asset module, then when the module reverts | proven | test/symbolic/registries/Registry.symbolic.t.sol:1108 `prove_getUsdValueExposureToUnderlyingAssetAfterDeposit_ForwardsTheCallOfAnAssetModule` |
| else the asset module of the underlying asset gets one call of `processIndirectDeposit` with the same arguments, and its answer is returned | proven | test/symbolic/registries/Registry.symbolic.t.sol:1108 `prove_getUsdValueExposureToUnderlyingAssetAfterDeposit_ForwardsTheCallOfAnAssetModule` |
