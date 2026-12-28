# AbstractPrimaryAM.processDirectDeposit

Code: `src/asset-modules/abstracts/AbstractPrimaryAM.sol` `processDirectDeposit` (:202-224). Any caller, creditor, asset, id, amount and stored words. The proofs run on `PrimaryAMMock`, which adds no line to the function.

| Claim | Status | Evidence |
|---|---|---|
| it reverts with `OnlyRegistry`, with a panic when `lastExposureAsset + amount` exceeds a word and with `ExposureNotInLimits` when the sum is `maxExposure` or more, in this order, and for no other reason | proven | test/symbolic/asset-modules/AbstractPrimaryAM.symbolic.t.sol:279 `prove_processDirectDeposit_PassesOnlyBelowMaxExposureAndAddsTheAmount` |
| else it returns 1 and stores `lastExposureAsset + amount`, which is below `maxExposure`: the cast to `uint112` loses no bit | proven | test/symbolic/asset-modules/AbstractPrimaryAM.symbolic.t.sol:279 `prove_processDirectDeposit_PassesOnlyBelowMaxExposureAndAddsTheAmount` |
| no other field and no other slot changes (`otherSlot` is any slot but the one that is written) | proven | test/symbolic/asset-modules/AbstractPrimaryAM.symbolic.t.sol:279 `prove_processDirectDeposit_PassesOnlyBelowMaxExposureAndAddsTheAmount` |
