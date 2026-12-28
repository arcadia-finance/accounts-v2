# StakedMetadex03AM.setBaseURI

Code: `src/asset-modules/abstracts/AbstractStakingAM.sol` `setBaseURI` (:702-704), `baseURI` (:59). Any owner. Fixed: the caller is one address, and a base URI of 0, 32 or 64 characters, stored one after the other. Any characters.

| Claim | Status | Evidence |
|---|---|---|
| reverts with `UNAUTHORIZED` unless the owner calls; else `baseURI` is the argument, and nothing else is written | proven | test/symbolic/asset-modules/StakedMetadex03AM/StakedMetadex03AMTransfers.symbolic.t.sol:293 `prove_setBaseURI_StoresTheBaseURIForTheOwner` |
