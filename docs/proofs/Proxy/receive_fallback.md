# Proxy.receive_fallback

Code: `src/Proxy.sol` `receive` (:50-52), `fallback` (:58-60), `_delegate` (:87-106). The implementation is a mock that reverts or returns any word. Fixed: calldata of 0, 4, 36 and 100 bytes. Any calldata content and any `uint128` value.

| Claim | Status | Evidence |
|---|---|---|
| forward the calldata and the value to the implementation in the context of the proxy, and return or revert with its exact answer | proven | test/symbolic/accounts/Proxy.symbolic.t.sol:103 `prove_receive_fallback_ForwardTheCallAndItsAnswer` |
