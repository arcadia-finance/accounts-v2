# StakedMetadex03CLAM.ownerOf, balanceOf, getApproved and isApprovedForAll

Code: `lib/solmate/src/tokens/ERC721.sol` `ownerOf` (:35-37), `balanceOf` (:39-43) and the getters of `getApproved` and `isApprovedForAll`. Any id, addresses and stored words.

| Claim | Status | Evidence |
|---|---|---|
| each returns its stored word; `ownerOf` reverts with `NOT_MINTED` exactly for an id without an owner and `balanceOf` with `ZERO_ADDRESS` exactly for the zero address | proven | test/symbolic/asset-modules/WrappedMetadex03AM/ERC721.symbolic.t.sol:177 `prove_ownerOf_balanceOf_getApproved_isApprovedForAll_ReadTheirWords` |
