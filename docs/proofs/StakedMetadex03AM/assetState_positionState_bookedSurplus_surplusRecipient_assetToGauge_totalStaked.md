# StakedMetadex03AM.assetState_positionState_bookedSurplus_surplusRecipient_assetToGauge_totalStaked

Code: `src/asset-modules/abstracts/AbstractStakingAM.sol` `bookedSurplus` (:52), `surplusRecipient` (:55), `assetState` (:62), `positionState` (:64), `totalStaked` (:527-529), `src/asset-modules/Metadex03/StakedMetadex03AM.sol` `assetToGauge` (:64). Any stored words of any asset and id.

| Claim | Status | Evidence |
|---|---|---|
| each returns its own part of its own word, `totalStaked` the total in `assetState` | proven | test/symbolic/asset-modules/StakedMetadex03AM/StakedMetadex03AM.symbolic.t.sol:206 `prove_assetState_positionState_bookedSurplus_surplusRecipient_assetToGauge_totalStaked_ReadTheirWords` |
