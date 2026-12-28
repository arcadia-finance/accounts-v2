# FactoryGuardian.pause

Code: `src/guardians/FactoryGuardian.sol` `pause` (:66-68). Any caller, owner, guardian, flag and block time. The proofs run on `FactoryGuardianExtension`, which adds setters only.

| Claim | Status | Evidence |
|---|---|---|
| it reverts with `OnlyGuardian` for another caller, and for no other reason, at any time | proven | test/symbolic/guardians/FactoryGuardian.symbolic.t.sol:57 `prove_pause_PausesForTheGuardianAtAnyTime` |
| else it sets `createPaused`, and nothing else changes | proven | test/symbolic/guardians/FactoryGuardian.symbolic.t.sol:57 `prove_pause_PausesForTheGuardianAtAnyTime` |
