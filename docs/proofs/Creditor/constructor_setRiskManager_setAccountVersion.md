# Creditor.constructor, _setRiskManager and _setAccountVersion

Code: `src/abstracts/Creditor.sol` `constructor` (:50-52), `_setRiskManager` (:64-68), `_setAccountVersion` (:75-79), `riskManager` (:20), `isValidVersion` (:26). Any arguments and any stored words. The two internal functions run through a harness that calls them for any caller.

| Claim | Status | Evidence |
|---|---|---|
| the constructor stores the Risk Manager, leaves the Account that can call back at zero and emits `RiskManagerUpdated` | proven | test/symbolic/abstracts/Creditor.symbolic.t.sol:57 `prove_constructor_SetsTheRiskManager` |
| `riskManager` returns the address in its word, and `isValidVersion` the flag in the word of its version | proven | test/symbolic/abstracts/Creditor.symbolic.t.sol:75 `prove_riskManager_isValidVersion_ReadTheirWords` |
| `_setRiskManager` stores the Risk Manager and emits `RiskManagerUpdated`, and no other slot changes (`otherSlot` is any slot but the one that is written) | proven | test/symbolic/abstracts/Creditor.symbolic.t.sol:87 `prove_setRiskManager_StoresTheRiskManager` |
| `_setAccountVersion` stores the flag of the version and emits `ValidAccountVersionsUpdated`, and no other slot changes (`otherSlot` is any slot but the one that is written) | proven | test/symbolic/abstracts/Creditor.symbolic.t.sol:114 `prove_setAccountVersion_StoresTheFlagOfTheVersion` |
