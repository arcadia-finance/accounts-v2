# Factory.getAccountAddress

Code: `src/Factory.sol` `getAccountAddress` (:353-363). Any latest version, version, user, salt and implementation.

| Claim | Status | Evidence |
|---|---|---|
| returns the CREATE2 address of the proxy of the version (the latest for zero), with the hash of the salt and the last 32 bits of the user as salt; it does not check that the version exists | proven | test/symbolic/Factory.symbolic.t.sol:514 `prove_getAccountAddress_IsTheCreate2AddressOfTheVersion` |
