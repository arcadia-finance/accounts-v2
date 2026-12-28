# Metadex03PoolAM.constructor

Code: `src/asset-modules/Metadex03/Metadex03PoolAM.sol` `constructor` (:44-49), `src/asset-modules/Aerodrome-Finance/AerodromePoolAM.sol` `constructor` (:65-67). Any owner, registry and factories.

| Claim | Status | Evidence |
|---|---|---|
| sets the `owner`, `REGISTRY` and `ASSET_TYPE` 1, and the factories that `STABLE_POOL_FACTORY` and `VOLATILE_POOL_FACTORY` return | proven | test/symbolic/asset-modules/Metadex03PoolAM/Metadex03PoolAM.symbolic.t.sol:299 `prove_constructor_SetsTheOwnerTheRegistryAndBothFactories` |
| sets `AERO_FACTORY` to `Unused.IMMUTABLE` | proven | test/symbolic/asset-modules/Metadex03PoolAM/Metadex03PoolAM.symbolic.t.sol:299 `prove_constructor_SetsTheOwnerTheRegistryAndBothFactories` |
