# UniswapV4HooksRegistry.getValue_getRiskFactors

Code: `src/asset-modules/UniswapV4/UniswapV4HooksRegistry.sol` `getValue` (:230-237), `getRiskFactors` (:269-276). Any arguments. The position manager is a mock that returns any pool key and position info for the id, or reverts with any word. The hooks have one fixed asset module or none. The asset module is a mock that returns or reverts with any words.

| Claim | Status | Evidence |
|---|---|---|
| each returns or reverts with the answer of the asset module of the position to the same call | proven | test/symbolic/asset-modules/UniswapV4HooksRegistry/UniswapV4HooksRegistry.symbolic.t.sol:440 `prove_getValue_getRiskFactors_ReturnTheAnswerOfTheModule` |
| each reverts with the reason of the position manager, and with empty data without an asset module | proven | test/symbolic/asset-modules/UniswapV4HooksRegistry/UniswapV4HooksRegistry.symbolic.t.sol:440 `prove_getValue_getRiskFactors_ReturnTheAnswerOfTheModule` |
