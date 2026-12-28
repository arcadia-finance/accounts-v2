# CreateProxyLib.createProxy

Code: `src/libraries/CreateProxyLib.sol` `createProxy` (:36-43), with the compiled `PROXY_BYTECODE`. Any salt and implementation.

| Claim | Status | Evidence |
|---|---|---|
| deploys a proxy at the address of `getProxyAddress` that stores the implementation in the ERC-1967 slot | proven | test/symbolic/accounts/Proxy.symbolic.t.sol:115 `prove_createProxy_DeploysAProxyThatStoresTheImplementationAtTheComputedAddress` |
| the deployed bytecode forwards the calldata and the value and returns the exact answer, as `Proxy` does | proven | test/symbolic/accounts/Proxy.symbolic.t.sol:133 `prove_createProxy_DeploysAProxyThatForwardsTheCallAndItsAnswer`, calldata of 0, 4, 36 and 100 bytes |
| reverts with `ProxyCreationFailed` for a salt that is used | proven | test/symbolic/Factory.symbolic.t.sol:480 `prove_createAccount_RevertsForASaltThatIsUsed`, through `Factory.createAccount` |
