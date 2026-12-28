# UniswapV4HooksRegistry.addHooks

Code: `src/asset-modules/UniswapV4/UniswapV4HooksRegistry.sol` `addHooks` (:138-146). Any caller, asset type, hooks and other stored word.

| Claim | Status | Evidence |
|---|---|---|
| reverts at its first failing check: `OnlyAssetModule` unless an added asset module calls, `InvalidAssetType` for another type than 2, `AssetAlreadyInRegistry` for added hooks and for hooks without a before or after remove liquidity flag | proven | test/symbolic/asset-modules/UniswapV4HooksRegistry/UniswapV4HooksRegistry.symbolic.t.sol:320 `prove_addHooks_RevertsAtItsFirstFailingCheckAndElseSetsTheCallerAsTheirModule` |
| else sets the flag of the hooks and the caller as their asset module, and changes nothing else | proven | test/symbolic/asset-modules/UniswapV4HooksRegistry/UniswapV4HooksRegistry.symbolic.t.sol:320 `prove_addHooks_RevertsAtItsFirstFailingCheckAndElseSetsTheCallerAsTheirModule` |
