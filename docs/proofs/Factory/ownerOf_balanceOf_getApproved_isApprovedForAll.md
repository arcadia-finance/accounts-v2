# Factory.ownerOf_balanceOf_getApproved_isApprovedForAll

Code: `lib/solmate/src/tokens/ERC721.sol` `ownerOf`, `balanceOf` and the public getters `getApproved`, `isApprovedForAll`, on the Factory. Any owner, approvals and balance.

| Claim | Status | Evidence |
|---|---|---|
| `ownerOf` reverts with `NOT_MINTED` without an owner and `balanceOf` with `ZERO_ADDRESS` for the zero address; else each returns its own stored value | proven | test/symbolic/Factory.symbolic.t.sol:1089 `prove_ownerOf_balanceOf_getApproved_isApprovedForAll_ReadTheirWords` |
