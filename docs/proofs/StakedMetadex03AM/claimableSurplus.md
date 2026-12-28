# StakedMetadex03AM.claimableSurplus

Code: `src/asset-modules/abstracts/AbstractStakingAM.sol` `claimableSurplus` (:558-560). Any words of the module. The reward token answers any balance, or reverts with any word.

| Claim | Status | Evidence |
|---|---|---|
| is `bookedSurplus` plus the reward balance less the last reward balance; reverts only with the reason of the reward token, and with `Panic(0x11)` when the sum or the difference does not fit | proven | test/symbolic/asset-modules/StakedMetadex03AM/StakingAM.symbolic.t.sol:71 `prove_claimableSurplus_IsTheRewardBalanceAboveTheRewardsOfThePositions` |
