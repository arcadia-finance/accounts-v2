# Metadex03Staker.emergencyWithdraw

Code: `src/asset-modules/Metadex03/Metadex03Staker.sol` `emergencyWithdraw` (:82-86). The staker is a minimal proxy of the implementation, as the module creates it. Any caller and amount. The gauge and the asset are mocks: each call answers any word or reverts with any word.

| Claim | Status | Evidence |
|---|---|---|
| reverts with `OnlyAssetModule` unless the asset module calls, then with the reason of the gauge, then with `TRANSFER_FAILED` for a transfer that reverts or returns another word than one | proven | test/symbolic/asset-modules/Metadex03Staker/Metadex03Staker.symbolic.t.sol:81 `prove_emergencyWithdraw_SendsTheAmountOfTheGaugeToTheAssetModule` |
| else calls `emergencyWithdraw` of the gauge with the amount and transfers the amount of the asset to the asset module, in that order and nothing else | proven | test/symbolic/asset-modules/Metadex03Staker/Metadex03Staker.symbolic.t.sol:81 `prove_emergencyWithdraw_SendsTheAmountOfTheGaugeToTheAssetModule` |
