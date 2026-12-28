# StakedMetadex03AM.ownerOf_balanceOf_getApproved_isApprovedForAll

Code: `lib/solmate/src/tokens/ERC721.sol` `ownerOf` (:35-37), `balanceOf` (:39-43), `getApproved`, `isApprovedForAll`, on the module. Any id, owner, operator and stored words.

| Claim | Status | Evidence |
|---|---|---|
| `ownerOf` is the stored owner, and reverts with `NOT_MINTED` without one | proven | test/symbolic/asset-modules/StakedMetadex03AM/StakedMetadex03AMTransfers.symbolic.t.sol:151 `prove_ownerOf_balanceOf_getApproved_isApprovedForAll_ReadTheirWords` |
| `balanceOf` is the stored number of positions, and reverts with `ZERO_ADDRESS` for the zero address | proven | test/symbolic/asset-modules/StakedMetadex03AM/StakedMetadex03AMTransfers.symbolic.t.sol:151 `prove_ownerOf_balanceOf_getApproved_isApprovedForAll_ReadTheirWords` |
| `getApproved` and `isApprovedForAll` return the stored approvals | proven | test/symbolic/asset-modules/StakedMetadex03AM/StakedMetadex03AMTransfers.symbolic.t.sol:151 `prove_ownerOf_balanceOf_getApproved_isApprovedForAll_ReadTheirWords` |
