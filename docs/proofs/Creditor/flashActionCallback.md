# Creditor.flashActionCallback

Code: `src/abstracts/Creditor.sol` `flashActionCallback` (:108-116). Any caller, any Account that can call back, and callback data of any zero, one or two words. `_flashActionCallback` has no body in `Creditor`: a harness answers it, which returns or reverts with any two words. `openMarginAccount`, `closeMarginAccount`, `getOpenPosition` and `startLiquidation` have no body in `Creditor` either, and no claim.

| Claim | Status | Evidence |
|---|---|---|
| it reverts with `Unauthorized` for another caller than `callbackAccount` | proven | test/symbolic/abstracts/Creditor.symbolic.t.sol:144 `prove_flashActionCallback_RevertsForAnotherCallerThanTheCallbackAccount` |
| for `callbackAccount` it reverts exactly when `_flashActionCallback` does, with the reason of that revert | proven | test/symbolic/abstracts/Creditor.symbolic.t.sol:165 `prove_flashActionCallback_ResetsTheCallbackAccountAndCallsBackOnce` |
| else it calls `_flashActionCallback` once, with the caller and the data unchanged, after `callbackAccount` is reset to zero | proven | test/symbolic/abstracts/Creditor.symbolic.t.sol:165 `prove_flashActionCallback_ResetsTheCallbackAccountAndCallsBackOnce` |
| no other slot changes (`otherSlot` is any slot but that of `callbackAccount`) | proven | test/symbolic/abstracts/Creditor.symbolic.t.sol:165 `prove_flashActionCallback_ResetsTheCallbackAccountAndCallsBackOnce` |
