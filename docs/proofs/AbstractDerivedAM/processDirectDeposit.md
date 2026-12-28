# AbstractDerivedAM.processDirectDeposit

Code: `src/asset-modules/abstracts/AbstractDerivedAM.sol` `processDirectDeposit` (:239-257). Any caller, creditor, asset, id, amount and stored words. `_processDeposit` and `_processWithdrawal` answer any words or revert in these proofs, through an override of the harness. Their own claims are in [_processDeposit.md](_processDeposit.md) and [_processWithdrawal.md](_processWithdrawal.md).

| Claim | Status | Evidence |
|---|---|---|
| it reverts with `OnlyRegistry`, then as `_getAndUpdateExposureAsset` for `int256(amount)`, then as `_processDeposit`, and for no other reason | proven | test/symbolic/asset-modules/AbstractDerivedAM.symbolic.t.sol:514 `prove_processDirectDeposit_ProcessesTheExposurePlusTheAmountAndCountsOneMoreCall` |
| for every amount below 2^255, it else stores `lastExposureAsset + amount`, calls `_processDeposit` with it and returns its calls plus one modulo 2^256 | proven | test/symbolic/asset-modules/AbstractDerivedAM.symbolic.t.sol:514 `prove_processDirectDeposit_ProcessesTheExposurePlusTheAmountAndCountsOneMoreCall` |
