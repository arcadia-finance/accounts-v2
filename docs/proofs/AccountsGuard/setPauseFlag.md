# AccountsGuard.setPauseFlag

Code: `src/accounts/helpers/AccountsGuard.sol` `setPauseFlag` (:148-150). Any owner, guardian and pause flag, one other storage word of any value, any caller.

| Claim | Status | Evidence |
|---|---|---|
| reverts with `UNAUTHORIZED` unless the owner calls; else writes only the pause flag, to the argument, and emits it | proven | test/symbolic/accounts/AccountsGuard.symbolic.t.sol:249 `prove_setPauseFlag_WritesOnlyThePauseFlagForTheOwner` |
