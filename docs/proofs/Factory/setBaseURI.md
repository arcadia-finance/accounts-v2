# Factory.setBaseURI

Code: `src/Factory.sol` `setBaseURI` (:377-379). Any owner, guardian, pause timestamp, pause flag and latest version, any caller. Fixed: a base URI of 0, 32 or 64 characters, stored one after the other. Any characters.

| Claim | Status | Evidence |
|---|---|---|
| reverts with `UNAUTHORIZED` unless the owner calls; else `baseURI` is the argument, and nothing else is written | proven | test/symbolic/Factory.symbolic.t.sol:1021 `prove_setBaseURI_StoresTheBaseURIForTheOwner` |
