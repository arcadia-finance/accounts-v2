# AccountV4.receive

Code: `src/accounts/AccountV4.sol` `receive` (:652), `fallback` (:645-647), `onERC721Received` (:628-630), `onERC1155Received` (:637-639). Any owner, liquidator, creditor, numeraire, registry, minimum margin, auction flag, last action and time. Any native balance and value below 2^128.

| Claim | Status | Evidence |
|---|---|---|
| a plain transfer of the native token passes and writes nothing | proven | test/symbolic/accounts/AccountV4.symbolic.t.sol:540 `prove_receive_AcceptsTheNativeToken` |
| calldata of one byte, of three and of a selector that no function has revert with `NoFallback`, and without data when the call has a value | proven | test/symbolic/accounts/AccountManagers.symbolic.t.sol:382 `prove_fallback_RevertsForAnUnknownFunction`, run on AccountV4 by `AccountV4_Managers_Symbolic_Test` |
| `onERC721Received` and `onERC1155Received` return their selectors for every caller and write nothing | proven | test/symbolic/accounts/AccountManagers.symbolic.t.sol:358 `prove_onERC721Received_onERC1155Received_ReturnTheirSelector`, run on AccountV4 by `AccountV4_Managers_Symbolic_Test` |
