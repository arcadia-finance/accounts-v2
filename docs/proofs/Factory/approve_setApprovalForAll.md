# Factory.approve_setApprovalForAll

Code: `lib/solmate/src/tokens/ERC721.sol` `approve`, `setApprovalForAll`, on the Factory. Any owner, approvals and caller. Fixed: the id is at most two.

| Claim | Status | Evidence |
|---|---|---|
| `approve` reverts with `NOT_AUTHORIZED` unless the owner or its operator calls; else writes only the approved address of the id and emits `Approval` | proven | test/symbolic/Factory.symbolic.t.sol:1122 `prove_approve_ApprovesForTheOwnerOrItsOperator` |
| `setApprovalForAll` writes only the flag of the operator of the caller, for every caller, and emits `ApprovalForAll` | proven | test/symbolic/Factory.symbolic.t.sol:1154 `prove_setApprovalForAll_WritesOnlyTheOperatorOfTheCaller` |
