# WrappedMetadex03AM.initialize

Code: `src/asset-modules/Aerodrome-Finance/WrappedAerodromeAM.sol` `initialize` (:127-132). Any caller and owner. The registry is a mock that returns or reverts with any two words.

| Claim | Status | Evidence |
|---|---|---|
| it reverts with `UNAUTHORIZED` unless the owner calls, and with the reason of the registry when `addAsset` reverts | proven | test/symbolic/asset-modules/WrappedMetadex03AM/PositionValue.symbolic.t.sol:94 `prove_initialize_AddsTheAssetModuleAsItsOwnAssetForTheOwner` |
| else it sets `inAssetModule` of the asset module and calls `addAsset(2, address(this))` of the registry once | proven | test/symbolic/asset-modules/WrappedMetadex03AM/PositionValue.symbolic.t.sol:94 `prove_initialize_AddsTheAssetModuleAsItsOwnAssetForTheOwner` |
