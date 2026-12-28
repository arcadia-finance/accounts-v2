# AbstractAM.constructor

Code: `src/asset-modules/abstracts/AbstractAM.sol` `constructor` (:70-73), `onlyRegistry` (:52-55). Any owner, registry and asset type. The proofs run on `AssetModuleMock`, which adds no line to these functions. `isAllowed`, `getValue`, `getRiskFactors` and the four `process` functions of the contract have no body.

| Claim | Status | Evidence |
|---|---|---|
| the owner, `REGISTRY` and `ASSET_TYPE` are the arguments | proven | test/symbolic/asset-modules/AbstractAM.symbolic.t.sol:38 `prove_constructor_SetsTheOwnerTheRegistryAndTheAssetType` |
| `inAssetModule` is true exactly when the lowest byte of the slot of the asset is not zero | proven | test/symbolic/asset-modules/AbstractAM.symbolic.t.sol:53 `prove_inAssetModule_ReadsItsFlag` |
| `onlyRegistry` passes for `REGISTRY` only and reverts with `OnlyRegistry` for every other caller | proven | test/symbolic/asset-modules/AbstractPrimaryAM.symbolic.t.sol:379 `prove_processDirectWithdrawal_NeverRevertsAndSubtractsTheAmountDownToZero`, and the proofs of every other function that carries it |
