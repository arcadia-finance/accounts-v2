# UniswapV4HooksRegistry.getValuesInUsdRecursive_getRiskFactors

Code: `src/asset-modules/UniswapV4/UniswapV4HooksRegistry.sol` `getValuesInUsdRecursive` (:444-451), `getRiskFactors` (:286-292). Any creditor, and at most two assets. The registry is a mock that returns any words and does not revert.

| Claim | Status | Evidence |
|---|---|---|
| each returns the answer of the registry to the same call | proven | test/symbolic/asset-modules/UniswapV4HooksRegistry/UniswapV4HooksRegistry.symbolic.t.sol:632 `prove_getValuesInUsdRecursive_ReturnsTheAnswerOfTheRegistry`, test/symbolic/asset-modules/UniswapV4HooksRegistry/UniswapV4HooksRegistry.symbolic.t.sol:662 `prove_getRiskFactors_ReturnsTheAnswerOfTheRegistry` |
