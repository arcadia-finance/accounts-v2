# AccountV5.generateAssetData

Code: `src/accounts/AccountV5.sol` `generateAssetData` (:1467-1516). At most two stored assets of every type, with any contract, id and balance, and as many ids as contracts in the lists of the ERC721s and the ERC1155s.

| Claim | Status | Evidence |
|---|---|---|
| lists every stored asset once with its id and its stored balance, the ERC20s first with id zero, then the ERC721s with amount one, then the ERC1155s, in stored order | proven | test/symbolic/accounts/AccountV5Assets.symbolic.t.sol:591 `prove_generateAssetData_ListsEveryStoredAssetWithItsIdAndBalance` |
