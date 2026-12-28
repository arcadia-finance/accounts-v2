# Registry.constructor

Code: `src/registries/RegistryL1.sol` `constructor` (:135-137); `src/registries/RegistryL2.sol` `constructor` (:156-163). Any owner, factory and answer of the oracle, whose first and fifth words fit a `uint80`.

| Claim | Status | Evidence |
|---|---|---|
| on `RegistryL1`, the owner and `FACTORY` are the arguments | proven | test/symbolic/registries/RegistryL1.symbolic.t.sol:45 `prove_constructor_SetsTheOwnerAndTheFactory` |
| on `RegistryL2`, the owner, `FACTORY` and `sequencerUptimeOracle` are the arguments when the oracle answers 1, or answers with a `startedAt` of at most the block time | proven | test/symbolic/registries/RegistryL2.symbolic.t.sol:110 `prove_constructor_PassesForASequencerUptimeOracleThatAnswers` |
| on `RegistryL2`, it reverts with `OracleReverting` for an oracle that reverts, and panics for an answer other than 1 with `startedAt` after the block time | proven | test/symbolic/registries/RegistryL2.symbolic.t.sol:110 `prove_constructor_PassesForASequencerUptimeOracleThatAnswers` |
| `inRegistry`, `isAssetModule`, `isOracleModule`, `oracleToOracleModule` and `assetToAssetInformation` return each field from its own bits of its own word | proven | test/symbolic/registries/Registry.symbolic.t.sol:476 `prove_inRegistry_isAssetModule_isOracleModule_oracleToOracleModule_assetToAssetInformation_ReadTheirWords`, on both contracts |
