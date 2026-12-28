# AccountsGuard.constructor

Code: `src/accounts/helpers/AccountsGuard.sol` `constructor` (:86-88), `lib/solmate/src/auth/Owned.sol` `constructor`. Any owner and factory.

| Claim | Status | Evidence |
|---|---|---|
| deploys for every owner and factory, stores both, leaves the guard unpaused and without guardian, and emits `OwnershipTransferred` from the zero address | proven | test/symbolic/accounts/AccountsGuard.symbolic.t.sol:89 `prove_constructor_SetsTheOwnerAndTheFactoryAndNoGuardian` |
