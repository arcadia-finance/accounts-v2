# StakedMetadex03CLAM.claimableSurplus and claimSurplus

Code: `src/asset-modules/Slipstream/StakedSlipstreamAM.sol` `claimableSurplus` (:557-559), `claimSurplus` (:564-573). Any caller without code, surplus recipient and reward balance. The reward token is a mock that returns or reverts with any word.

| Claim | Status | Evidence |
|---|---|---|
| `claimableSurplus` returns the whole reward balance of the asset module, and reverts only with the reward token | proven | test/symbolic/asset-modules/StakedMetadex03CLAM/StakedSlipstreamAM.symbolic.t.sol:111 `prove_claimableSurplus_IsTheRewardBalance` |
| `claimSurplus` reverts at its first failing check: `REENTRANCY`, `NotRecipient` unless the surplus recipient calls, the revert of `balanceOf`, `TRANSFER_FAILED` | proven | test/symbolic/asset-modules/StakedMetadex03CLAM/StakedSlipstreamAM.symbolic.t.sol:68 `prove_claimSurplus_PaysTheRewardBalanceToTheSurplusRecipient`, test/symbolic/asset-modules/StakedMetadex03CLAM/StakedMetadex03CLAM_Positions.symbolic.t.sol:433 `prove_mint_burn_claimReward_emergencyBurn_claimDeferredRewards_claimSurplus_RevertWhileLocked` |
| else it pays the whole reward balance to the surplus recipient, and emits `SurplusClaimed` for an amount above zero. It writes only the lock | proven | test/symbolic/asset-modules/StakedMetadex03CLAM/StakedSlipstreamAM.symbolic.t.sol:68 `prove_claimSurplus_PaysTheRewardBalanceToTheSurplusRecipient` |
