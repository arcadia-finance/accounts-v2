# StakedMetadex03AM.approve_setApprovalForAll

Code: `lib/solmate/src/tokens/ERC721.sol` `approve`, `setApprovalForAll`, on the module. Any id, owner, approved address, operator flag, sender, recipient and numbers of positions. Fixed: the caller is one address without code.

| Claim | Status | Evidence |
|---|---|---|
| `approve` reverts with `NOT_AUTHORIZED` unless the owner or its operator calls; else writes only the approved address of the id and emits `Approval` | proven | test/symbolic/asset-modules/StakedMetadex03AM/StakedMetadex03AMTransfers.symbolic.t.sol:187 `prove_approve_ApprovesForTheOwnerOrItsOperator` |
| `setApprovalForAll` writes only the flag of the operator of the caller, and emits `ApprovalForAll` | proven | test/symbolic/asset-modules/StakedMetadex03AM/StakedMetadex03AMTransfers.symbolic.t.sol:214 `prove_setApprovalForAll_WritesOnlyTheOperatorOfTheCaller` |
