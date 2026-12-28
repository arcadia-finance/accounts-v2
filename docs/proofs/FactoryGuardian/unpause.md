# FactoryGuardian.unpause

Code: `src/guardians/FactoryGuardian.sol` `unpause` (:77-79), `unpause` (:85-87). Any caller, owner, guardian and flag. The proofs run on `FactoryGuardianExtension`, which adds setters only.

| Claim | Status | Evidence |
|---|---|---|
| `unpause(bool)` reverts for a caller that is not the owner, and for no other reason | proven | test/symbolic/guardians/FactoryGuardian.symbolic.t.sol:84 `prove_unpause_WithFlag_ClearsButNeverSetsTheFlagForTheOwner` |
| after `unpause(bool)` the flag is set exactly when it was set and the argument is true, and nothing else changes | proven | test/symbolic/guardians/FactoryGuardian.symbolic.t.sol:84 `prove_unpause_WithFlag_ClearsButNeverSetsTheFlagForTheOwner` |
| `unpause()` reverts with `FunctionNotImplemented` for every caller and state | proven | test/symbolic/guardians/FactoryGuardian.symbolic.t.sol:111 `prove_unpause_AlwaysReverts` |
