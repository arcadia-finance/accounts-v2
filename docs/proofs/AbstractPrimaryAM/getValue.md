# AbstractPrimaryAM.getValue

Code: `src/asset-modules/abstracts/AbstractPrimaryAM.sol` `getValue` (:123-137). Any creditor, asset, id, amount, stored words and answer of the registry. The proofs run on `PrimaryAMMock`, which adds no line to the function.

| Claim | Status | Evidence |
|---|---|---|
| the value is `assetAmount * rateInUsd / assetUnit`, rounded down, with the stored factors of the creditor | proven | test/symbolic/asset-modules/AbstractPrimaryAM.symbolic.t.sol:194 `prove_getValue_IsTheAmountTimesTheRateOverTheUnitWithTheFactorsOfTheCreditor` |
| it reverts exactly when `getRateInUsd` reverts (with its reason), when `assetUnit` is zero and when `assetAmount * rateInUsd` exceeds a word (both without data) | proven | test/symbolic/asset-modules/AbstractPrimaryAM.symbolic.t.sol:194 `prove_getValue_IsTheAmountTimesTheRateOverTheUnitWithTheFactorsOfTheCreditor` |
