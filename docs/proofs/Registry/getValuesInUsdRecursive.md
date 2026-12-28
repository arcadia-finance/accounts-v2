# Registry.getValuesInUsdRecursive

Code: `src/registries/RegistryL1.sol` `getValuesInUsdRecursive` (:565-582); `src/registries/RegistryL2.sol` `getValuesInUsdRecursive` (:642-659). Any assets, ids and amounts, in lists of equal length, equal ones included, each asset with any type and an asset module or none. The asset modules are mocks that answer any words or revert. On `RegistryL2` the sequencer uptime oracle answers that the sequencer is down, and the function does not depend on it. `RegistryL1_Symbolic_Test` and `RegistryL2_Symbolic_Test` both run each proof of `Registry.symbolic.t.sol`.

| Claim | Status | Evidence |
|---|---|---|
| for up to three assets, it reverts exactly at the first without an asset module or whose module reverts | proven | test/symbolic/registries/Registry.symbolic.t.sol:1214 `prove_getValuesInUsdRecursive_ReturnsTheValuesOfTheAssetModules` |
| for up to three assets, it else returns the value and the factors `getValue` of the module of each returns, in order, without `minUsdValue` | proven | test/symbolic/registries/Registry.symbolic.t.sol:1214 `prove_getValuesInUsdRecursive_ReturnsTheValuesOfTheAssetModules` |
