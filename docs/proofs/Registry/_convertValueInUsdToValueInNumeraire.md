# Registry._convertValueInUsdToValueInNumeraire

Code: `src/registries/RegistryL1.sol` `_convertValueInUsdToValueInNumeraire` (:762-776); `src/registries/RegistryL2.sol` `_convertValueInUsdToValueInNumeraire` (:843-857). Run through its three callers. Any value, and an asset module of the numeraire that is a mock with any answer, or none. `RegistryL1_Symbolic_Test` and `RegistryL2_Symbolic_Test` both run each proof of `Registry.symbolic.t.sol`.

| Claim | Status | Evidence |
|---|---|---|
| it returns the value in USD times 1e18 over the USD value of 1e18 of the numeraire, rounded down | proven | test/symbolic/registries/Registry.symbolic.t.sol:1341 `prove_getTotalValue_IsTheSumOfTheValuesInUsdInTheNumeraire`, test/symbolic/registries/Registry.symbolic.t.sol:1377 `prove_getCollateralValue_IsTheSumOfTheValuesInUsdTimesTheirCollateralFactorsInTheNumeraire`, test/symbolic/registries/Registry.symbolic.t.sol:1414 `prove_getLiquidationValue_IsTheSumOfTheValuesInUsdTimesTheirLiquidationFactorsInTheNumeraire` |
| it reverts exactly when the numeraire has no asset module or its module reverts, when that rate is zero and when the value in USD times 1e18 exceeds a word | proven | test/symbolic/registries/Registry.symbolic.t.sol:1341 `prove_getTotalValue_IsTheSumOfTheValuesInUsdInTheNumeraire`, test/symbolic/registries/Registry.symbolic.t.sol:1377 `prove_getCollateralValue_IsTheSumOfTheValuesInUsdTimesTheirCollateralFactorsInTheNumeraire`, test/symbolic/registries/Registry.symbolic.t.sol:1414 `prove_getLiquidationValue_IsTheSumOfTheValuesInUsdTimesTheirLiquidationFactorsInTheNumeraire` |
| a higher value in USD never has a lower value in the numeraire at the same rate | proven | test/symbolic/lean/Proofs/Registry.lean:68 `Registry.convert_mono` |
