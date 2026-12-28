# StakedMetadex03CLAM.addGauge

Code: `src/asset-modules/Metadex03/StakedMetadex03CLAM.sol` `addGauge` (:102-112). Any caller, owner and gauge. The factory registry, the pool and the registry are mocks that return or revert with any word. Fixed: the address of the pool the factory registry answers. The tokens of the pool are any two different addresses.

| Claim | Status | Evidence |
|---|---|---|
| it reverts at its first failing check: `UNAUTHORIZED` unless the owner calls, `GaugeNotValid` for a gauge of another factory, `GaugeNotValid` when the pool of the gauge has another gauge, `AssetNotAllowed` when the registry does not allow token0, `AssetNotAllowed` when it does not allow token1, each after the reverts of the contracts it asks | proven | test/symbolic/asset-modules/StakedMetadex03CLAM/StakedMetadex03CLAM.symbolic.t.sol:163 `prove_addGauge_RevertsAtItsFirstFailingCheckAndStoresTheGaugeOfThePool` |
| else it writes the gauge of the pool, and nothing else | proven | test/symbolic/asset-modules/StakedMetadex03CLAM/StakedMetadex03CLAM.symbolic.t.sol:163 `prove_addGauge_RevertsAtItsFirstFailingCheckAndStoresTheGaugeOfThePool` |
