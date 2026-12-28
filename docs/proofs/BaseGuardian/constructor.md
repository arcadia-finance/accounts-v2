# BaseGuardian.constructor

Code: `src/guardians/BaseGuardian.sol` `constructor` (:66-66). Any owner.

| Claim | Status | Evidence |
|---|---|---|
| a new `RegistryGuardian` and a new `FactoryGuardian` have the given owner, no guardian, no pause and a `pauseTimestamp` of zero | proven | test/symbolic/guardians/RegistryGuardian.symbolic.t.sol:74 `prove_constructor_SetsTheOwnerWithoutAGuardianOrAPause`, test/symbolic/guardians/FactoryGuardian.symbolic.t.sol:46 `prove_constructor_SetsTheOwnerWithoutAGuardianOrAPause`, test/symbolic/Factory.symbolic.t.sol:346 `prove_constructor_SetsTheOwnerAndTheNames` for the `pauseTimestamp` of a `FactoryGuardian` |
