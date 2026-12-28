# RegistryGuardian.pause

Code: `src/guardians/RegistryGuardian.sol` `pause` (:72-76). Any caller, owner, guardian, flags, last pause and block time below 2^96, and any word in any slot after the two of these fields. The proofs run on `RegistryGuardianExtension`, which adds setters only.

| Claim | Status | Evidence |
|---|---|---|
| it reverts with `OnlyGuardian` for another caller and with `CoolDownPeriodNotPassed` until `block.timestamp > pauseTimestamp + 1,441 minutes`, in this order, and for no other reason | proven | test/symbolic/guardians/RegistryGuardian.symbolic.t.sol:125 `prove_pause_PausesForTheGuardianLaterThan1441MinutesAfterTheLastPause` |
| else it sets both flags and stores the block time, and nothing else changes | proven | test/symbolic/guardians/RegistryGuardian.symbolic.t.sol:125 `prove_pause_PausesForTheGuardianLaterThan1441MinutesAfterTheLastPause` |
