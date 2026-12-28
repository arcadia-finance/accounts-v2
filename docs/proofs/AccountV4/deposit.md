# AccountV4.deposit

Code: `src/accounts/AccountV4.sol` `deposit` (:438-445), `_deposit` (:455-482), behind a proxy. Any owner, liquidator, creditor, numeraire, registry, minimum margin, auction flag, last action and time. The owner that calls is the test contract, every other caller and owner is any address. One asset with any type and id, any amount and value of the call below 2^128. The guard and the token are mocks that revert with any word or not; the token returns nothing or any word.

| Claim | Status | Evidence |
|---|---|---|
| reverts at its first failing check: `OnlyOwner`, the revert of `lock`, `UnknownAssetType` or the revert of the transfer, the revert of `unLock`. The guard checks the pause | proven | test/symbolic/accounts/AccountV4.symbolic.t.sol:269 `prove_deposit_TransfersTheAssetFromTheOwnerAndStoresNothing` |
| else transfers the asset from the owner, keeps the value of the call and writes nothing; an amount of zero makes no transfer | proven | test/symbolic/accounts/AccountV4.symbolic.t.sol:269 `prove_deposit_TransfersTheAssetFromTheOwnerAndStoresNothing` |
| transfers every asset in order, and reverts at the first transfer that reverts | proven | test/symbolic/accounts/AccountV4.symbolic.t.sol:361 `prove_deposit_withdraw_TransferEveryAssetInOrder`, two ERC20s |
