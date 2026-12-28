# StakedMetadex03AM.emergencyBurn

Code: `src/asset-modules/Metadex03/StakedMetadex03AM.sol` `emergencyBurn` (:312-339), `src/asset-modules/Metadex03/Metadex03Staker.sol` `emergencyWithdraw` (:82-86). Any position, state of its asset and state of the module. The gauge, the emissions handler, the tokens and the registry are mocks: each call answers any word or reverts with any word, and any call that is not expected reverts. Fixed: the caller is one address without code, with any owner of the position. The id is 1, on a leaf chain: the function does not read the chain.

| Claim | Status | Evidence |
|---|---|---|
| reverts at its first failing check: `REENTRANCY`, `NotOwner` unless the owner calls, the reason of the first call that reverts, `Panic(0x11)` for a sum or difference that does not fit, or `TRANSFER_FAILED` | proven | test/symbolic/asset-modules/StakedMetadex03AM/StakedMetadex03AMPositions.symbolic.t.sol:294 `prove_emergencyBurn_RevertsAtItsFirstFailingCheckAndPaysTheOwner` |
| else withdraws the amount staked through the staker without a claim, and pays the caller the stored rewards and the amount, in that order; it calls only the reward token, the staker, the gauge and the asset | proven | test/symbolic/asset-modules/StakedMetadex03AM/StakedMetadex03AMPositions.symbolic.t.sol:294 `prove_emergencyBurn_RevertsAtItsFirstFailingCheckAndPaysTheOwner` |
| else the position is burned, `totalStaked` falls by its amount, what the reward balance held above the last one is surplus, and nothing else is written | proven | test/symbolic/asset-modules/StakedMetadex03AM/StakedMetadex03AMPositions.symbolic.t.sol:294 `prove_emergencyBurn_RevertsAtItsFirstFailingCheckAndPaysTheOwner` |
| returns the rewards, and emits `Transfer`, `RewardPaid` for rewards above zero and `LiquidityDecreased` | proven | test/symbolic/asset-modules/StakedMetadex03AM/StakedMetadex03AMPositions.symbolic.t.sol:294 `prove_emergencyBurn_RevertsAtItsFirstFailingCheckAndPaysTheOwner` |
