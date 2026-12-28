# StakedMetadex03AM.initialize

Code: `src/asset-modules/Metadex03/StakedMetadex03AM.sol` `initialize` (:125-129), `src/asset-modules/abstracts/AbstractStakingAM.sol` `initialize` (:137-142). Any owner and caller. The registry answers any flag, or reverts with any word.

| Claim | Status | Evidence |
|---|---|---|
| reverts at its first failing check: `UNAUTHORIZED` unless the owner calls, `RewardTokenNotAllowed` when the registry does not allow the reward token, or the reason of the registry | proven | test/symbolic/asset-modules/StakedMetadex03AM/StakedMetadex03AM.symbolic.t.sol:114 `prove_initialize_AddsTheModuleOnceTheRewardTokenIsAllowed` |
| else the module is an asset of itself and is added to the registry with asset type 2, and nothing else is written | proven | test/symbolic/asset-modules/StakedMetadex03AM/StakedMetadex03AM.symbolic.t.sol:114 `prove_initialize_AddsTheModuleOnceTheRewardTokenIsAllowed` |
