# Metadex03CLAM.processIndirectWithdrawal

Code: `src/asset-modules/Slipstream/SlipstreamAM.sol` `processIndirectWithdrawal` (:576-590). Any caller, creditor, asset, id, amounts and stored words. In the proofs on the exposures `_processDeposit` and `_processWithdrawal` answer any words or revert, through an override of the harness, in the module and in `DerivedAM` alike.

| Claim | Status | Evidence |
|---|---|---|
| `processIndirectWithdrawal` returns, reverts and stores what `DerivedAM` does | proven | test/symbolic/asset-modules/DefaultUniswapV4AM/PositionAM.symbolic.t.sol:284 `prove_processIndirectWithdrawal_ActsAsDerivedAM`, claims on `DerivedAM` in docs/proofs/AbstractDerivedAM/processIndirectWithdrawal.md |
| a delta of minus one deletes the stored liquidity, and nothing else changes it | proven | test/symbolic/asset-modules/UniswapV3AM/ConcentratedLiquidityAM.symbolic.t.sol:309 `prove_processIndirectWithdrawal_DeletesTheLiquidityOnlyAtDeltaMinusOne` |
