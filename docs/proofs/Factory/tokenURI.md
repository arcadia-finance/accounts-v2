# Factory.tokenURI

Code: `src/Factory.sol` `tokenURI` (:387-390), `src/libraries/Strings.sol` `toString` (:8-29). Any id, also of an account that does not exist.

| Claim | Status | Evidence |
|---|---|---|
| is empty for every id when the base URI is empty | proven | test/symbolic/Factory.symbolic.t.sol:1079 `prove_tokenURI_IsEmptyWithoutABaseURI` |
| for every id below 1000, is the base URI followed by the decimals of the id without leading zeros | proven | test/symbolic/Factory.symbolic.t.sol:1059 `prove_tokenURI_IsTheBaseURIAndTheDecimalsOfTheId`, a base URI of any 32 characters |
