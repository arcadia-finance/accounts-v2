# StakedMetadex03CLAM.initialize

Code: `src/asset-modules/Slipstream/StakedSlipstreamAM.sol` `initialize` (:159-166). Any caller and owner. The registry is a mock: `isAllowed` of the reward token returns any flag, `addAsset` returns or reverts with any two words.

| Claim | Status | Evidence |
|---|---|---|
| it reverts with `UNAUTHORIZED` unless the owner calls, with `RewardTokenNotAllowed` for a reward token the registry does not allow, and with the reason of the registry when `addAsset` reverts | proven | test/symbolic/asset-modules/WrappedMetadex03AM/PositionValue.symbolic.t.sol:94 `prove_initialize_AddsTheAssetModuleAsItsOwnAssetForTheOwner`, test/symbolic/asset-modules/StakedMetadex03CLAM/StakedMetadex03CLAM_Value.symbolic.t.sol:179 `prove_initialize_RevertsForARewardTokenThatIsNotAllowed` |
| else it sets `inAssetModule` of the asset module and calls `addAsset(2, address(this))` of the registry once | proven | test/symbolic/asset-modules/WrappedMetadex03AM/PositionValue.symbolic.t.sol:94 `prove_initialize_AddsTheAssetModuleAsItsOwnAssetForTheOwner` |
