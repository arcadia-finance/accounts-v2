# StakedMetadex03AM.burn

Code: `src/asset-modules/abstracts/AbstractStakingAM.sol` `burn` (:402-404), `decreaseLiquidity` (:413-473). Any position, state of its asset and state of the module. The gauge, the emissions handler, the tokens and the registry are mocks: each call answers any word or reverts with any word, and any call that is not expected reverts. Fixed: the caller is one address without code, with any owner of the position. The minimum amount to redeem is 1e18 on the root chain.

| Claim | Status | Evidence |
|---|---|---|
| acts as `decreaseLiquidity` with the amount staked, and returns nothing: the same reverts, calls, words and events | proven | test/symbolic/asset-modules/StakedMetadex03AM/StakedMetadex03AMPositions.symbolic.t.sol:174 `prove_burn_ActsAsADecreaseOfTheWholeLiquidity`, claims in docs/proofs/StakedMetadex03AM/decreaseLiquidity.md |
