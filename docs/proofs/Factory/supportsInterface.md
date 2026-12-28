# Factory.supportsInterface

Code: `lib/solmate/src/tokens/ERC721.sol` `supportsInterface`, on the Factory. Any interface id.

| Claim | Status | Evidence |
|---|---|---|
| is true exactly for ERC-165, ERC-721 and the metadata of ERC-721 | proven | test/symbolic/Factory.symbolic.t.sol:1180 `prove_supportsInterface_IsTrueForErc165AndErc721AndItsMetadata` |
