# AccountV5.removeMerklOperator

Code: `src/accounts/AccountV5.sol` `removeMerklOperator` (:771-776). Any owner, liquidator, creditor, numeraire, registry, minimum margin, auction flag, last action and time. The owner that calls is the test contract, every other caller and owner is any address. Any operator and status. The guard and the distributor are mocks that revert with any word or not.

| Claim | Status | Evidence |
|---|---|---|
| reverts at its first failing check: `OnlyOwner`, the revert of `lock`, the reverts of `operators` and `toggleOperator` of the distributor, the revert of `unLock`; else writes nothing and emits `MerklOperatorSet`. The guard does not check the pause | proven | test/symbolic/accounts/AccountManagers.symbolic.t.sol:206 `prove_removeMerklOperator_TogglesOnlyAnOperatorThatIsSet` |
| toggles the operator exactly when its status is above zero | proven | test/symbolic/accounts/AccountManagers.symbolic.t.sol:206 `prove_removeMerklOperator_TogglesOnlyAnOperatorThatIsSet` |
