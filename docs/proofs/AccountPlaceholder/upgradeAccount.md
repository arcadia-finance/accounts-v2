# AccountPlaceholder.upgradeAccount

Code: `src/accounts/AccountPlaceholder.sol` `upgradeAccount` (:134-154), behind a proxy. Any owner, liquidator, creditor, numeraire, registry, minimum margin, auction flag, last action and time, any caller. Any new registry, version and 32 bytes of data. The guard is a mock that reverts with any word or not on each of its two calls. The new implementation is a mock whose hook reverts with any word or not.

| Claim | Status | Evidence |
|---|---|---|
| reverts at its first failing check: `OnlyFactory`, the revert of `lock`, the revert of the hook of the new implementation, the revert of `unLock`; else writes only the implementation, the registry and the last action. The guard does not check the pause | proven | test/symbolic/accounts/AccountSpot.symbolic.t.sol:72 `prove_upgradeAccount_WritesTheImplementationAndTheRegistryForTheFactory` |
| the hook gets the old implementation, the zero address as old registry, the version of the placeholder and the data | proven | test/symbolic/accounts/AccountSpot.symbolic.t.sol:72 `prove_upgradeAccount_WritesTheImplementationAndTheRegistryForTheFactory` |
| reverts with `InvalidUpgrade` when the new implementation is a placeholder | proven | test/symbolic/accounts/AccountPlaceholder.symbolic.t.sol:51 `prove_upgradeAccount_RevertsForANewPlaceholder` |
