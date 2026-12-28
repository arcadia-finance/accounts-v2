# AccountPlaceholder.upgradeHook

Code: `src/accounts/AccountPlaceholder.sol` `upgradeHook` (:175-182), behind a proxy. Any owner, liquidator, creditor, numeraire, registry, minimum margin, auction flag, last action and time, any caller. Any arguments, 32 bytes of data.

| Claim | Status | Evidence |
|---|---|---|
| reverts with `InvalidUpgrade` for every caller, state and argument | proven | test/symbolic/accounts/AccountPlaceholder.symbolic.t.sol:69 `prove_upgradeHook_AlwaysReverts` |
