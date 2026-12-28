# UniswapV4HooksRegistry.addAssetModule

Code: `src/asset-modules/UniswapV4/UniswapV4HooksRegistry.sol` `addAssetModule` (:106-111). Any caller, owner, asset module and stored flag.

| Claim | Status | Evidence |
|---|---|---|
| reverts at its first failing check: `UNAUTHORIZED` unless the owner calls, `AssetModNotUnique` for an added asset module | proven | test/symbolic/asset-modules/UniswapV4HooksRegistry/UniswapV4HooksRegistry.symbolic.t.sol:245 `prove_addAssetModule_RevertsAtItsFirstFailingCheckAndElseAddsTheModule` |
| else sets the flag of the asset module, emits `AssetModuleAdded` and changes nothing else | proven | test/symbolic/asset-modules/UniswapV4HooksRegistry/UniswapV4HooksRegistry.symbolic.t.sol:245 `prove_addAssetModule_RevertsAtItsFirstFailingCheckAndElseAddsTheModule` |
