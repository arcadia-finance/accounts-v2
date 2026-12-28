# AccountV5.upgradeHook

Code: `src/accounts/AccountV5.sol` `upgradeHook` (:273-274), behind a proxy. Any owner, liquidator, creditor, numeraire, registry, minimum margin, auction flag, last action and time. Any caller and arguments, 32 bytes of data.

| Claim | Status | Evidence |
|---|---|---|
| returns for every caller, and calls and writes nothing | proven | test/symbolic/accounts/AccountV5.symbolic.t.sol:311 `prove_upgradeHook_DoesNothing` |
