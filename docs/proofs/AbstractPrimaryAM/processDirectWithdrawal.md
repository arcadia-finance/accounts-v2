# AbstractPrimaryAM.processDirectWithdrawal

Code: `src/asset-modules/abstracts/AbstractPrimaryAM.sol` `processDirectWithdrawal` (:284-301). Any caller, creditor, asset, id, amount and stored words. The proofs run on `PrimaryAMMock`, which adds no line to the function.

| Claim | Status | Evidence |
|---|---|---|
| it reverts with `OnlyRegistry` for another caller and never for the registry, whatever `maxExposure` is | proven | test/symbolic/asset-modules/AbstractPrimaryAM.symbolic.t.sol:379 `prove_processDirectWithdrawal_NeverRevertsAndSubtractsTheAmountDownToZero` |
| it stores `lastExposureAsset - amount`, or zero when that is negative | proven | test/symbolic/asset-modules/AbstractPrimaryAM.symbolic.t.sol:379 `prove_processDirectWithdrawal_NeverRevertsAndSubtractsTheAmountDownToZero` |
| no other field and no other slot changes (`otherSlot` is any slot but the one that is written) | proven | test/symbolic/asset-modules/AbstractPrimaryAM.symbolic.t.sol:379 `prove_processDirectWithdrawal_NeverRevertsAndSubtractsTheAmountDownToZero` |
| the subtraction is never cut off at zero while accounts withdraw at most what they hold | proven | test/symbolic/lean/Proofs/Exposure.lean:68 `Exposure.step_KeepsTheSum` |
