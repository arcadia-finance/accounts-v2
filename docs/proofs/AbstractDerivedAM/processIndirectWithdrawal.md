# AbstractDerivedAM.processIndirectWithdrawal

Code: `src/asset-modules/abstracts/AbstractDerivedAM.sol` `processIndirectWithdrawal` (:330-350). Any caller, arguments and stored words. `_processDeposit` and `_processWithdrawal` answer any words or revert in these proofs, through an override of the harness. Their own claims are in [_processDeposit.md](_processDeposit.md) and [_processWithdrawal.md](_processWithdrawal.md).

| Claim | Status | Evidence |
|---|---|---|
| it reverts with `OnlyRegistry`, then as `_getAndUpdateExposureAsset` for the delta, then as `_processWithdrawal`, then without data when `usdExposureAsset * exposureUpperAssetToAsset` exceeds a word and neither `exposureAsset` nor `usdExposureAsset` is zero, and for no other reason | proven | test/symbolic/asset-modules/AbstractDerivedAM.symbolic.t.sol:688 `prove_processIndirectWithdrawal_ReturnsTheShareOfTheUpperAssetInTheUsdExposure` |
| else it returns `usdExposureAsset * exposureUpperAssetToAsset / exposureAsset`, rounded down, or zero when `exposureAsset` or `usdExposureAsset` is zero | proven | test/symbolic/asset-modules/AbstractDerivedAM.symbolic.t.sol:688 `prove_processIndirectWithdrawal_ReturnsTheShareOfTheUpperAssetInTheUsdExposure` |
