# AssetValuationLib._calculateLiquidationValue

Code: `src/libraries/AssetValuationLib.sol` `_calculateLiquidationValue` (:54-63). Any values and factors.

| Claim | Status | Evidence |
|---|---|---|
| for lists of 0 to 3 assets, it is the sum of `assetValue * liquidationFactor` over 10,000, rounded down | proven | test/symbolic/libraries/AssetValuationLib.symbolic.t.sol:63 `prove_calculateLiquidationValue_IsTheSumOfTheProductsOverTenThousandOrPanicsOnOverflow` |
| for lists of 0 to 3 assets, it reverts exactly when a product or a partial sum exceeds a word, with an arithmetic panic | proven | test/symbolic/libraries/AssetValuationLib.symbolic.t.sol:63 `prove_calculateLiquidationValue_IsTheSumOfTheProductsOverTenThousandOrPanicsOnOverflow` |
| for a list of any length, the same value, and a revert exactly when the sum of all products exceeds a word | proven | test/symbolic/lean/Proofs/AssetValuationLib.lean:54 `AssetValuationLib.calculate_IsTheSumOfTheProductsOverTenThousandOrReverts`, on the loop as read into `AssetValuationLib.loop`, which the forge proof runs up to length 3 |
