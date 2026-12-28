# StakedMetadex03CLAM.safeTransferFrom

Code: `lib/solmate/src/tokens/ERC721.sol` `safeTransferFrom` (:111-124), (:126-140). Any id, owner, approvals, balances, caller and sender. The recipient is any address without code, or a mock that returns any word from `onERC721Received` or reverts with any word. Fixed: the data is 32 bytes of any value.

| Claim | Status | Evidence |
|---|---|---|
| with and without data it reverts at its first failing check: those of `transferFrom` in the same order, the revert of `onERC721Received`, no data for an answer that is not four bytes, `UNSAFE_RECIPIENT` for another selector | proven | test/symbolic/asset-modules/WrappedMetadex03AM/ERC721.symbolic.t.sol:304 `prove_safeTransferFrom_RevertsAtItsFirstFailingCheckAndMovesThePosition`, test/symbolic/asset-modules/WrappedMetadex03AM/ERC721.symbolic.t.sol:320 `prove_safeTransferFrom_WithData_RevertsAtItsFirstFailingCheckAndMovesThePosition` |
| else its writes and its event are those of `transferFrom`, and a recipient with code gets `onERC721Received` once, with the caller, the sender, the id and the data | proven | test/symbolic/asset-modules/WrappedMetadex03AM/ERC721.symbolic.t.sol:304 `prove_safeTransferFrom_RevertsAtItsFirstFailingCheckAndMovesThePosition`, test/symbolic/asset-modules/WrappedMetadex03AM/ERC721.symbolic.t.sol:320 `prove_safeTransferFrom_WithData_RevertsAtItsFirstFailingCheckAndMovesThePosition` |
