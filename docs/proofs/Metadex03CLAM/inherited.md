# Metadex03CLAM inherited functions

Code: `src/asset-modules/abstracts/AbstractDerivedAM.sol` `setRiskParameters` (:164-172), `riskParams` (:29), `lastExposuresAsset` (:31), `lastExposureAssetToUnderlyingAsset` (:33-34), `src/asset-modules/abstracts/AbstractAM.sol` `inAssetModule` (:35), `lib/solmate/src/auth/Owned.sol` `transferOwnership` (:39-43). Any caller, owner, creditor, asset, id and arguments, and any stored words. In the proofs on the exposures `_processDeposit` and `_processWithdrawal` answer any words or revert, through an override of the harness, in the module and in `DerivedAM` alike.

| Claim | Status | Evidence |
|---|---|---|
| `setRiskParameters` returns, reverts and stores what `DerivedAM` does | proven | test/symbolic/asset-modules/DefaultUniswapV4AM/DerivedAM.symbolic.t.sol:172 `prove_setRiskParameters_ActsAsDerivedAM`, claims on `DerivedAM` in docs/proofs/AbstractDerivedAM/setRiskParameters.md |
| `riskParams` and `lastExposuresAsset` return what `DerivedAM` returns for the same words | proven | test/symbolic/asset-modules/DefaultUniswapV4AM/DerivedAM.symbolic.t.sol:142 `prove_riskParams_lastExposuresAsset_ActAsDerivedAM` |
| `lastExposureAssetToUnderlyingAsset` returns the word of its creditor, asset key and index | proven | test/symbolic/asset-modules/DefaultUniswapV4AM/DerivedAM.symbolic.t.sol:156 `prove_lastExposureAssetToUnderlyingAsset_ReadsTheWordOfTheIndex` |
| `transferOwnership` reverts with `UNAUTHORIZED` unless the owner calls. Else it writes the owner, emits `OwnershipTransferred` and changes nothing else | proven | test/symbolic/asset-modules/ERC20PrimaryAM/AssetModule.symbolic.t.sol:52 `prove_transferOwnership_OnlyTheOwnerPassesTheOwnership` |
| `inAssetModule` returns the flag in the first byte of the word of the asset | proven | test/symbolic/asset-modules/ERC20PrimaryAM/AssetModule.symbolic.t.sol:87 `prove_inAssetModule_ReadsTheFlagOfTheAsset` |
