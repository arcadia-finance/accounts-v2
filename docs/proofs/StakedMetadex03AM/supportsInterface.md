# StakedMetadex03AM.supportsInterface

Code: `lib/solmate/src/tokens/ERC721.sol` `supportsInterface`, on the module. Any interface.

| Claim | Status | Evidence |
|---|---|---|
| is true exactly for the interfaces of ERC165 (`0x01ffc9a7`), ERC721 (`0x80ac58cd`) and the metadata of ERC721 (`0x5b5e139f`) | proven | test/symbolic/asset-modules/StakedMetadex03AM/StakedMetadex03AMTransfers.symbolic.t.sol:238 `prove_supportsInterface_IsTrueForErc165AndErc721AndItsMetadata` |
