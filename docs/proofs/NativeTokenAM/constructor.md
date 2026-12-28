# NativeTokenAM.constructor

Code: `src/asset-modules/native-token/NativeTokenAM.sol` `constructor` (:41-45). Any owner, registry and decimals.

| Claim | Status | Evidence |
|---|---|---|
| reverts with `Max18Decimals` above 18 decimals | proven | test/symbolic/asset-modules/NativeTokenAM/NativeTokenAM.symbolic.t.sol:32 `prove_constructor_SetsTheUnitOfAtMostEighteenDecimals` |
| else sets the `owner`, `REGISTRY`, `ASSET_TYPE` 4 and `ASSET_UNIT` as ten to the power of the decimals | proven | test/symbolic/asset-modules/NativeTokenAM/NativeTokenAM.symbolic.t.sol:32 `prove_constructor_SetsTheUnitOfAtMostEighteenDecimals` |
