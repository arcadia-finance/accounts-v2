# StakedMetadex03CLAM.approve and setApprovalForAll

Code: `lib/solmate/src/tokens/ERC721.sol` `approve` (:66-74), `setApprovalForAll` (:76-80). Any id, caller, owner, spender, operator and stored approvals.

| Claim | Status | Evidence |
|---|---|---|
| `approve` reverts with `NOT_AUTHORIZED` unless the owner of the position or an operator of the owner calls. Else it writes only the approved address of the position and emits `Approval` | proven | test/symbolic/asset-modules/WrappedMetadex03AM/ERC721.symbolic.t.sol:210 `prove_approve_ApprovesForTheOwnerOrItsOperator` |
| `setApprovalForAll` never reverts, writes only the flag of the operator for the caller and emits `ApprovalForAll` | proven | test/symbolic/asset-modules/WrappedMetadex03AM/ERC721.symbolic.t.sol:245 `prove_setApprovalForAll_WritesOnlyTheOperatorOfTheCaller` |
