# StakedMetadex03CLAM.rewardOf

Code: `src/asset-modules/Metadex03/StakedMetadex03CLAM.sol` `rewardOf` (:122-130), `_heldEmissions` (:222-224), `src/asset-modules/Metadex03/libraries/Emissions.sol` `isMintable` (:52-55). Any position with a gauge, any word as status of the chain, any answers of the gauge and the emissions handler, or a revert with any word, and any `MIN_REDEEM_AMOUNT`, on a root or a leaf chain.

| Claim | Status | Evidence |
|---|---|---|
| it returns zero, without asking the gauge, for a chain that is neither `Active` nor `Sunset` | proven | test/symbolic/asset-modules/StakedMetadex03CLAM/StakedMetadex03CLAM_Positions.symbolic.t.sol:204 `prove_rewardOf_IsWhatAClaimPaysOnAChainThatMints` |
| else it returns `earned` of the position minus `deferredEmissions` of the asset module, and zero when that and the amount the emissions handler holds are below `MIN_REDEEM_AMOUNT` | proven | test/symbolic/asset-modules/StakedMetadex03CLAM/StakedMetadex03CLAM_Positions.symbolic.t.sol:204 `prove_rewardOf_IsWhatAClaimPaysOnAChainThatMints` |
| it reverts exactly with the contracts it asks (with the word of one of them when both `earned` and `deferredEmissions` revert), for a status that does not exist, when `earned` is below `deferredEmissions`, and when the sum with the held amount does not fit a word | proven | test/symbolic/asset-modules/StakedMetadex03CLAM/StakedMetadex03CLAM_Positions.symbolic.t.sol:204 `prove_rewardOf_IsWhatAClaimPaysOnAChainThatMints` |
