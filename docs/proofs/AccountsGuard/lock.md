# AccountsGuard.lock

Code: `src/accounts/helpers/AccountsGuard.sol` `lock` (:105-111), `ARCADIA_FACTORY.isAccount` answered by a mapping. Any owner, guardian and pause flag, one other storage word of any value, any caller. Held before the call by any account, or by none.

| Claim | Status | Evidence |
|---|---|---|
| reverts at its first failing check: `Paused` when it checks the pause and is paused, `Reentered` when an account holds it, `OnlyAccount` when the factory does not know the caller; else succeeds. It writes no storage in either case | proven | test/symbolic/accounts/AccountsGuard.symbolic.t.sol:124 `prove_lock_RevertsAtItsFirstFailingCheckAndWritesNoStorage` |
| without the pause check it succeeds on a paused guard | proven | test/symbolic/accounts/AccountsGuard.symbolic.t.sol:124 `prove_lock_RevertsAtItsFirstFailingCheckAndWritesNoStorage`, whose expected outcome reads the pause flag only when `pauseCheck` is true |
