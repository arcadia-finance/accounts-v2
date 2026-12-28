# AccountsGuard.owner_guardian_paused_ARCADIA_FACTORY

Code: `src/accounts/helpers/AccountsGuard.sol` `owner`, `guardian`, `paused`, `ARCADIA_FACTORY`, the public getters. Any owner, guardian and pause flag.

| Claim | Status | Evidence |
|---|---|---|
| each returns its own stored value, and `ARCADIA_FACTORY` the factory of the constructor | proven | test/symbolic/accounts/AccountsGuard.symbolic.t.sol:112 `prove_owner_guardian_paused_ARCADIA_FACTORY_ReadTheirWords` |
