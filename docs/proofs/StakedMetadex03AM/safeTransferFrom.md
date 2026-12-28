# StakedMetadex03AM.safeTransferFrom

Code: `lib/solmate/src/tokens/ERC721.sol` `safeTransferFrom` with and without data, on the module. Any id, owner, approved address, operator flag, sender, recipient and numbers of positions. Fixed: the caller is one address without code. The recipient is an address without code, or a contract that answers any word or reverts with any word. Fixed: the data are 32 bytes, of any value.

| Claim | Status | Evidence |
|---|---|---|
| reverts at its first failing check, in the order of `transferFrom`, then with the reason of the recipient, no data for an answer that is not four bytes, or `UNSAFE_RECIPIENT` for another selector than that of `onERC721Received` | proven | test/symbolic/asset-modules/StakedMetadex03AM/StakedMetadex03AMTransfers.symbolic.t.sol:268 `prove_safeTransferFrom_RevertsAtItsFirstFailingCheckAndMovesThePosition`, test/symbolic/asset-modules/StakedMetadex03AM/StakedMetadex03AMTransfers.symbolic.t.sol:280 `prove_safeTransferFrom_WithData_RevertsAtItsFirstFailingCheckAndMovesThePosition` |
| else the writes and the event are those of `transferFrom`, and a contract is called with the caller, the sender, the id and the data | proven | test/symbolic/asset-modules/StakedMetadex03AM/StakedMetadex03AMTransfers.symbolic.t.sol:268 `prove_safeTransferFrom_RevertsAtItsFirstFailingCheckAndMovesThePosition`, test/symbolic/asset-modules/StakedMetadex03AM/StakedMetadex03AMTransfers.symbolic.t.sol:280 `prove_safeTransferFrom_WithData_RevertsAtItsFirstFailingCheckAndMovesThePosition` |
