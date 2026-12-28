# RegistryGuardian.unpause

Code: `src/guardians/RegistryGuardian.sol` `unpause` (:86-90), `unpause` (:97-99). Any caller, owner, guardian, flags, last pause and block time below 2^96, and any word in any slot after the two of these fields. The proofs run on `RegistryGuardianExtension`, which adds setters only.

| Claim | Status | Evidence |
|---|---|---|
| `unpause()` reverts with `CoolDownPeriodNotPassed` until `block.timestamp > pauseTimestamp + 1,440 minutes`, and else passes for every caller | proven | test/symbolic/guardians/RegistryGuardian.symbolic.t.sol:172 `prove_unpause_ClearsOnlyTheWithdrawFlagLaterThan1440MinutesAfterTheLastPause` |
| `unpause()` clears `withdrawPaused`, and `depositPaused` and every other field stay the same | proven | test/symbolic/guardians/RegistryGuardian.symbolic.t.sol:172 `prove_unpause_ClearsOnlyTheWithdrawFlagLaterThan1440MinutesAfterTheLastPause` |
| `unpause(bool,bool)` reverts for a caller that is not the owner, and for no other reason, at any time | proven | test/symbolic/guardians/RegistryGuardian.symbolic.t.sol:147 `prove_unpause_WithFlags_ClearsButNeverSetsAFlagForTheOwner` |
| after `unpause(bool,bool)` a flag is set exactly when it was set and its argument is true, and nothing else changes | proven | test/symbolic/guardians/RegistryGuardian.symbolic.t.sol:147 `prove_unpause_WithFlags_ClearsButNeverSetsAFlagForTheOwner` |
| after a pause, at every time later than 1,440 and at most 1,441 minutes the guardian cannot pause again and every caller can clear `withdrawPaused`: a window of 60 seconds | proven | test/symbolic/guardians/RegistryGuardian.symbolic.t.sol:191 `prove_pause_unpause_AnyoneCanReopenWithdrawalsForOneMinuteBeforeTheNextPause` |
