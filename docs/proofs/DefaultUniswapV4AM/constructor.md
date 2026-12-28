# DefaultUniswapV4AM.constructor

Code: `src/asset-modules/UniswapV4/DefaultUniswapV4AM.sol` `constructor` (:76-79). Any owner and registry. The position manager has one fixed address, since it is called, and returns any pool manager or reverts with any word.

| Claim | Status | Evidence |
|---|---|---|
| sets the `owner`, `REGISTRY` and `ASSET_TYPE` 2, the position manager and the pool manager that the position manager returns | proven | test/symbolic/asset-modules/DefaultUniswapV4AM/DefaultUniswapV4AM.symbolic.t.sol:172 `prove_constructor_SetsTheOwnerTheRegistryAndBothManagers` |
| reverts only when the position manager reverts | proven | test/symbolic/asset-modules/DefaultUniswapV4AM/DefaultUniswapV4AM.symbolic.t.sol:172 `prove_constructor_SetsTheOwnerTheRegistryAndBothManagers` |
