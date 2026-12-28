# StakedMetadex03CLAM.setSurplusRecipient

Code: `src/asset-modules/Slipstream/StakedSlipstreamAM.sol` `setSurplusRecipient` (:538-540), `_setSurplusRecipient` (:546-551). Any caller, owner and recipient.

| Claim | Status | Evidence |
|---|---|---|
| it reverts with `UNAUTHORIZED` unless the owner calls, and then with `RecipientNotValid` for the zero address and the asset module | proven | test/symbolic/asset-modules/StakedMetadex03CLAM/StakedSlipstreamAM.symbolic.t.sol:31 `prove_setSurplusRecipient_SetsAnyRecipientButZeroAndItselfForTheOwner` |
| else it writes only the surplus recipient and emits `SurplusRecipientSet` | proven | test/symbolic/asset-modules/StakedMetadex03CLAM/StakedSlipstreamAM.symbolic.t.sol:31 `prove_setSurplusRecipient_SetsAnyRecipientButZeroAndItselfForTheOwner` |
