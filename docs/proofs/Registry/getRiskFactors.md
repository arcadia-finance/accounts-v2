# Registry.getRiskFactors

Code: `src/registries/RegistryL1.sol` `getRiskFactors` (:278-292); `src/registries/RegistryL2.sol` `getRiskFactors` (:348-362). Any assets and ids, in lists of equal length, equal ones included, each asset with any type and an asset module or none. The asset modules are mocks that answer any words or revert. The factors of a module fit a `uint16`, as its interface declares. `RegistryL1_Symbolic_Test` and `RegistryL2_Symbolic_Test` both run each proof of `Registry.symbolic.t.sol`.

| Claim | Status | Evidence |
|---|---|---|
| for up to three assets, it reverts exactly at the first asset without an asset module or whose module reverts | proven | test/symbolic/registries/Registry.symbolic.t.sol:659 `prove_getRiskFactors_ReturnsTheFactorsOfTheAssetModules` |
| for up to three assets, it else returns the factors the module of each asset returns for the creditor, in order | proven | test/symbolic/registries/Registry.symbolic.t.sol:659 `prove_getRiskFactors_ReturnsTheFactorsOfTheAssetModules` |
