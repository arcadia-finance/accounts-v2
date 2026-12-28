# AccountsGuard.transferOwnership

Code: `lib/solmate/src/auth/Owned.sol` `transferOwnership`, on the guard. Any owner, guardian and pause flag, one other storage word of any value, any caller.

| Claim | Status | Evidence |
|---|---|---|
| reverts with `UNAUTHORIZED` unless the owner calls; else writes only the owner and emits `OwnershipTransferred` | proven | test/symbolic/accounts/AccountsGuard.symbolic.t.sol:277 `prove_transferOwnership_WritesOnlyTheOwnerForTheOwner` |
