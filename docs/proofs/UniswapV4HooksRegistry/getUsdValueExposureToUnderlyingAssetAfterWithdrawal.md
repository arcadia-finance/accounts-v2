# UniswapV4HooksRegistry.getUsdValueExposureToUnderlyingAssetAfterWithdrawal

Code: `src/asset-modules/UniswapV4/UniswapV4HooksRegistry.sol` `getUsdValueExposureToUnderlyingAssetAfterWithdrawal` (:415-430). Any caller, arguments and stored flag. The registry is a mock that returns or reverts with any words.

| Claim | Status | Evidence |
|---|---|---|
| reverts with `OnlyAssetModule` unless an added asset module calls | proven | test/symbolic/asset-modules/UniswapV4HooksRegistry/UniswapV4HooksRegistry.symbolic.t.sol:571 `prove_getUsdValueExposureToUnderlyingAssetAfterWithdrawal_ForwardsTheCallOfAModuleToTheRegistry` |
| else makes one call to the registry with the same calldata, and returns or reverts with its answer | proven | test/symbolic/asset-modules/UniswapV4HooksRegistry/UniswapV4HooksRegistry.symbolic.t.sol:571 `prove_getUsdValueExposureToUnderlyingAssetAfterWithdrawal_ForwardsTheCallOfAModuleToTheRegistry` |
