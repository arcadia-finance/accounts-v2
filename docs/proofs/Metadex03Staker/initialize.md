# Metadex03Staker.initialize

Code: `src/asset-modules/Metadex03/Metadex03Staker.sol` `initialize` (:61-65). The staker is a minimal proxy of the implementation, as the module creates it. Any caller and amount. The gauge and the asset are mocks: each call answers any word or reverts with any word.

| Claim | Status | Evidence |
|---|---|---|
| reverts with `OnlyAssetModule` unless the asset module calls, then with the reason of the first call that reverts | proven | test/symbolic/asset-modules/Metadex03Staker/Metadex03Staker.symbolic.t.sol:41 `prove_initialize_ApprovesTheAssetModuleAndTheGaugeForTheAssetModule` |
| else calls the gauge for `setApprovalForAll` and `approveForClaim` of the asset module, and approves the gauge for the maximum uint256 of the asset, in that order and nothing else | proven | test/symbolic/asset-modules/Metadex03Staker/Metadex03Staker.symbolic.t.sol:41 `prove_initialize_ApprovesTheAssetModuleAndTheGaugeForTheAssetModule` |
| reverts without data for an asset whose `approve` returns no word, or a word above one | proven | test/symbolic/asset-modules/Metadex03Staker/Metadex03Staker.symbolic.t.sol:41 `prove_initialize_ApprovesTheAssetModuleAndTheGaugeForTheAssetModule` |
