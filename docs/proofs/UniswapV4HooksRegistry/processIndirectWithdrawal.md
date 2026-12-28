# UniswapV4HooksRegistry.processIndirectWithdrawal

Code: `src/asset-modules/UniswapV4/UniswapV4HooksRegistry.sol` `processIndirectWithdrawal` (:360-371). Any caller and arguments. The position manager is a mock that returns any pool key and position info for the id, or reverts with any word. The hooks have one fixed asset module or none. The asset module is a mock that returns or reverts with any words.

| Claim | Status | Evidence |
|---|---|---|
| reverts with `OnlyRegistry` unless the registry calls | proven | test/symbolic/asset-modules/UniswapV4HooksRegistry/UniswapV4HooksRegistry.symbolic.t.sol:531 `prove_processIndirectWithdrawal_ForwardsTheCallOfTheRegistryToTheModule` |
| reverts with the reason of the position manager, and with empty data when no asset module has code for the position | proven | test/symbolic/asset-modules/UniswapV4HooksRegistry/UniswapV4HooksRegistry.symbolic.t.sol:531 `prove_processIndirectWithdrawal_ForwardsTheCallOfTheRegistryToTheModule` |
| else makes one call to the asset module of the position with the same calldata, and returns or reverts with its answer | proven | test/symbolic/asset-modules/UniswapV4HooksRegistry/UniswapV4HooksRegistry.symbolic.t.sol:531 `prove_processIndirectWithdrawal_ForwardsTheCallOfTheRegistryToTheModule` |
