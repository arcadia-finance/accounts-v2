# Metadex03CLAM.processDirectWithdrawal

Code: `src/asset-modules/Slipstream/SlipstreamAM.sol` `processDirectWithdrawal` (:551-557). Any caller, creditor, asset, id, amounts and stored words. In the proofs on the exposures `_processDeposit` and `_processWithdrawal` answer any words or revert, through an override of the harness, in the module and in `DerivedAM` alike.

| Claim | Status | Evidence |
|---|---|---|
| `processDirectWithdrawal` returns, reverts and stores what `DerivedAM` does | proven | test/symbolic/asset-modules/DefaultUniswapV4AM/PositionAM.symbolic.t.sol:271 `prove_processDirectWithdrawal_ActsAsDerivedAM`, claims on `DerivedAM` in docs/proofs/AbstractDerivedAM/processDirectWithdrawal.md |
| `processDirectWithdrawal` of the whole exposure or more, below 2^255, leaves no exposure to the position and to its tokens, and gives the registry the full decrease of each token, for last exposures below 2^255 and a registry that answers a USD exposure of zero | proven | test/symbolic/asset-modules/DefaultUniswapV4AM/PositionAM.symbolic.t.sol:304 `prove_processDirectWithdrawal_OfTheWholeExposureLeavesNoExposure` |
| an amount of one deletes the stored liquidity, and nothing else changes it | proven | test/symbolic/asset-modules/UniswapV3AM/ConcentratedLiquidityAM.symbolic.t.sol:292 `prove_processDirectWithdrawal_DeletesTheLiquidityOnlyAtAmountOne` |
