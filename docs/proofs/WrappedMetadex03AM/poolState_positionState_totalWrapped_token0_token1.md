# WrappedMetadex03AM.poolState, positionState, totalWrapped, token0 and token1

Code: `src/asset-modules/Aerodrome-Finance/WrappedAerodromeAM.sol` `totalWrapped` (:527-529) and the getters of `poolState`, `positionState`, `token0` and `token1`. Any pool, position and stored words.

| Claim | Status | Evidence |
|---|---|---|
| every field is read from its own part of its own word, and `totalWrapped` is that field of `poolState` | proven | test/symbolic/asset-modules/WrappedMetadex03AM/WrappedMetadex03AM_Value.symbolic.t.sol:226 `prove_poolState_positionState_totalWrapped_token0_token1_ReadTheirWords` |
