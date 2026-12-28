# AccountV4.upgradeHook

Code: `src/accounts/AccountV4.sol` `upgradeHook` (:212-241), behind a proxy. Any owner, liquidator, creditor, numeraire, registry, minimum margin, auction flag, last action and time. The account itself or any other caller. Fixed: no stored assets, or one ERC20, ERC721 and ERC1155 with any contract, id and balance.

| Claim | Status | Evidence |
|---|---|---|
| reverts at its first failing check: `OnlySelf`, `InvalidRegistry` for the zero registry, `InvalidUpgrade` with a creditor or in an auction | proven | test/symbolic/accounts/AccountV4.symbolic.t.sol:223 `prove_upgradeHook_ClearsTheMarginAndTheStoredAssetsForTheAccountItself` |
| else clears the liquidator, the minimum margin, the numeraire, the balances of the stored ERC20 and ERC1155 and the five lists, and writes nothing else | proven | test/symbolic/accounts/AccountV4.symbolic.t.sol:223 `prove_upgradeHook_ClearsTheMarginAndTheStoredAssetsForTheAccountItself` |
