# AccountV5.closeMarginAccount

Code: `src/accounts/AccountV5.sol` `closeMarginAccount` (:405-424), behind a proxy. Any owner, liquidator, creditor, numeraire, registry, minimum margin, auction flag, last action and time. The owner that calls is the test contract, every other caller and owner is any address. Fixed: one stored ERC20, ERC721 and ERC1155, each with any contract, id and balance. The creditor is a mock or none. The guard, the registry and the creditors are mocks that revert with any word or return any answer.

| Claim | Status | Evidence |
|---|---|---|
| reverts at its first failing check: `OnlyOwner`, the revert of `lock`, `AccountInAuction`, `CreditorNotSet`, the revert of `batchProcessWithdrawal`, the revert of `closeMarginAccount` of the creditor, the revert of `unLock` | proven | test/symbolic/accounts/AccountV5.symbolic.t.sol:507 `prove_closeMarginAccount_RevertsAtItsFirstFailingCheckAndClearsTheTermsOfTheCreditor` |
| else it withdraws the exposure to all stored assets and clears only the creditor, the liquidator and the minimum margin | proven | test/symbolic/accounts/AccountV5.symbolic.t.sol:507 `prove_closeMarginAccount_RevertsAtItsFirstFailingCheckAndClearsTheTermsOfTheCreditor` |
