# AccountV5.setNumeraire

Code: `src/accounts/AccountV5.sol` `setNumeraire` (:320-323), `_setNumeraire` (:329-333), behind a proxy. Any owner, liquidator, creditor, numeraire, registry, minimum margin, auction flag, last action and time. Any new numeraire. The owner that calls is the test contract, every other caller and owner is any address. The guard, the registry and the creditors are mocks that revert with any word or return any answer.

| Claim | Status | Evidence |
|---|---|---|
| reverts at its first failing check: `OnlyOwner`, the revert of `lock`, `CreditorAlreadySet` with a creditor, the revert of `inRegistry`, `NumeraireNotFound`, the revert of `unLock`; else writes only the numeraire and emits `NumeraireSet` | proven | test/symbolic/accounts/AccountV5.symbolic.t.sol:370 `prove_setNumeraire_WritesOnlyTheNumeraireForTheOwnerWithoutACreditor` |
