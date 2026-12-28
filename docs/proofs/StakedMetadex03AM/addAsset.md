# StakedMetadex03AM.addAsset

Code: `src/asset-modules/Metadex03/StakedMetadex03AM.sol` `addAsset` (:139-151), `src/asset-modules/abstracts/AbstractStakingAM.sol` `_addAsset` (:152-154). Any pool, factory and flags. The gauge, the factory registry and the registry answer any address or flag, or revert with any word. Fixed: the caller is one address without a role.

| Claim | Status | Evidence |
|---|---|---|
| reverts at its first failing check: `GaugeNotValid` when the factory registry has another pool for the gauge than its staking token, `GaugeNotValid` for a gauge of another factory than both gauge factories, `PoolNotAllowed` when the registry does not allow the pool, `AssetAlreadySet` for a pool that is added, or the reason of the contract that reverts | proven | test/symbolic/asset-modules/StakedMetadex03AM/StakedMetadex03AM.symbolic.t.sol:146 `prove_addAsset_RevertsAtItsFirstFailingCheckAndStoresTheGaugeOfThePool` |
| else the pool is allowed with this gauge, for any caller, and nothing else is written | proven | test/symbolic/asset-modules/StakedMetadex03AM/StakedMetadex03AM.symbolic.t.sol:146 `prove_addAsset_RevertsAtItsFirstFailingCheckAndStoresTheGaugeOfThePool` |
