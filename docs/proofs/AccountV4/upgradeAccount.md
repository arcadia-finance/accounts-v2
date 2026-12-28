# AccountV4.upgradeAccount

Code: `src/accounts/AccountV4.sol` `upgradeAccount` (:170-190), behind a proxy. Any owner, liquidator, creditor, numeraire, registry, minimum margin, auction flag, last action and time. Any caller, new registry and version, 32 bytes of data. The guard is a mock that reverts with any word or not on each of its two calls. The new implementation is a mock whose hook reverts with any word or not.

| Claim | Status | Evidence |
|---|---|---|
| reverts at its first failing check: `OnlyFactory`, the revert of `lock`, the revert of the hook of the new implementation, the revert of `unLock`; else writes only the implementation, the registry and the last action. The guard does not check the pause | proven | test/symbolic/accounts/AccountSpot.symbolic.t.sol:72 `prove_upgradeAccount_WritesTheImplementationAndTheRegistryForTheFactory`, run on AccountV4 by `AccountV4_Symbolic_Test` |
| the hook gets the old implementation, the zero address as old registry, version 4 and the data | proven | test/symbolic/accounts/AccountSpot.symbolic.t.sol:72 `prove_upgradeAccount_WritesTheImplementationAndTheRegistryForTheFactory` |
