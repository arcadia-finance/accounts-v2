# StakedMetadex03CLAM.positionState, poolToGauge, surplusRecipient and assetToUnderlyingAssets

Code: `src/asset-modules/Slipstream/StakedSlipstreamAM.sol` the getters of `positionState`, `poolToGauge`, `surplusRecipient` and `assetToUnderlyingAssets`, `_getUnderlyingAssets` (:208-215). Any position, pool, asset key and stored words. Fixed: a position has three underlying assets, the number `mint` stores.

| Claim | Status | Evidence |
|---|---|---|
| `positionState` returns both ticks, the liquidity and the gauge from their own bits of the two words of the position, `poolToGauge` the address of the pool and `surplusRecipient` the stored address | proven | test/symbolic/asset-modules/StakedMetadex03CLAM/StakedMetadex03CLAM_Value.symbolic.t.sol:204 `prove_positionState_poolToGauge_surplusRecipient_ReadTheirWords` |
| `assetToUnderlyingAssets` returns the stored key of an index below three and reverts without data for a later index. The underlying assets of a position are these three keys | proven | test/symbolic/asset-modules/StakedMetadex03CLAM/StakedMetadex03CLAM_Value.symbolic.t.sol:228 `prove_assetToUnderlyingAssets_ReadsTheStoredKeysAndRevertsForALaterIndex` |
