# DefaultUniswapV4AM.isAllowed

Code: `src/asset-modules/UniswapV4/DefaultUniswapV4AM.sol` `isAllowed` (:123-146). Any asset, id, pool key, position info and liquidity. The position manager returns them or reverts with any word. The registry returns any flag for each token or reverts. The hash that gives the slot of the pool state is at most 2^256 - 7, so no offset from it overflows.

| Claim | Status | Evidence |
|---|---|---|
| is true for the position manager as asset, hooks without a before or after remove liquidity flag, two tokens the registry allows and a liquidity above zero, and else false | proven | test/symbolic/asset-modules/DefaultUniswapV4AM/PositionAM.symbolic.t.sol:162 `prove_isAllowed_IsTrueForALivePositionOfTwoAllowedTokensWithoutARemoveHook` |
| is false when the position manager reverts, and reverts only with the reason of the registry | proven | test/symbolic/asset-modules/DefaultUniswapV4AM/PositionAM.symbolic.t.sol:162 `prove_isAllowed_IsTrueForALivePositionOfTwoAllowedTokensWithoutARemoveHook` |
