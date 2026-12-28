# Registry.addOracle

Code: `src/registries/RegistryL1.sol` `addOracle` (:209-218); `src/registries/RegistryL2.sol` `addOracle` (:279-288). Any caller, flag and counter. `RegistryL1_Symbolic_Test` and `RegistryL2_Symbolic_Test` both run each proof of `Registry.symbolic.t.sol`.

| Claim | Status | Evidence |
|---|---|---|
| it reverts with `OnlyOracleModule` for another caller, and for no other reason | proven | test/symbolic/registries/Registry.symbolic.t.sol:440 `prove_addOracle_GivesTheNextIdToItsOracleModule` |
| else it returns `oracleCounter`, stores the caller as the oracle module of that id and raises the counter by one modulo 2^256, and no other slot changes (`otherSlot` is any slot but these two) | proven | test/symbolic/registries/Registry.symbolic.t.sol:440 `prove_addOracle_GivesTheNextIdToItsOracleModule` |
