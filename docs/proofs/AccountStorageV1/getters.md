# AccountStorageV1.getters

Code: `src/accounts/AccountStorageV1.sol`, the public getters `inAuction`, `lastActionTimestamp`, `liquidator`, `minimumMargin`, `registry`, `owner`, `creditor`, `numeraire`, `erc20Balances`, `erc1155Balances`, `approvedCreditor`, `isAssetManager`. Any state, any keys. The inheriting contract is AccountPlaceholder, AccountV4 or AccountV5.

| Claim | Status | Evidence |
|---|---|---|
| each returns its own stored value | proven | test/symbolic/accounts/AccountStorageV1.symbolic.t.sol:21 `prove_getters_ReadTheirWords`, run on AccountPlaceholder, AccountV4 and AccountV5 |
