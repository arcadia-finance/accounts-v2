# AccountPlaceholder.transferOwnership

Code: `src/accounts/AccountPlaceholder.sol` `transferOwnership` (:199-205), behind a proxy. Any owner, liquidator, creditor, numeraire, registry, minimum margin, auction flag, last action and time, any caller. The guard is a mock that reverts with any word or not on each of its two calls.

| Claim | Status | Evidence |
|---|---|---|
| reverts at its first failing check: `OnlyFactory`, the revert of `lock`, `CoolDownPeriodNotPassed` up to and including 300 seconds after the last action, the revert of `unLock`; else writes only the owner. The guard does not check the pause | proven | test/symbolic/accounts/AccountSpot.symbolic.t.sol:118 `prove_transferOwnership_WritesOnlyTheOwnerForTheFactoryAfterTheCoolDown` |
