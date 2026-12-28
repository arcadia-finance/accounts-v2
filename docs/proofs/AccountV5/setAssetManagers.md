# AccountV5.setAssetManagers

Code: `src/accounts/AccountV5.sol` `setAssetManagers` (:690-710). Any owner, liquidator, creditor, numeraire, registry, minimum margin, auction flag, last action and time. The owner that calls is the test contract, every other caller and owner is any address. The guard and the asset managers are mocks that revert with any word or not.

| Claim | Status | Evidence |
|---|---|---|
| reverts at its first failing check: `OnlyOwner`, the revert of `lock`, `LengthMismatch`, the revert of `unLock`; else writes only the flags of the owner and the last action. The guard checks the pause | proven | test/symbolic/accounts/AccountManagers.symbolic.t.sol:100 `prove_setAssetManagers_RevertsAtItsFirstFailingCheck`, arrays of at most one element without data |
| sets the statuses in order, so that the last one counts for a repeated asset manager, and calls `onSetAssetManager` of those with data, whose revert it passes on | proven | test/symbolic/accounts/AccountManagers.symbolic.t.sol:150 `prove_setAssetManagers_SetsEveryStatusAndCallsTheManagersWithData`, two asset managers, the same or not |
