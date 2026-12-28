# AccountV5.transferOwnership

Code: `src/accounts/AccountV5.sol` `transferOwnership` (:291-304), `_transferOwnership` (:306-310), behind a proxy. Any owner, liquidator, creditor, numeraire, registry, minimum margin, auction flag, last action and time. Any caller and new owner. The guard is a mock that reverts with any word or not on each of its two calls.

| Claim | Status | Evidence |
|---|---|---|
| reverts at its first failing check: `OnlyFactory`, the revert of `lock`, `AccountInAuction`, `CoolDownPeriodNotPassed` up to and including 300 seconds after the last action, the revert of `unLock`; else writes only the owner. The guard does not check the pause | proven | test/symbolic/accounts/AccountV5.symbolic.t.sol:333 `prove_transferOwnership_WritesOnlyTheOwnerForTheFactoryAfterTheCoolDown` |
| through a real factory, the owner of the account stays the owner of its NFT | proven | test/symbolic/accounts/AccountOwner.symbolic.t.sol:161 `prove_transferFrom_safeTransferFrom_OfAnAccountV5_KeepOneOwnerOfTheAccountAndItsNft`, recipients without code |
