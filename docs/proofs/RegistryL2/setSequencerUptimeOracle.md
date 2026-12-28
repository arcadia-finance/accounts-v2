# RegistryL2.setSequencerUptimeOracle

Code: `src/registries/RegistryL2.sol` `setSequencerUptimeOracle` (:196-207). Any owner, caller, block time and answers of both oracles, mocks that revert or answer five words, the first and the fifth of which fit a `uint80`.

| Claim | Status | Evidence |
|---|---|---|
| it reverts for a caller that is not the owner, with `OracleNotReverting` when the current oracle answers and with `OracleReverting` when the new one reverts, in this order | proven | test/symbolic/registries/RegistryL2.symbolic.t.sol:172 `prove_setSequencerUptimeOracle_ReplacesOnlyAnOracleThatRevertsByOneThatAnswers` |
| it panics when the current or the new oracle answers other than 1 with `startedAt` after the block time | proven | test/symbolic/registries/RegistryL2.symbolic.t.sol:172 `prove_setSequencerUptimeOracle_ReplacesOnlyAnOracleThatRevertsByOneThatAnswers` |
| else it replaces the oracle, and no other slot changes (`otherSlot` is any slot but the one that is written) | proven | test/symbolic/registries/RegistryL2.symbolic.t.sol:172 `prove_setSequencerUptimeOracle_ReplacesOnlyAnOracleThatRevertsByOneThatAnswers` |
