# AccountV5.endAuction

Code: `src/accounts/AccountV5.sol` `endAuction` (:657-659), behind a proxy. Any owner, liquidator, creditor, numeraire, registry, minimum margin, auction flag, last action and time. Any caller. The guard is a mock that reverts with any word or not on each of its two calls.

| Claim | Status | Evidence |
|---|---|---|
| reverts at its first failing check: `OnlyLiquidator`, the revert of `lock`, the revert of `unLock`; else clears only the auction flag. The guard does not check the pause | proven | test/symbolic/accounts/AccountV5.symbolic.t.sol:807 `prove_endAuction_ClearsOnlyTheAuctionForTheLiquidator` |
