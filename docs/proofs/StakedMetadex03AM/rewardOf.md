# StakedMetadex03AM.rewardOf

Code: `src/asset-modules/abstracts/AbstractStakingAM.sol` `rewardOf` (:631-641), `src/asset-modules/Metadex03/StakedMetadex03AM.sol` `_getCurrentReward` (:252-268), `_getRewardBalances` (:291-299). Any position with a gauge, any chain and any minimum amount to redeem. The leaf voter, the gauge and the handler answer any word, or revert with any word.

| Claim | Status | Evidence |
|---|---|---|
| is the stored reward for a status other than `Active` and `Sunset` | proven | test/symbolic/asset-modules/StakedMetadex03AM/StakedMetadex03AMPositions.symbolic.t.sol:454 `prove_rewardOf_IsTheLastRewardAndWhatAClaimReleasesOfTheEarnedEmissions` |
| else is the stored reward when the earned emissions and the amount the handler holds for the module are below the minimum amount to redeem, and the stored reward plus the earned emissions less the deferred ones from that minimum on | proven | test/symbolic/asset-modules/StakedMetadex03AM/StakedMetadex03AMPositions.symbolic.t.sol:454 `prove_rewardOf_IsTheLastRewardAndWhatAClaimReleasesOfTheEarnedEmissions` |
| reverts only with the reason of the contract that reverts, without data for a word that is not a status and for a sum above the maximum uint128, and with `Panic(0x11)` for deferred emissions above the earned ones or a sum that does not fit a word | proven | test/symbolic/asset-modules/StakedMetadex03AM/StakedMetadex03AMPositions.symbolic.t.sol:454 `prove_rewardOf_IsTheLastRewardAndWhatAClaimReleasesOfTheEarnedEmissions` |
