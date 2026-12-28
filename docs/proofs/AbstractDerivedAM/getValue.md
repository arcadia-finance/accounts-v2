# AbstractDerivedAM.getValue

Code: `src/asset-modules/abstracts/AbstractDerivedAM.sol` `getValue` (:188-209). Any creditor, asset, id and an amount other than zero (`vm.assume(amount != 0)`: the mock keeps the amount of zero for the exposures). No module in src has more than three underlying assets. The registry does not revert. The proofs run on `DerivedAMHarness`, where a mock answers any words for the functions without a body here (`_getUnderlyingAssets`, `_getUnderlyingAssetsAmounts`, `_calculateValueAndRiskFactors`).

| Claim | Status | Evidence |
|---|---|---|
| for up to three underlying assets, it returns `_calculateValueAndRiskFactors` of the underlying amounts of the asset and of their rates | proven | test/symbolic/asset-modules/AbstractDerivedAM.symbolic.t.sol:384 `prove_getValue_PricesTheUnderlyingAmountsAtTheRatesOfTheModuleOrElseOfTheRegistry` |
| for up to three underlying assets, the rates are those of `_getUnderlyingAssetsAmounts` when it returns any, else those of `_getRateUnderlyingAssetsToUsd` | proven | test/symbolic/asset-modules/AbstractDerivedAM.symbolic.t.sol:384 `prove_getValue_PricesTheUnderlyingAmountsAtTheRatesOfTheModuleOrElseOfTheRegistry` |
