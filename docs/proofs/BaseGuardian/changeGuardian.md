# BaseGuardian.changeGuardian

Code: `src/guardians/BaseGuardian.sol` `changeGuardian` (:76-78), `onlyGuardian` (:43-46), `afterCoolDownOf` (:53-57). Any caller, owner, guardian, flags, last pause and block time below 2^96, and any word in any slot after the two of these fields. The proofs run on `RegistryGuardianExtension`, which adds setters only.

| Claim | Status | Evidence |
|---|---|---|
| it reverts for a caller that is not the owner, and for no other reason | proven | test/symbolic/guardians/RegistryGuardian.symbolic.t.sol:105 `prove_changeGuardian_ReplacesTheGuardianForTheOwner` |
| else it replaces the guardian, and nothing else changes | proven | test/symbolic/guardians/RegistryGuardian.symbolic.t.sol:105 `prove_changeGuardian_ReplacesTheGuardianForTheOwner` |
| the inherited `transferOwnership` replaces the owner for the owner only, and nothing else changes | proven | test/symbolic/guardians/RegistryGuardian.symbolic.t.sol:87 `prove_transferOwnership_ReplacesTheOwnerForTheOwner` |
| `onlyGuardian` passes for the guardian only and reverts with `OnlyGuardian` for every other caller | proven | test/symbolic/guardians/RegistryGuardian.symbolic.t.sol:125 `prove_pause_PausesForTheGuardianLaterThan1441MinutesAfterTheLastPause`, test/symbolic/guardians/FactoryGuardian.symbolic.t.sol:57 `prove_pause_PausesForTheGuardianAtAnyTime` |
| for the two periods src uses, `afterCoolDownOf(period)` passes exactly when `block.timestamp > pauseTimestamp + period`, and else reverts with `CoolDownPeriodNotPassed` | proven | test/symbolic/guardians/RegistryGuardian.symbolic.t.sol:125 `prove_pause_PausesForTheGuardianLaterThan1441MinutesAfterTheLastPause`, test/symbolic/guardians/RegistryGuardian.symbolic.t.sol:172 `prove_unpause_ClearsOnlyTheWithdrawFlagLaterThan1440MinutesAfterTheLastPause` |
