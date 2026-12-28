# AccountPlaceholder.initialize

Code: `src/accounts/AccountPlaceholder.sol` `initialize` (:117-125), behind a proxy. Any owner, liquidator, creditor, numeraire, registry, minimum margin, auction flag, last action and time, any caller. The guard is a mock that reverts with any word or not on each of its two calls.

| Claim | Status | Evidence |
|---|---|---|
| reverts at its first failing check: `OnlyFactory`, the revert of `lock`, `InvalidRegistry` for the zero registry, the revert of `unLock`; else writes only the owner and the registry and ignores the creditor. The guard checks the pause | proven | test/symbolic/accounts/AccountSpot.symbolic.t.sol:42 `prove_initialize_WritesOnlyTheOwnerAndTheRegistryForTheFactory` |
| has no check of its own against a second call | proven | test/symbolic/accounts/AccountSpot.symbolic.t.sol:42 `prove_initialize_WritesOnlyTheOwnerAndTheRegistryForTheFactory`, which starts from any owner and registry. Rests on reading: the factory calls it only in `createAccount` |
