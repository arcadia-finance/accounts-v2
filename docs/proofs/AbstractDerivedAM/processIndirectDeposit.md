# AbstractDerivedAM.processIndirectDeposit

Code: `src/asset-modules/abstracts/AbstractDerivedAM.sol` `processIndirectDeposit` (:271-295). Any caller, arguments and stored words. `_processDeposit` and `_processWithdrawal` answer any words or revert in these proofs, through an override of the harness. Their own claims are in [_processDeposit.md](_processDeposit.md) and [_processWithdrawal.md](_processWithdrawal.md).

| Claim | Status | Evidence |
|---|---|---|
| it reverts with `OnlyRegistry`, then as `_getAndUpdateExposureAsset` for the delta, then as `_processDeposit`, then without data when `usdExposureAsset * exposureUpperAssetToAsset` exceeds a word and neither `exposureAsset` nor `usdExposureAsset` is zero, and for no other reason | proven | test/symbolic/asset-modules/AbstractDerivedAM.symbolic.t.sol:564 `prove_processIndirectDeposit_ReturnsTheShareOfTheUpperAssetInTheUsdExposure` |
| else it returns the calls of `_processDeposit` plus one modulo 2^256 and `usdExposureAsset * exposureUpperAssetToAsset / exposureAsset`, rounded down, or zero when `exposureAsset` or `usdExposureAsset` is zero | proven | test/symbolic/asset-modules/AbstractDerivedAM.symbolic.t.sol:564 `prove_processIndirectDeposit_ReturnsTheShareOfTheUpperAssetInTheUsdExposure` |
