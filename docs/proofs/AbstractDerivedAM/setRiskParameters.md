# AbstractDerivedAM.setRiskParameters

Code: `src/asset-modules/abstracts/AbstractDerivedAM.sol` `setRiskParameters` (:164-172). Any caller, arguments and stored words. The proofs run on `DerivedAMHarness`, where a mock answers any words for the functions without a body here (`_getUnderlyingAssets`, `_getUnderlyingAssetsAmounts`, `_calculateValueAndRiskFactors`).

| Claim | Status | Evidence |
|---|---|---|
| it reverts with `OnlyRegistry` and with `RiskFactorNotInLimits` for a factor above 10,000, in this order, and for no other reason | proven | test/symbolic/asset-modules/AbstractDerivedAM.symbolic.t.sol:308 `prove_setRiskParameters_StoresAFactorOfAtMostTenThousandAndLeavesTheExposure` |
| else it stores the maximum and the factor, `lastUsdExposureProtocol` stays the same and no other slot changes (`otherSlot` is any slot but the one that is written) | proven | test/symbolic/asset-modules/AbstractDerivedAM.symbolic.t.sol:308 `prove_setRiskParameters_StoresAFactorOfAtMostTenThousandAndLeavesTheExposure` |
