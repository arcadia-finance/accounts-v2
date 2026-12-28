# UniswapV4HooksRegistry.getAssetModule

Code: `src/asset-modules/UniswapV4/UniswapV4HooksRegistry.sol` `getAssetModule` (:192-214). Any id. The position manager is a mock that returns any pool key and position info for the id, or reverts with any word. The hooks have one fixed asset module or none.

| Claim | Status | Evidence |
|---|---|---|
| is zero for a pool key without tick spacing, which the position manager gives for an unknown position | proven | test/symbolic/asset-modules/UniswapV4HooksRegistry/UniswapV4HooksRegistry.symbolic.t.sol:381 `prove_getAssetModule_IsTheDefaultModuleWithoutARemoveFlagAndElseTheModuleOfTheHooks` |
| else is the default asset module for hooks without a before or after remove liquidity flag, and else the asset module of the hooks | proven | test/symbolic/asset-modules/UniswapV4HooksRegistry/UniswapV4HooksRegistry.symbolic.t.sol:381 `prove_getAssetModule_IsTheDefaultModuleWithoutARemoveFlagAndElseTheModuleOfTheHooks` |
| reverts with the reason of the position manager | proven | test/symbolic/asset-modules/UniswapV4HooksRegistry/UniswapV4HooksRegistry.symbolic.t.sol:381 `prove_getAssetModule_IsTheDefaultModuleWithoutARemoveFlagAndElseTheModuleOfTheHooks` |
