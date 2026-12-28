# AccountV5.setMerklOperators

Code: `src/accounts/AccountV5.sol` `setMerklOperators` (:792-823). Any owner, liquidator, creditor, numeraire, registry, minimum margin, auction flag, last action and time. The owner that calls is the test contract, every other caller and owner is any address. The guard, the distributor and the operators are mocks that revert with any word or not.

| Claim | Status | Evidence |
|---|---|---|
| reverts at its first failing check: `OnlyOwner`, the revert of `lock`, `LengthMismatch`, the revert of `setClaimRecipient`, the revert of `unLock`; else writes only the last action. The guard checks the pause | proven | test/symbolic/accounts/AccountManagers.symbolic.t.sol:247 `prove_setMerklOperators_RevertsAtItsFirstFailingCheck`, arrays of at most one element without data, for an operator that is not set and stays so |
| for each operator in order: toggles it exactly when the new status differs from the current one, then calls `onSetMerklOperator` when it has data, and passes the first revert on | proven | test/symbolic/accounts/AccountManagers.symbolic.t.sol:302 `prove_setMerklOperators_TogglesTheChangedOperatorsAndCallsThoseWithData`, two different operators |
| sets the recipient at the distributor for every token | proven | test/symbolic/accounts/AccountManagers.symbolic.t.sol:247 `prove_setMerklOperators_RevertsAtItsFirstFailingCheck`, at most one token |
