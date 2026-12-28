# AccountV5.initialize

Code: `src/accounts/AccountV5.sol` `initialize` (:197-207), `_openMarginAccount` (:389-399), `_setNumeraire` (:329-333), behind a proxy. Any owner, liquidator, creditor, numeraire, registry, minimum margin, auction flag, last action and time. Any caller, the zero address or a mock as registry and as creditor. The guard, the registry and the creditors are mocks that revert with any word or return any answer.

| Claim | Status | Evidence |
|---|---|---|
| reverts at its first failing check: `OnlyFactory`, the revert of `lock`, `InvalidRegistry` for the zero registry, with a creditor the revert of its `openMarginAccount`, `InvalidAccountVersion`, the revert of `inRegistry` and `NumeraireNotFound` for a new numeraire, the revert of `unLock` | proven | test/symbolic/accounts/AccountV5.symbolic.t.sol:193 `prove_initialize_RevertsAtItsFirstFailingCheckAndOpensAMarginAccount` |
| else writes only the owner, the registry and, with a creditor, the creditor, liquidator, numeraire and minimum margin of its answer; the guard checks the pause | proven | test/symbolic/accounts/AccountV5.symbolic.t.sol:193 `prove_initialize_RevertsAtItsFirstFailingCheckAndOpensAMarginAccount`, for a minimum margin below 2^96 |
| has no check of its own against a second call | proven | test/symbolic/accounts/AccountV5.symbolic.t.sol:193 `prove_initialize_RevertsAtItsFirstFailingCheckAndOpensAMarginAccount`, which starts from any owner and registry. Rests on reading: the factory calls it only in `createAccount` |
