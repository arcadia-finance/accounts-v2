# UniswapV4HooksRegistry.constructor

Code: `src/asset-modules/UniswapV4/UniswapV4HooksRegistry.sol` `constructor` (:88-96). Any owner and registry. The position manager has one fixed address, since it is called, and does not revert.

| Claim | Status | Evidence |
|---|---|---|
| sets the `owner`, `REGISTRY` and `ASSET_TYPE` 2, and deploys the default asset module with the same owner and itself as registry | proven | test/symbolic/asset-modules/UniswapV4HooksRegistry/UniswapV4HooksRegistry.symbolic.t.sol:204 `prove_constructor_DeploysTheDefaultModuleOfItsOwnerAndAddsIt` |
| adds the default asset module, which `DEFAULT_UNISWAP_V4_AM` returns, and emits `AssetModuleAdded` for it | proven | test/symbolic/asset-modules/UniswapV4HooksRegistry/UniswapV4HooksRegistry.symbolic.t.sol:204 `prove_constructor_DeploysTheDefaultModuleOfItsOwnerAndAddsIt` |
