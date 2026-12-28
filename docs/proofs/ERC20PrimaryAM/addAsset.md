# ERC20PrimaryAM.addAsset

Code: `src/asset-modules/ERC20-Primaries/ERC20PrimaryAM.sol` `addAsset` (:47-63). Any caller, owner, sequence and stored words, for an asset without a stored sequence. The asset has one fixed address, since it is called. The asset and the registry are mocks that give any decimals, any answer to the sequence check and any revert.

| Claim | Status | Evidence |
|---|---|---|
| reverts at its first failing check: `UNAUTHORIZED` unless the owner calls, a revert of the sequence check, `BadOracleSequence` for a failed check, a revert of `addAsset` of the registry, a revert of `decimals` | proven | test/symbolic/asset-modules/ERC20PrimaryAM/ERC20PrimaryAM.symbolic.t.sol:51 `prove_addAsset_RevertsAtItsFirstFailingCheckAndElseStoresTheAsset`, on a token of 18 decimals |
| adds the asset to the registry, sets its flag and its sequence, and changes nothing else | proven | test/symbolic/asset-modules/ERC20PrimaryAM/ERC20PrimaryAM.symbolic.t.sol:51 `prove_addAsset_RevertsAtItsFirstFailingCheckAndElseStoresTheAsset`, on a token of 18 decimals |
| stores ten to the power of the decimals as the unit, up to 18 decimals | proven | test/symbolic/asset-modules/ERC20PrimaryAM/ERC20PrimaryAM.symbolic.t.sol:88 `prove_addAsset_StoresTheUnitOfUpToEighteenDecimals` |
| reverts with `Max18Decimals` for 19 to 77 decimals, and with an arithmetic panic above | proven | test/symbolic/asset-modules/ERC20PrimaryAM/ERC20PrimaryAM.symbolic.t.sol:107 `prove_addAsset_RevertsForMoreThanEighteenDecimals` |
