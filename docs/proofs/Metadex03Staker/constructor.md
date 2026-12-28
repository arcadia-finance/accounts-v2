# Metadex03Staker.constructor

Code: `src/asset-modules/Metadex03/Metadex03Staker.sol` `constructor` (:48-50), `onlyAssetModule` (:39-42). The staker is a minimal proxy of the implementation, as the module creates it. Any caller and amount. The gauge and the asset are mocks: each call answers any word or reverts with any word.

| Claim | Status | Evidence |
|---|---|---|
| the asset module of each proxy is the deployer of the implementation: every function reverts with `OnlyAssetModule` for any other caller | proven | test/symbolic/asset-modules/Metadex03Staker/Metadex03Staker.symbolic.t.sol:41 `prove_initialize_ApprovesTheAssetModuleAndTheGaugeForTheAssetModule`, test/symbolic/asset-modules/Metadex03Staker/Metadex03Staker.symbolic.t.sol:62 `prove_deposit_DepositsTheAmountInTheGaugeForTheAssetModule`, test/symbolic/asset-modules/Metadex03Staker/Metadex03Staker.symbolic.t.sol:81 `prove_emergencyWithdraw_SendsTheAmountOfTheGaugeToTheAssetModule` |
