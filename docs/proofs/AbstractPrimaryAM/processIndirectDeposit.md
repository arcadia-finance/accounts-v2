# AbstractPrimaryAM.processIndirectDeposit

Code: `src/asset-modules/abstracts/AbstractPrimaryAM.sol` `processIndirectDeposit` (:238-273). Any caller, arguments, stored words and answer of the registry. The proofs run on `PrimaryAMMock`, which adds no line to the function.

| Claim | Status | Evidence |
|---|---|---|
| the new exposure is `lastExposureAsset` plus the delta, or zero when that is negative, for every `int256` delta, the lowest one included | proven | test/symbolic/asset-modules/AbstractPrimaryAM.symbolic.t.sol:318 `prove_processIndirectDeposit_PassesOnlyBelowMaxExposureAndAddsTheDelta` |
| it reverts with `OnlyRegistry`, with `ExposureNotInLimits` when the new exposure is `maxExposure` or more, and then exactly when `getValue` of `exposureUpperAssetToAsset` does, in this order | proven | test/symbolic/asset-modules/AbstractPrimaryAM.symbolic.t.sol:318 `prove_processIndirectDeposit_PassesOnlyBelowMaxExposureAndAddsTheDelta` |
| else it returns 1 and that value, and stores the new exposure: the cast to `uint112` loses no bit | proven | test/symbolic/asset-modules/AbstractPrimaryAM.symbolic.t.sol:318 `prove_processIndirectDeposit_PassesOnlyBelowMaxExposureAndAddsTheDelta` |
| no other field and no other slot changes (`otherSlot` is any slot but the one that is written) | proven | test/symbolic/asset-modules/AbstractPrimaryAM.symbolic.t.sol:318 `prove_processIndirectDeposit_PassesOnlyBelowMaxExposureAndAddsTheDelta` |
