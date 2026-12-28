# Metadex03CLAM.isAllowed

Code: `src/asset-modules/Slipstream/SlipstreamAM.sol` `isAllowed` (:128-149). Any asset, id and words of the position. The position manager returns them or reverts with any word. The registry returns any flag for each token or reverts.

| Claim | Status | Evidence |
|---|---|---|
| is true for the position manager as asset, two tokens the registry allows and a liquidity above zero, and else false | proven | test/symbolic/asset-modules/DefaultUniswapV4AM/PositionAM.symbolic.t.sol:162 `prove_isAllowed_IsTrueForALivePositionOfTwoAllowedTokensWithoutARemoveHook` |
| is false when the position manager reverts, and reverts only with the reason of the registry | proven | test/symbolic/asset-modules/DefaultUniswapV4AM/PositionAM.symbolic.t.sol:162 `prove_isAllowed_IsTrueForALivePositionOfTwoAllowedTokensWithoutARemoveHook` |
