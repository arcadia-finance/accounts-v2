# Factory.safeTransferAccount

Code: `src/Factory.sol` `safeTransferAccount` (:249-276). The Factory is real. The account and a recipient with code are mocks that revert with any word or return any word. Fixed: the id is at most two. Any number of accounts up to `2**64 - 1`, any owner, approved address, operator flag, balances, caller and sender. The recipient is the mock with code, the account, or any address without code. The caller has any index of at most two. Not covered: an answer of `onERC721Received` that is not four bytes.

| Claim | Status | Evidence |
|---|---|---|
| reverts at its first failing check: `InvalidRecipient` for the zero address and for the caller, `OnlyAccount` for a caller without index, the revert of `onERC721Received`, `UnsafeRecipient` for another selector | proven | test/symbolic/Factory.symbolic.t.sol:699 `prove_safeTransferAccount_RevertsAtItsFirstFailingCheckAndMovesTheNftOfTheCaller` |
| else it moves the NFT of the caller from its owner to the recipient, clears the approved address, writes nothing else, calls only a recipient with code, and emits `Transfer` | proven | test/symbolic/Factory.symbolic.t.sol:699 `prove_safeTransferAccount_RevertsAtItsFirstFailingCheckAndMovesTheNftOfTheCaller` |
| called by a real AccountV5 in `auctionBoughtIn`, it leaves the account and its NFT with the same owner | proven | test/symbolic/accounts/AccountOwner.symbolic.t.sol:173 `prove_auctionBoughtIn_safeTransferAccount_KeepOneOwnerOfTheAccountAndItsNft`, recipients without code |
