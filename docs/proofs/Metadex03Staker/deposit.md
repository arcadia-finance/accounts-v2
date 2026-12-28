# Metadex03Staker.deposit

Code: `src/asset-modules/Metadex03/Metadex03Staker.sol` `deposit` (:72-74). The staker is a minimal proxy of the implementation, as the module creates it. Any caller and amount. The gauge and the asset are mocks: each call answers any word or reverts with any word.

| Claim | Status | Evidence |
|---|---|---|
| reverts with `OnlyAssetModule` unless the asset module calls, then with the reason of the gauge; else deposits the amount in the gauge and calls nothing else | proven | test/symbolic/asset-modules/Metadex03Staker/Metadex03Staker.symbolic.t.sol:62 `prove_deposit_DepositsTheAmountInTheGaugeForTheAssetModule` |
