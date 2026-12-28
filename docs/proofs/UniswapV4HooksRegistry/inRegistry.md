# UniswapV4HooksRegistry.inRegistry

Code: `src/asset-modules/UniswapV4/UniswapV4HooksRegistry.sol` `inRegistry` (:173-185). Any hooks and stored flag.

| Claim | Status | Evidence |
|---|---|---|
| is true for hooks without a before or after remove liquidity flag, and else is the stored flag | proven | test/symbolic/asset-modules/UniswapV4HooksRegistry/UniswapV4HooksRegistry.symbolic.t.sol:368 `prove_inRegistry_IsTrueWithoutARemoveFlagAndElseTheFlagOfTheHooks` |
