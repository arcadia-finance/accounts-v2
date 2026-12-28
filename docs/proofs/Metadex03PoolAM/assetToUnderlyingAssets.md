# Metadex03PoolAM.assetToUnderlyingAssets

Code: `src/asset-modules/Aerodrome-Finance/AerodromePoolAM.sol` `assetToUnderlyingAssets` (:36). Any asset key, index and stored words of two underlying assets.

| Claim | Status | Evidence |
|---|---|---|
| it returns the key of the index, and reverts with empty data for an index above one | proven | test/symbolic/asset-modules/DefaultUniswapV4AM/TokenPairAM.symbolic.t.sol:125 `prove_assetToUnderlyingAssets_ReadsTheKeyOfTheIndex` |
