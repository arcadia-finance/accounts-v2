# StakedMetadex03AM.setSurplusRecipient

Code: `src/asset-modules/abstracts/AbstractStakingAM.sol` `setSurplusRecipient` (:539-541), `_setSurplusRecipient` (:547-552). Any owner, recipients and any caller but the zero address and the contracts of the proof.

| Claim | Status | Evidence |
|---|---|---|
| reverts with `UNAUTHORIZED` unless the owner calls, then with `RecipientNotValid` for the zero address and the module; else writes only the recipient and emits `SurplusRecipientSet` | proven | test/symbolic/asset-modules/StakedMetadex03AM/StakingAM.symbolic.t.sol:32 `prove_setSurplusRecipient_WritesTheRecipientForTheOwner` |
