# AccountsGuard.unLock

Code: `src/accounts/helpers/AccountsGuard.sol` `unLock` (:119-123). Any owner, guardian and pause flag, one other storage word of any value, any caller. Held before the call by any account, or by none.

| Claim | Status | Evidence |
|---|---|---|
| reverts with `OnlyAccount` unless the caller is the account that holds it (the zero address when none does), and writes no storage | proven | test/symbolic/accounts/AccountsGuard.symbolic.t.sol:155 `prove_unLock_RevertsUnlessTheHolderCallsAndWritesNoStorage` |
| releases the guard: after `lock` and `unLock` by any account, any account locks it | proven | test/symbolic/accounts/AccountsGuard.symbolic.t.sol:174 `prove_unLock_LetsTheNextAccountLock` |
