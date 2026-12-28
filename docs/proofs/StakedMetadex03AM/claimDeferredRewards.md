# StakedMetadex03AM.claimDeferredRewards

Code: `src/asset-modules/Metadex03/StakedMetadex03AM.sol` `claimDeferredRewards` (:352-360). Any id, owner, surplus recipient, pool and gauge of the pool. The factory registry and the gauge answer any word, or revert with any word. Fixed: the caller is one address without a role.

| Claim | Status | Evidence |
|---|---|---|
| reverts at its first failing check: `REENTRANCY`, `GaugeNotValid` unless the gauge is that of its pool in the module, `PositionNotBurned` for an id with an owner, or the reason of the contract that reverts | proven | test/symbolic/asset-modules/StakedMetadex03AM/StakedMetadex03AMPositions.symbolic.t.sol:405 `prove_claimDeferredRewards_ClaimsForABurnedPositionToTheSurplusRecipient` |
| else claims the emissions of the staker to the surplus recipient when the gauge defers any, for any caller, and makes no other call | proven | test/symbolic/asset-modules/StakedMetadex03AM/StakedMetadex03AMPositions.symbolic.t.sol:405 `prove_claimDeferredRewards_ClaimsForABurnedPositionToTheSurplusRecipient` |
| writes nothing and emits nothing | proven | test/symbolic/asset-modules/StakedMetadex03AM/StakedMetadex03AMPositions.symbolic.t.sol:405 `prove_claimDeferredRewards_ClaimsForABurnedPositionToTheSurplusRecipient` |
