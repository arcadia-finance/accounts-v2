# CreateProxyLib.getProxyAddress

Code: `src/libraries/CreateProxyLib.sol` `getProxyAddress` (:51-56). Any salt and implementation.

| Claim | Status | Evidence |
|---|---|---|
| returns the CREATE2 address of the proxy bytecode with the implementation appended, deployed by the caller of the library | proven | test/symbolic/Factory.symbolic.t.sol:514 `prove_getAccountAddress_IsTheCreate2AddressOfTheVersion`, through `Factory.getAccountAddress` |
