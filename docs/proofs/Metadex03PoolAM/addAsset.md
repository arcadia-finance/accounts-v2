# Metadex03PoolAM.addAsset

Code: `src/asset-modules/Aerodrome-Finance/AerodromePoolAM.sol` `addAsset` (:79-105), `src/asset-modules/Metadex03/Metadex03PoolAM.sol` `_isPool` (:58-60), `_isStablePool` (:65-69). Any caller, owner and other stored word. The factories, the pool and the registry are mocks that return any flag or pool type or revert with any words. The pool returns two fixed tokens.

| Claim | Status | Evidence |
|---|---|---|
| reverts at its first failing check: `UNAUTHORIZED` unless the owner calls, `InvalidPool` for a pool of neither factory, `AssetNotAllowed` for a token the registry does not allow, `InvalidPoolType` for another type than `V2_STABLE` and `V2_VOLATILE` | proven | test/symbolic/asset-modules/Metadex03PoolAM/Metadex03PoolAM.symbolic.t.sol:324 `prove_addAsset_RevertsAtItsFirstFailingCheck` |
| reverts with the reason of a factory, the pool or the registry when one of them reverts, where the volatile factory is called only for a pool that is not of the stable factory | proven | test/symbolic/asset-modules/Metadex03PoolAM/Metadex03PoolAM.symbolic.t.sol:324 `prove_addAsset_RevertsAtItsFirstFailingCheck` |
| else sets the flag and the keys of both tokens, adds the pool to the registry with asset type 1 and changes nothing else than the information of a stable pool | proven | test/symbolic/asset-modules/Metadex03PoolAM/Metadex03PoolAM.symbolic.t.sol:341 `prove_addAsset_StoresThePool` |
| stores for a stable pool that it is stable, with ten to the power of 18 minus the decimals of each token as its unit correction, for tokens of up to 18 decimals of which one has 18 or the pair has 18 and 6 | proven | test/symbolic/asset-modules/Metadex03PoolAM/Metadex03PoolAM.symbolic.t.sol:379 `prove_addAsset_StoresTheUnitCorrectionsOfUpToEighteenDecimals`, test/symbolic/asset-modules/Metadex03PoolAM/Metadex03PoolAM.symbolic.t.sol:341 `prove_addAsset_StoresThePool` |
| reverts with an arithmetic panic for a stable pool of a token with more than 18 decimals and one with 18 | proven | test/symbolic/asset-modules/Metadex03PoolAM/Metadex03PoolAM.symbolic.t.sol:395 `prove_addAsset_RevertsForAStablePoolWithMoreThanEighteenDecimals` |
