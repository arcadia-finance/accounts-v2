# WrappedMetadex03AM.addAsset

Code: `src/asset-modules/Aerodrome-Finance/WrappedAerodromeAM.sol` `addAsset` (:142-149). Any caller. The registry returns any flag and the pool any two tokens, or they revert with any word. Fixed: the address of the pool.

| Claim | Status | Evidence |
|---|---|---|
| it reverts at its first failing check: the revert of the registry, `PoolNotAllowed` for a pool the registry does not allow, the revert of `tokens` of the pool | proven | test/symbolic/asset-modules/WrappedMetadex03AM/WrappedMetadex03AM_Value.symbolic.t.sol:175 `prove_addAsset_StoresTheTokensOfAnAllowedPoolForAnyCaller` |
| else it stores both tokens of the pool, for any caller, and no other slot changes (`otherSlot` is any slot but the two that are written) | proven | test/symbolic/asset-modules/WrappedMetadex03AM/WrappedMetadex03AM_Value.symbolic.t.sol:175 `prove_addAsset_StoresTheTokensOfAnAllowedPoolForAnyCaller` |
