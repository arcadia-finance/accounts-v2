# RegistryL2._isSequencerDown

Code: `src/registries/RegistryL2.sol` `_isSequencerDown` (:178-190). Any creditor, grace period, block time and answer of the oracle, a mock whose first and fifth words fit a `uint80`.

| Claim | Status | Evidence |
|---|---|---|
| for an oracle that answers, `success` is true, and `sequencerDown` is true exactly when the answer is 1 or `block.timestamp - startedAt < gracePeriod` of the creditor | proven | test/symbolic/registries/RegistryL2.symbolic.t.sol:140 `prove_isSequencerDown_IsTrueAtAnswerOneAndWithinTheGracePeriod`, for a `startedAt` of at most the block time |
| for an oracle that reverts, both are false: the sequencer counts as up | proven | test/symbolic/registries/RegistryL2.symbolic.t.sol:140 `prove_isSequencerDown_IsTrueAtAnswerOneAndWithinTheGracePeriod` |
