# WrappedMetadex03AM.setBaseURI, baseURI and tokenURI

Code: `src/asset-modules/Aerodrome-Finance/WrappedAerodromeAM.sol` `setBaseURI` (:661-663), `tokenURI` (:671-674) and the getter of `baseURI`. Any caller and owner.

| Claim | Status | Evidence |
|---|---|---|
| `setBaseURI` reverts with `UNAUTHORIZED` unless the owner calls. Else `baseURI` returns the new base URI, and no slot but those of the base URI is written | proven | test/symbolic/asset-modules/WrappedMetadex03AM/ERC721.symbolic.t.sol:341 `prove_setBaseURI_StoresTheBaseURIForTheOwner`, for base URIs of 0, 32 and 64 bytes of any value, set in that order |
| `tokenURI` is the base URI followed by the decimals of the id, for any id, minted or not | proven | test/symbolic/asset-modules/WrappedMetadex03AM/ERC721.symbolic.t.sol:381 `prove_tokenURI_IsTheBaseURIAndTheDecimalsOfTheId`, for a base URI of 32 bytes and ids below 1000 |
| `tokenURI` is empty without a base URI | proven | test/symbolic/asset-modules/WrappedMetadex03AM/ERC721.symbolic.t.sol:400 `prove_tokenURI_IsEmptyWithoutABaseURI` |
