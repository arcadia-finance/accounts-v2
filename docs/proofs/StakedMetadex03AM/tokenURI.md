# StakedMetadex03AM.tokenURI

Code: `src/asset-modules/abstracts/AbstractStakingAM.sol` `tokenURI` (:712-715), `src/libraries/Strings.sol` `toString` (:8-29). Any id, also of a position that is not minted.

| Claim | Status | Evidence |
|---|---|---|
| is empty for every id when the base URI is empty | proven | test/symbolic/asset-modules/StakedMetadex03AM/StakedMetadex03AMTransfers.symbolic.t.sol:346 `prove_tokenURI_IsEmptyWithoutABaseURI` |
| for every id below 1000, is the base URI followed by the decimals of the id without leading zeros | proven | test/symbolic/asset-modules/StakedMetadex03AM/StakedMetadex03AMTransfers.symbolic.t.sol:327 `prove_tokenURI_IsTheBaseURIAndTheDecimalsOfTheId`, a base URI of any 32 characters |
