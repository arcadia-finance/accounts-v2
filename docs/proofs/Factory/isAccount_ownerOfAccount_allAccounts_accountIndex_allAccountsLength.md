# Factory.isAccount_ownerOfAccount_allAccounts_accountIndex_allAccountsLength

Code: `src/Factory.sol` `isAccount` (:126-128), `ownerOfAccount` (:136-138), `allAccountsLength` (:341-343), and the public getters `allAccounts`, `accountIndex`. Any index, owner and number of accounts.

| Claim | Status | Evidence |
|---|---|---|
| an address is an account exactly when its index is above zero; `ownerOfAccount` is the owner of the NFT with that index; `allAccounts` reverts at or above the number of accounts | proven | test/symbolic/Factory.symbolic.t.sol:538 `prove_isAccount_ownerOfAccount_allAccounts_accountIndex_ReadTheirWords`, `allAccounts` at index 3 |
