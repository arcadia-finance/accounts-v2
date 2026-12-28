# StakedMetadex03CLAM.transferFrom

Code: `lib/solmate/src/tokens/ERC721.sol` `transferFrom` (:82-109). Any id, owner, approvals, balances, caller, sender and recipient.

| Claim | Status | Evidence |
|---|---|---|
| it reverts at its first failing check: `WRONG_FROM`, `INVALID_RECIPIENT` for the zero address, `NOT_AUTHORIZED` unless the owner, its operator or the approved address calls | proven | test/symbolic/asset-modules/WrappedMetadex03AM/ERC721.symbolic.t.sol:286 `prove_transferFrom_RevertsAtItsFirstFailingCheckAndMovesThePosition` |
| else it writes the new owner, clears the approved address, moves one between the balances, writes nothing else, emits `Transfer` and calls no contract: the state of the position does not change | proven | test/symbolic/asset-modules/WrappedMetadex03AM/ERC721.symbolic.t.sol:286 `prove_transferFrom_RevertsAtItsFirstFailingCheckAndMovesThePosition` |
