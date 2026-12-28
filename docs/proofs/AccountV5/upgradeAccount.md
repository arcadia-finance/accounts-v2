# AccountV5.upgradeAccount

Code: `src/accounts/AccountV5.sol` `upgradeAccount` (:217-250), behind a proxy. Any owner, liquidator, creditor, numeraire, registry, minimum margin, auction flag, last action and time. Any caller, new version and 32 bytes of data, the same or another registry, a creditor or none. The guard, the registry and the creditors are mocks that revert with any word or return any answer. The new implementation is a mock whose hook reverts with any word or not.

| Claim | Status | Evidence |
|---|---|---|
| reverts at its first failing check: `OnlyFactory`, the revert of `lock`, `AccountInAuction`, for another registry the revert of its `inRegistry` and `InvalidRegistry` when it does not know the numeraire, with a creditor the revert of its `openMarginAccount` and `InvalidAccountVersion`, the revert of the hook, the revert of `unLock` | proven | test/symbolic/accounts/AccountV5.symbolic.t.sol:238 `prove_upgradeAccount_RevertsAtItsFirstFailingCheckAndRunsTheNewHook` |
| else writes only the implementation, the registry and the last action; the guard does not check the pause | proven | test/symbolic/accounts/AccountV5.symbolic.t.sol:238 `prove_upgradeAccount_RevertsAtItsFirstFailingCheckAndRunsTheNewHook` |
| the hook gets the old implementation, the old registry, version 5 and the data | proven | test/symbolic/accounts/AccountV5.symbolic.t.sol:238 `prove_upgradeAccount_RevertsAtItsFirstFailingCheckAndRunsTheNewHook` |
