# AbstractPrimaryAM.constructor

Code: `src/asset-modules/abstracts/AbstractPrimaryAM.sol` `constructor` (:80-80). Any arguments and any stored words. The proofs run on `PrimaryAMMock`, which adds no line to the function.

| Claim | Status | Evidence |
|---|---|---|
| the owner, `REGISTRY` and `ASSET_TYPE` are the arguments | proven | test/symbolic/asset-modules/AbstractPrimaryAM.symbolic.t.sol:89 `prove_constructor_SetsTheOwnerTheRegistryAndTheAssetType` |
| `riskParams` and `assetToInformation` return each field from its own bits of its own word: `lastExposureAsset`, `maxExposure`, `collateralFactor` and `liquidationFactor` of one word, `assetUnit` and `oracleSequence` of two | proven | test/symbolic/asset-modules/AbstractPrimaryAM.symbolic.t.sol:104 `prove_riskParams_assetToInformation_ReadThePackedWords` |
