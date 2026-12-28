# Registry.setRiskParameters

Code: `src/registries/RegistryL1.sol` `setRiskParameters` (:303-308); `src/registries/RegistryL2.sol` `setRiskParameters` (:376-383). Any caller and parameters. The creditor has one fixed address and any risk manager.

| Claim | Status | Evidence |
|---|---|---|
| it reverts with `Unauthorized` for a caller that is not the risk manager of the creditor, and for no other reason | proven | test/symbolic/registries/RegistryL1.symbolic.t.sol:55 `prove_riskParams_setRiskParameters_StoreAndReadTheParametersOfTheRiskManager`, test/symbolic/registries/RegistryL2.symbolic.t.sol:221 `prove_riskParams_setRiskParameters_StoreAndReadTheParametersOfTheRiskManager` |
| else it stores `minUsdValue`, `maxRecursiveCalls` and on `RegistryL2` `gracePeriod`, `riskParams` returns each of them, and no other slot changes (`otherSlot` is any slot but the one that is written) | proven | test/symbolic/registries/RegistryL1.symbolic.t.sol:55 `prove_riskParams_setRiskParameters_StoreAndReadTheParametersOfTheRiskManager`, test/symbolic/registries/RegistryL2.symbolic.t.sol:221 `prove_riskParams_setRiskParameters_StoreAndReadTheParametersOfTheRiskManager` |
