# AccountsGuard.changeGuardian

Code: `src/accounts/helpers/AccountsGuard.sol` `changeGuardian` (:133-135). Any owner, guardian and pause flag, one other storage word of any value, any caller.

| Claim | Status | Evidence |
|---|---|---|
| reverts with `UNAUTHORIZED` unless the owner calls; else writes only the guardian and emits `GuardianChanged` | proven | test/symbolic/accounts/AccountsGuard.symbolic.t.sol:190 `prove_changeGuardian_WritesOnlyTheGuardianForTheOwner` |
