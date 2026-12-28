# AbstractPrimaryAM.setOracles

Code: `src/asset-modules/abstracts/AbstractPrimaryAM.sol` `setOracles` (:93-104). Any owner, caller, asset, id, stored words and answers of the registry. The proofs run on `PrimaryAMMock`, which adds no line to the function.

| Claim | Status | Evidence |
|---|---|---|
| it reverts for a caller that is not the owner, with `OracleStillActive` when the registry answers true for the current sequence, and with `BadOracleSequence` when it answers false for the new one, in this order | proven | test/symbolic/asset-modules/AbstractPrimaryAM.symbolic.t.sol:123 `prove_setOracles_ReplacesOnlyABrokenSequenceByAWorkingOne` |
| else it replaces the oracle sequence of the asset, and no other slot changes (`otherSlot` is any slot but the one that is written) | proven | test/symbolic/asset-modules/AbstractPrimaryAM.symbolic.t.sol:123 `prove_setOracles_ReplacesOnlyABrokenSequenceByAWorkingOne` |
| when the registry reverts on the current sequence, or on the new one after a false answer for the current one, it reverts with the reason of the registry, so a current sequence on which the registry reverts cannot be replaced | proven | test/symbolic/asset-modules/AbstractPrimaryAM.symbolic.t.sol:168 `prove_setOracles_RevertsWhenTheRegistryCannotReadASequence`, for a new sequence that differs from the current one, and `otherSlot` is any slot but 0 |
