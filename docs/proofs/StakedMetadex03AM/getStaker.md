# StakedMetadex03AM.getStaker

Code: `src/asset-modules/Metadex03/StakedMetadex03AM.sol` `getStaker` (:275-277). Any id, also of a position that is not minted.

| Claim | Status | Evidence |
|---|---|---|
| is the CREATE2 address of the minimal proxy of `STAKER` with the id as salt, deployed by the module | proven | test/symbolic/asset-modules/StakedMetadex03AM/StakedMetadex03AMPositions.symbolic.t.sol:396 `prove_getStaker_IsTheCreate2AddressOfTheStakerOfThePosition` |
| a mint deploys the staker of its position at that address | proven | test/symbolic/asset-modules/StakedMetadex03AM/StakedMetadex03AMPositions.symbolic.t.sol:363 `prove_mint_ToAnAddressWithoutCode_RevertsAtItsFirstFailingCheckAndStakesTheAmount` |
