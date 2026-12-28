# AccountV5.auctionBoughtIn

Code: `src/accounts/AccountV5.sol` `auctionBoughtIn` (:650-652), `_transferOwnership` (:306-310), behind a proxy. Any owner, liquidator, creditor, numeraire, registry, minimum margin, auction flag, last action and time. Any caller and recipient. The guard and the factory are mocks that revert with any word or not.

| Claim | Status | Evidence |
|---|---|---|
| reverts at its first failing check: `OnlyLiquidator`, the revert of `lock`, the revert of `safeTransferAccount` of the factory, the revert of `unLock`; else writes only the owner. The guard does not check the pause | proven | test/symbolic/accounts/AccountV5.symbolic.t.sol:776 `prove_auctionBoughtIn_GivesTheAccountToTheRecipientForTheLiquidator` |
| has no check of its own that an auction runs, and leaves the auction flag as it is | proven | test/symbolic/accounts/AccountV5.symbolic.t.sol:776 `prove_auctionBoughtIn_GivesTheAccountToTheRecipientForTheLiquidator`, which starts from any auction flag |
| through a real factory, the recipient owns the account and its NFT | proven | test/symbolic/accounts/AccountOwner.symbolic.t.sol:173 `prove_auctionBoughtIn_safeTransferAccount_KeepOneOwnerOfTheAccountAndItsNft`, recipients without code |
