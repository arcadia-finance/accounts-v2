# Metadex03CLAM.setProtocol

Code: `src/asset-modules/Slipstream/SlipstreamAM.sol` `setProtocol` (:82-88). Any caller, owner and other stored word. The registry is a mock that returns or reverts with any words.

| Claim | Status | Evidence |
|---|---|---|
| reverts with `UNAUTHORIZED` unless the owner calls, and else with the reason of the registry | proven | test/symbolic/asset-modules/UniswapV3AM/ConcentratedLiquidityAM.symbolic.t.sol:212 `prove_setProtocol_RevertsAtItsFirstFailingCheckAndElseAddsThePositionManager` |
| else sets the flag of the position manager, adds it to the registry with asset type 2 and changes nothing else | proven | test/symbolic/asset-modules/UniswapV3AM/ConcentratedLiquidityAM.symbolic.t.sol:212 `prove_setProtocol_RevertsAtItsFirstFailingCheckAndElseAddsThePositionManager` |
