# AccountV4.assetManagers

Code: `src/accounts/AccountV4.sol` `removeAssetManager` (:278-280), `setAssetManagers` (:295-315), `removeMerklOperator` (:373-378), `setMerklOperators` (:394-425), with the code of AccountV5. Any owner, liquidator, creditor, numeraire, registry, minimum margin, auction flag, last action and time. The mocks and the fixed lengths are those of the claims of AccountV5.

| Claim | Status | Evidence |
|---|---|---|
| `removeAssetManager` does what [AccountV5.removeAssetManager](../AccountV5/removeAssetManager.md) states | proven | test/symbolic/accounts/AccountManagers.symbolic.t.sol:66 `prove_removeAssetManager_ClearsOnlyTheAssetManagerOfTheCaller`, run on AccountV4 by `AccountV4_Managers_Symbolic_Test` |
| `setAssetManagers` does what [AccountV5.setAssetManagers](../AccountV5/setAssetManagers.md) states | proven | test/symbolic/accounts/AccountManagers.symbolic.t.sol:100 `prove_setAssetManagers_RevertsAtItsFirstFailingCheck`, test/symbolic/accounts/AccountManagers.symbolic.t.sol:150 `prove_setAssetManagers_SetsEveryStatusAndCallsTheManagersWithData`, run on AccountV4 by `AccountV4_Managers_Symbolic_Test` |
| `removeMerklOperator` does what [AccountV5.removeMerklOperator](../AccountV5/removeMerklOperator.md) states | proven | test/symbolic/accounts/AccountManagers.symbolic.t.sol:206 `prove_removeMerklOperator_TogglesOnlyAnOperatorThatIsSet`, run on AccountV4 by `AccountV4_Managers_Symbolic_Test` |
| `setMerklOperators` does what [AccountV5.setMerklOperators](../AccountV5/setMerklOperators.md) states | proven | test/symbolic/accounts/AccountManagers.symbolic.t.sol:247 `prove_setMerklOperators_RevertsAtItsFirstFailingCheck`, test/symbolic/accounts/AccountManagers.symbolic.t.sol:302 `prove_setMerklOperators_TogglesTheChangedOperatorsAndCallsThoseWithData`, run on AccountV4 by `AccountV4_Managers_Symbolic_Test` |
