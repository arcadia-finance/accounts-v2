# WrappedMetadex03AM.isAllowed

Code: `src/asset-modules/Aerodrome-Finance/WrappedAerodromeAM.sol` `isAllowed` (:161-163). Any asset, any id and any id of the last position.

| Claim | Status | Evidence |
|---|---|---|
| it returns true exactly for the asset module itself with an id of at most `lastPositionId`: also for id zero and for a burned position, which have no liquidity and no fees | proven | test/symbolic/asset-modules/WrappedMetadex03AM/WrappedMetadex03AM_Value.symbolic.t.sol:215 `prove_isAllowed_IsTrueForItsOwnIdsUpToTheLastPosition` |
