# UniswapV4HooksRegistry.isAssetModule_hooksToAssetModule

Code: `src/asset-modules/UniswapV4/UniswapV4HooksRegistry.sol` `isAssetModule` (:44), `hooksToAssetModule` (:46). Any key and stored word.

| Claim | Status | Evidence |
|---|---|---|
| each returns the flag or the address of its own word | proven | test/symbolic/asset-modules/UniswapV4HooksRegistry/UniswapV4HooksRegistry.symbolic.t.sol:232 `prove_isAssetModule_hooksToAssetModule_ReadTheirWords` |
