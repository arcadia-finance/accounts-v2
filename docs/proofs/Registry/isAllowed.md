# Registry.isAllowed

Code: `src/registries/RegistryL1.sol` `isAllowed` (:175-182); `src/registries/RegistryL2.sol` `isAllowed` (:245-252). Any asset and id, with an asset module or none. The asset module is a mock that answers a boolean or reverts. `RegistryL1_Symbolic_Test` and `RegistryL2_Symbolic_Test` both run each proof of `Registry.symbolic.t.sol`.

| Claim | Status | Evidence |
|---|---|---|
| it returns false for an asset without an asset module | proven | test/symbolic/registries/Registry.symbolic.t.sol:501 `prove_isAllowed_IsTheAnswerOfTheAssetModuleAndFalseForAnUnknownAsset` |
| else it returns the answer of the module, or reverts when the module does | proven | test/symbolic/registries/Registry.symbolic.t.sol:501 `prove_isAllowed_IsTheAnswerOfTheAssetModuleAndFalseForAnUnknownAsset` |
