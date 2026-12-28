# UniswapV4HooksRegistry.setRiskParametersOfDerivedAM

Code: `src/asset-modules/UniswapV4/UniswapV4HooksRegistry.sol` `setRiskParametersOfDerivedAM` (:252-259). Any caller and arguments. The creditor has one fixed address and any risk manager. The asset module is a mock that returns or reverts with any words.

| Claim | Status | Evidence |
|---|---|---|
| reverts with `Unauthorized` unless the risk manager of the creditor calls | proven | test/symbolic/asset-modules/UniswapV4HooksRegistry/UniswapV4HooksRegistry.symbolic.t.sol:592 `prove_setRiskParametersOfDerivedAM_OnlyTheRiskManagerSetsThemInTheModule` |
| else sets the parameters in the asset module with one call, and reverts with its reason | proven | test/symbolic/asset-modules/UniswapV4HooksRegistry/UniswapV4HooksRegistry.symbolic.t.sol:592 `prove_setRiskParametersOfDerivedAM_OnlyTheRiskManagerSetsThemInTheModule` |
