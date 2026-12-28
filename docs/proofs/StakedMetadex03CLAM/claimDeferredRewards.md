# StakedMetadex03CLAM.claimDeferredRewards

Code: `src/asset-modules/Metadex03/StakedMetadex03CLAM.sol` `claimDeferredRewards` (:201-205), `_claimDeferred` (:212-216). Any caller without code, surplus recipient, factory of the gauge and deferred emissions, on a root or a leaf chain. The factory registry and the gauge are mocks that return or revert with any word.

| Claim | Status | Evidence |
|---|---|---|
| it reverts with `REENTRANCY`, with `GaugeNotValid` for a gauge of another factory, and with the contracts it asks. Any caller can call it | proven | test/symbolic/asset-modules/StakedMetadex03CLAM/StakedMetadex03CLAM_Positions.symbolic.t.sol:394 `prove_claimDeferredRewards_ClaimsTheDeferredEmissionsToTheSurplusRecipientForAnyCaller`, test/symbolic/asset-modules/StakedMetadex03CLAM/StakedMetadex03CLAM_Positions.symbolic.t.sol:433 `prove_mint_burn_claimReward_emergencyBurn_claimDeferredRewards_claimSurplus_RevertWhileLocked` |
| it claims deferred emissions above zero to the surplus recipient, for no position, and makes no claim for zero. It writes only the lock | proven | test/symbolic/asset-modules/StakedMetadex03CLAM/StakedMetadex03CLAM_Positions.symbolic.t.sol:394 `prove_claimDeferredRewards_ClaimsTheDeferredEmissionsToTheSurplusRecipientForAnyCaller` |
