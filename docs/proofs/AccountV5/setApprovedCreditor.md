# AccountV5.setApprovedCreditor

Code: `src/accounts/AccountV5.sol` `setApprovedCreditor` (:438-440), behind a proxy. Any owner, liquidator, creditor, numeraire, registry, minimum margin, auction flag, last action and time. Any caller, creditor and earlier approved creditor. The guard is a mock that reverts with any word or not on each of its two calls.

| Claim | Status | Evidence |
|---|---|---|
| reverts only with the guard; else writes only the approved creditor of the caller, for every caller | proven | test/symbolic/accounts/AccountV5.symbolic.t.sol:558 `prove_setApprovedCreditor_WritesOnlyTheApprovedCreditorOfTheCaller` |
