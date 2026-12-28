# UniswapV3AM.constructor

Code: `src/asset-modules/UniswapV3/UniswapV3AM.sol` `constructor` (:69-72). Any owner and registry. The position manager has one fixed address, since it is called, and returns any factory or reverts with any word.

| Claim | Status | Evidence |
|---|---|---|
| sets the `owner`, `REGISTRY` and `ASSET_TYPE` 2, the position manager and the factory that the position manager returns | proven | test/symbolic/asset-modules/UniswapV3AM/UniswapV3AM.symbolic.t.sol:66 `prove_constructor_SetsTheOwnerTheRegistryThePositionManagerAndItsFactory` |
| reverts only when the position manager reverts | proven | test/symbolic/asset-modules/UniswapV3AM/UniswapV3AM.symbolic.t.sol:66 `prove_constructor_SetsTheOwnerTheRegistryThePositionManagerAndItsFactory` |
