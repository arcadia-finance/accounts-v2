# AccountsGuard.pause

Code: `src/accounts/helpers/AccountsGuard.sol` `pause` (:140-142). Any owner, guardian and pause flag, one other storage word of any value, any caller.

| Claim | Status | Evidence |
|---|---|---|
| reverts at its first failing check: `OnlyGuardian` unless the guardian calls, `Paused` when it is paused; else sets only the pause flag and emits `PauseFlagsUpdated(true)` | proven | test/symbolic/accounts/AccountsGuard.symbolic.t.sol:221 `prove_pause_PausesOnceForTheGuardian` |
