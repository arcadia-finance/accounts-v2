# AbstractPrimaryAM.processIndirectWithdrawal

Code: `src/asset-modules/abstracts/AbstractPrimaryAM.sol` `processIndirectWithdrawal` (:321-351). Any caller, arguments, stored words and answer of the registry. An oracle sequence without a rate makes `getValue`, and so this function, revert. The proofs run on `PrimaryAMMock`, which adds no line to the function.

| Claim | Status | Evidence |
|---|---|---|
| the new exposure is `lastExposureAsset` plus the delta, or zero when that is negative, for every `int256` delta | proven | test/symbolic/asset-modules/AbstractPrimaryAM.symbolic.t.sol:407 `prove_processIndirectWithdrawal_IsNotBlockedByMaxExposureAndAddsTheDelta` |
| it reverts with `OnlyRegistry`, with `Overflow` when the new exposure is above `type(uint112).max`, and then exactly when `getValue` of `exposureUpperAssetToAsset` does, in this order: `maxExposure` never makes it revert | proven | test/symbolic/asset-modules/AbstractPrimaryAM.symbolic.t.sol:407 `prove_processIndirectWithdrawal_IsNotBlockedByMaxExposureAndAddsTheDelta` |
| else it returns that value and stores the new exposure: the cast to `uint112` loses no bit | proven | test/symbolic/asset-modules/AbstractPrimaryAM.symbolic.t.sol:407 `prove_processIndirectWithdrawal_IsNotBlockedByMaxExposureAndAddsTheDelta` |
| no other field and no other slot changes (`otherSlot` is any slot but the one that is written) | proven | test/symbolic/asset-modules/AbstractPrimaryAM.symbolic.t.sol:407 `prove_processIndirectWithdrawal_IsNotBlockedByMaxExposureAndAddsTheDelta` |
| `Overflow` is reached only when the balances and the synced exposures together exceed `type(uint112).max` | proven | test/symbolic/lean/Proofs/Exposure.lean:140 `Exposure.step_IndirectWithdrawalRevertsOnlyAboveUint112` |
