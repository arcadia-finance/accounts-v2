# Emissions.resolve

Code: `src/asset-modules/Metadex03/libraries/Emissions.sol` `resolve` (:30-45), called through a harness. Any answers of the leaf voter and of the contracts behind it, each of which can revert with any word. The handler returns or reverts with 0 to 64 bytes, of which the first word is any word.

| Claim | Status | Evidence |
|---|---|---|
| for a handler that returns one address for `RECEIPT_TOKEN`, returns that address, false and the handler | proven | test/symbolic/asset-modules/Emissions/Emissions.symbolic.t.sol:60 `prove_resolve_AWordOfTheHandlerIsTheTokenOfALeafChain` |
| for a handler that reverts without data, returns the token of the minter of the root voter, true and the handler | proven | test/symbolic/asset-modules/Emissions/Emissions.symbolic.t.sol:110 `prove_resolve_AnEmptyRevertOfTheHandlerIsTheRootChainWithTheTokenOfItsMinter` |
| reverts with `HandlerNotValid` for a handler that returns no data or data of another size than one word, or that reverts with data, and without data for a word above the maximum address | proven | test/symbolic/asset-modules/Emissions/Emissions.symbolic.t.sol:60 `prove_resolve_AWordOfTheHandlerIsTheTokenOfALeafChain`, test/symbolic/asset-modules/Emissions/Emissions.symbolic.t.sol:94 `prove_resolve_AnEmptyAnswerOfTheHandlerIsNotValid` |
| else reverts only with the reason of the first contract that reverts, in the order leaf voter, orchestrator, adapter, root message orchestrator, voter, minter | proven | test/symbolic/asset-modules/Emissions/Emissions.symbolic.t.sol:110 `prove_resolve_AnEmptyRevertOfTheHandlerIsTheRootChainWithTheTokenOfItsMinter`, test/symbolic/asset-modules/Emissions/Emissions.symbolic.t.sol:60 `prove_resolve_AWordOfTheHandlerIsTheTokenOfALeafChain` |
