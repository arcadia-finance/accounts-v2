# StakedMetadex03AM.claimSurplus

Code: `src/asset-modules/abstracts/AbstractStakingAM.sol` `claimSurplus` (:565-576). Any words of the module, any caller but the zero address and the contracts of the proof. The reward token answers any words, or reverts with any word.

| Claim | Status | Evidence |
|---|---|---|
| reverts at its first failing check: `REENTRANCY`, `NotRecipient` unless the surplus recipient calls, the reverts of `claimableSurplus`, `Panic(0x11)`, or `TRANSFER_FAILED` | proven | test/symbolic/asset-modules/StakedMetadex03AM/StakingAM.symbolic.t.sol:94 `prove_claimSurplus_PaysTheClaimableSurplusToTheRecipient` |
| else transfers the claimable surplus to the caller, sets `bookedSurplus` to zero, lowers the last reward balance by it and emits `SurplusClaimed` | proven | test/symbolic/asset-modules/StakedMetadex03AM/StakingAM.symbolic.t.sol:94 `prove_claimSurplus_PaysTheClaimableSurplusToTheRecipient` |
| for a claimable surplus of zero it makes no transfer, and writes and emits nothing | proven | test/symbolic/asset-modules/StakedMetadex03AM/StakingAM.symbolic.t.sol:94 `prove_claimSurplus_PaysTheClaimableSurplusToTheRecipient` |
