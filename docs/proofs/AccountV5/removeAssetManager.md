# AccountV5.removeAssetManager

Code: `src/accounts/AccountV5.sol` `removeAssetManager` (:673-675). Any owner, liquidator, creditor, numeraire, registry, minimum margin, auction flag, last action and time. Any caller, asset manager and flag. The guard is a mock that reverts with any word or not on each of its two calls.

| Claim | Status | Evidence |
|---|---|---|
| reverts only with the guard; else clears only the flag of the caller for the asset manager, for every caller, and emits `AssetManagerSet`. The guard does not check the pause | proven | test/symbolic/accounts/AccountManagers.symbolic.t.sol:66 `prove_removeAssetManager_ClearsOnlyTheAssetManagerOfTheCaller` |
