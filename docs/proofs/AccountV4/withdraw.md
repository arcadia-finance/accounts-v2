# AccountV4.withdraw

Code: `src/accounts/AccountV4.sol` `withdraw` (:491-498), `_withdraw` (:508-539), behind a proxy. Any owner, liquidator, creditor, numeraire, registry, minimum margin, auction flag, last action and time. The owner that calls is a mock, every other caller and owner is any address. One asset with any type and id or the native token, any amount and native balance below 2^128. The guard, the token and the owner are mocks that revert with any word or not; the token returns nothing or any word.

| Claim | Status | Evidence |
|---|---|---|
| reverts at its first failing check: `OnlyOwner`, the revert of `lock`, `UnknownAssetType` or the revert of the transfer, for the native token as a string, the revert of `unLock`. The guard does not check the pause | proven | test/symbolic/accounts/AccountV4.symbolic.t.sol:308 `prove_withdraw_TransfersTheAssetToTheOwnerAndStoresNothing` |
| else transfers the asset or the native token to the owner and writes only the last action; an amount of zero makes no transfer | proven | test/symbolic/accounts/AccountV4.symbolic.t.sol:308 `prove_withdraw_TransfersTheAssetToTheOwnerAndStoresNothing` |
| transfers every asset in order, and reverts at the first transfer that reverts | proven | test/symbolic/accounts/AccountV4.symbolic.t.sol:361 `prove_deposit_withdraw_TransferEveryAssetInOrder`, two ERC20s |
