# Factory.transferFrom

Code: `src/Factory.sol` `transferFrom` (:233-240), `lib/solmate/src/tokens/ERC721.sol`. The Factory is real. The account is a mock that reverts with any word or not. Fixed: the id is at most two. Any number of accounts up to `2**64 - 1`, any owner, approved address, operator flag, balances, caller and sender. The recipient is any address.

| Claim | Status | Evidence |
|---|---|---|
| reverts at its first failing check: `Panic(0x11)` for id zero, `Panic(0x32)` above the number of accounts, `InvalidRecipient` for the account itself, the revert of `transferOwnership`, `WRONG_FROM`, `INVALID_RECIPIENT` for the zero address, `NOT_AUTHORIZED` | proven | test/symbolic/Factory.symbolic.t.sol:597 `prove_transferFrom_RevertsAtItsFirstFailingCheckAndMovesTheAccountAndItsNft` |
| else it calls `transferOwnership` of the account once with the recipient, gives the recipient the NFT, clears the approved address, moves one between the balances, writes nothing else and emits `Transfer` | proven | test/symbolic/Factory.symbolic.t.sol:597 `prove_transferFrom_RevertsAtItsFirstFailingCheckAndMovesTheAccountAndItsNft` |
| on a real AccountV4 or AccountV5 behind a proxy of the factory, the owner of the account is the owner of its NFT after every call, reverting or not; the call reverts until 300 seconds after the last action have passed, and for AccountV5 in an auction | proven | test/symbolic/accounts/AccountOwner.symbolic.t.sol:147 `prove_transferFrom_safeTransferFrom_OfAnAccountV4_KeepOneOwnerOfTheAccountAndItsNft`, test/symbolic/accounts/AccountOwner.symbolic.t.sol:161 `prove_transferFrom_safeTransferFrom_OfAnAccountV5_KeepOneOwnerOfTheAccountAndItsNft`, recipients without code |
