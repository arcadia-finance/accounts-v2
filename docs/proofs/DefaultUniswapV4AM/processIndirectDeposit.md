# DefaultUniswapV4AM.processIndirectDeposit

Code: `src/asset-modules/UniswapV4/DefaultUniswapV4AM.sol` `processIndirectDeposit` (:465-481). Any caller, creditor, asset, id, amounts and stored words. The hash that gives the slot of the pool state is at most 2^256 - 7, so no offset from it overflows. In the proofs on the exposures `_processDeposit` and `_processWithdrawal` answer any words or revert, through an override of the harness, in the module and in `DerivedAM` alike.

| Claim | Status | Evidence |
|---|---|---|
| it reverts with `InvalidAmount` for a delta other than zero or one | proven | test/symbolic/asset-modules/DefaultUniswapV4AM/PositionAM.symbolic.t.sol:245 `prove_processIndirectDeposit_RevertsForADeltaOtherThanZeroOrOne` |
| at a delta of one it reverts first with `InvalidId` for an id above the maximum uint96, then with the reason of the position manager, then with `ZeroLiquidity` for a position without liquidity, before the caller is checked | proven | test/symbolic/asset-modules/DefaultUniswapV4AM/PositionAM.symbolic.t.sol:214 `prove_processIndirectDeposit_AddsALivePositionAtDeltaOneAndActsAsDerivedAM` |
| at a delta of one it else stores the keys of both tokens of the position, and it stores no key at any other delta or when it reverts | proven | test/symbolic/asset-modules/DefaultUniswapV4AM/PositionAM.symbolic.t.sol:214 `prove_processIndirectDeposit_AddsALivePositionAtDeltaOneAndActsAsDerivedAM` |
| it else returns, reverts and stores what `DerivedAM` does | proven | test/symbolic/asset-modules/DefaultUniswapV4AM/PositionAM.symbolic.t.sol:214 `prove_processIndirectDeposit_AddsALivePositionAtDeltaOneAndActsAsDerivedAM`, claims on `DerivedAM` in docs/proofs/AbstractDerivedAM/processIndirectDeposit.md |
