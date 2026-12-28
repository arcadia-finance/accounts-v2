# AbstractPrimaryAM.setRiskParameters

Code: `src/asset-modules/abstracts/AbstractPrimaryAM.sol` `setRiskParameters` (:171-188). Any caller, arguments and stored words. The proofs run on `PrimaryAMMock`, which adds no line to the function.

| Claim | Status | Evidence |
|---|---|---|
| it reverts with `OnlyRegistry`, `CollFactorNotInLimits` for a collateral factor above 10,000, `LiqFactorNotInLimits` for a liquidation factor above 10,000 and `CollFactorExceedsLiqFactor`, in this order, and for no other reason | proven | test/symbolic/asset-modules/AbstractPrimaryAM.symbolic.t.sol:240 `prove_setRiskParameters_StoresOrderedFactorsAndLeavesTheExposure` |
| else it stores the maximum exposure and both factors, `lastExposureAsset` stays the same and no other slot changes (`otherSlot` is any slot but the one that is written) | proven | test/symbolic/asset-modules/AbstractPrimaryAM.symbolic.t.sol:240 `prove_setRiskParameters_StoresOrderedFactorsAndLeavesTheExposure` |
