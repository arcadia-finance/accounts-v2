# AccountV5.getters

Code: `src/accounts/AccountV5.sol`, the public getters that `src/accounts/AccountStorageV1.sol` declares: `inAuction`, `lastActionTimestamp`, `liquidator`, `minimumMargin`, `registry`, `owner`, `creditor`, `numeraire`, `erc20Balances`, `erc1155Balances`, `approvedCreditor`, `isAssetManager`. Any state, any keys.

| Claim | Status | Evidence |
|---|---|---|
| each returns its own stored value | proven | test/symbolic/accounts/AccountStorageV1.symbolic.t.sol:21 `prove_getters_ReadTheirWords`, run on AccountV5 |
