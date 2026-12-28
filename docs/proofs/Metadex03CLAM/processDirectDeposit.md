# Metadex03CLAM.processDirectDeposit

Code: `src/asset-modules/Slipstream/SlipstreamAM.sol` `processDirectDeposit` (:496-507). Any caller, creditor, asset, id, amounts and stored words. In the proofs on the exposures `_processDeposit` and `_processWithdrawal` answer any words or revert, through an override of the harness, in the module and in `DerivedAM` alike.

| Claim | Status | Evidence |
|---|---|---|
| at an amount of one it reverts first with `InvalidId` for an id above the maximum uint96, then with the reason of the position manager, then with `ZeroLiquidity` for a position without liquidity, before the caller is checked | proven | test/symbolic/asset-modules/DefaultUniswapV4AM/PositionAM.symbolic.t.sol:194 `prove_processDirectDeposit_AddsALivePositionAtAmountOneAndActsAsDerivedAM` |
| at an amount of one it else stores the keys of both tokens of the position, and it stores no key at any other amount or when it reverts | proven | test/symbolic/asset-modules/DefaultUniswapV4AM/PositionAM.symbolic.t.sol:194 `prove_processDirectDeposit_AddsALivePositionAtAmountOneAndActsAsDerivedAM` |
| it else returns, reverts and stores what `DerivedAM` does | proven | test/symbolic/asset-modules/DefaultUniswapV4AM/PositionAM.symbolic.t.sol:194 `prove_processDirectDeposit_AddsALivePositionAtAmountOneAndActsAsDerivedAM`, claims on `DerivedAM` in docs/proofs/AbstractDerivedAM/processDirectDeposit.md |
| an amount of one stores the liquidity of the position, and nothing else changes the stored liquidity | proven | test/symbolic/asset-modules/UniswapV3AM/ConcentratedLiquidityAM.symbolic.t.sol:248 `prove_processDirectDeposit_StoresTheLiquidityOnlyAtAmountOne` |
