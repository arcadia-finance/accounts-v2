# UniswapV4HooksRegistry inherited functions

Code: `src/asset-modules/abstracts/AbstractAM.sol` `inAssetModule` (:35), `lib/solmate/src/auth/Owned.sol` `transferOwnership` (:39-43). Any caller, owner, asset and stored word.

| Claim | Status | Evidence |
|---|---|---|
| `transferOwnership` reverts with `UNAUTHORIZED` unless the owner calls. Else it writes the owner, emits `OwnershipTransferred` and changes nothing else | proven | test/symbolic/asset-modules/ERC20PrimaryAM/AssetModule.symbolic.t.sol:52 `prove_transferOwnership_OnlyTheOwnerPassesTheOwnership` |
| `inAssetModule` returns the flag in the first byte of the word of the asset | proven | test/symbolic/asset-modules/ERC20PrimaryAM/AssetModule.symbolic.t.sol:87 `prove_inAssetModule_ReadsTheFlagOfTheAsset` |
