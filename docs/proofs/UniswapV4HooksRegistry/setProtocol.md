# UniswapV4HooksRegistry.setProtocol

Code: `src/asset-modules/UniswapV4/UniswapV4HooksRegistry.sol` `setProtocol` (:120-126). Any caller, owner and other stored word. The registry is a mock that returns or reverts with any words.

| Claim | Status | Evidence |
|---|---|---|
| reverts with `UNAUTHORIZED` unless the owner calls, and else with the reason of the registry | proven | test/symbolic/asset-modules/UniswapV4HooksRegistry/UniswapV4HooksRegistry.symbolic.t.sol:284 `prove_setProtocol_RevertsAtItsFirstFailingCheckAndElseAddsThePositionManager` |
| else sets the flag of the position manager, adds it to the registry with asset type 2 and changes nothing else | proven | test/symbolic/asset-modules/UniswapV4HooksRegistry/UniswapV4HooksRegistry.symbolic.t.sol:284 `prove_setProtocol_RevertsAtItsFirstFailingCheckAndElseAddsThePositionManager` |
