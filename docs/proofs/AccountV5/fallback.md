# AccountV5.fallback

Code: `src/accounts/AccountV5.sol` `fallback` (:1540-1542). Calldata of one byte, of three and of a selector that no function has, any value.

| Claim | Status | Evidence |
|---|---|---|
| reverts with `NoFallback`, and without data when the call has a value | proven | test/symbolic/accounts/AccountManagers.symbolic.t.sol:382 `prove_fallback_RevertsForAnUnknownFunction` |
| a plain transfer of the native token reverts | proven | test/symbolic/accounts/AccountV5.symbolic.t.sol:887 `prove_fallback_RevertsForTheNativeToken` |
