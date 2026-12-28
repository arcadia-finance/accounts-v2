# UniswapV4HooksRegistry.isAllowed

Code: `src/asset-modules/UniswapV4/UniswapV4HooksRegistry.sol` `isAllowed` (:158-166). Any caller, asset and id. The position manager is a mock that returns any pool key and position info for the id, or reverts with any word. The hooks have one fixed asset module or none. The registry and the asset module are mocks that return any flag.

| Claim | Status | Evidence |
|---|---|---|
| returns the answer of the registry to an added asset module | proven | test/symbolic/asset-modules/UniswapV4HooksRegistry/UniswapV4HooksRegistry.symbolic.t.sol:406 `prove_isAllowed_AsksTheRegistryForAModuleAndElseTheModuleOfThePosition` |
| returns to any other caller the answer of the asset module of the position, false without one, and reverts with the reason of the position manager | proven | test/symbolic/asset-modules/UniswapV4HooksRegistry/UniswapV4HooksRegistry.symbolic.t.sol:406 `prove_isAllowed_AsksTheRegistryForAModuleAndElseTheModuleOfThePosition` |
