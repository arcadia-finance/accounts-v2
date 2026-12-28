# Proxy.constructor

Code: `src/Proxy.sol` `constructor` (:41-44). Any implementation.

| Claim | Status | Evidence |
|---|---|---|
| stores the implementation in the ERC-1967 slot and emits `Upgraded` | proven | test/symbolic/accounts/Proxy.symbolic.t.sol:88 `prove_constructor_StoresTheImplementation` |
