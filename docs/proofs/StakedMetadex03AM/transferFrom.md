# StakedMetadex03AM.transferFrom

Code: `lib/solmate/src/tokens/ERC721.sol` `transferFrom`, on the module. Any id, owner, approved address, operator flag, sender, recipient and numbers of positions. Fixed: the caller is one address without code.

| Claim | Status | Evidence |
|---|---|---|
| reverts at its first failing check: `WRONG_FROM` for another sender than the owner, `INVALID_RECIPIENT` for the zero address, `NOT_AUTHORIZED` unless the owner, its operator or the approved address calls | proven | test/symbolic/asset-modules/StakedMetadex03AM/StakedMetadex03AMTransfers.symbolic.t.sol:250 `prove_transferFrom_RevertsAtItsFirstFailingCheckAndMovesThePosition` |
| else gives the recipient the position, clears the approved address, moves one between the numbers of positions, emits `Transfer` and writes nothing else: the stake and the rewards stay with the position | proven | test/symbolic/asset-modules/StakedMetadex03AM/StakedMetadex03AMTransfers.symbolic.t.sol:250 `prove_transferFrom_RevertsAtItsFirstFailingCheckAndMovesThePosition` |
