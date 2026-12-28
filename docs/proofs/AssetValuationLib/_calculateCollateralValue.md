# AssetValuationLib._calculateCollateralValue

Code: `src/libraries/AssetValuationLib.sol` `_calculateCollateralValue` (:38-47). Any values and factors.

| Claim | Status | Evidence |
|---|---|---|
| for lists of 0 to 3 assets, it is the sum of `assetValue * collateralFactor` over 10,000, rounded down | proven | test/symbolic/libraries/AssetValuationLib.symbolic.t.sol:34 `prove_calculateCollateralValue_IsTheSumOfTheProductsOverTenThousandOrPanicsOnOverflow` |
| for lists of 0 to 3 assets, it reverts exactly when a product or a partial sum exceeds a word, with an arithmetic panic | proven | test/symbolic/libraries/AssetValuationLib.symbolic.t.sol:34 `prove_calculateCollateralValue_IsTheSumOfTheProductsOverTenThousandOrPanicsOnOverflow` |
| for a list of any length, the same value, and a revert exactly when the sum of all products exceeds a word | proven | test/symbolic/lean/Proofs/AssetValuationLib.lean:54 `AssetValuationLib.calculate_IsTheSumOfTheProductsOverTenThousandOrReverts`, on the loop as read into `AssetValuationLib.loop`, which the forge proof runs up to length 3 |
| for a list of any length whose factors meet `collateralFactor <= liquidationFactor <= 10,000`, collateral value <= liquidation value <= the sum of the values | proven | test/symbolic/lean/Proofs/AssetValuationLib.lean:83 `AssetValuationLib.calculate_CollateralIsAtMostLiquidationIsAtMostTotal` |
| for the same factors, the collateral value returns whenever the liquidation value does | proven | test/symbolic/lean/Proofs/AssetValuationLib.lean:101 `AssetValuationLib.calculate_CollateralReturnsWhenLiquidationDoes` |
