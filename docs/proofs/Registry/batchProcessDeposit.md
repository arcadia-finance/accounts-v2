# Registry.batchProcessDeposit

Code: `src/registries/RegistryL1.sol` `batchProcessDeposit` (:386-414); `src/registries/RegistryL2.sol` `batchProcessDeposit` (:461-489). Any assets, ids and amounts, equal ones included, each asset with any type and an asset module or none. The asset modules are mocks that answer any words or revert. On `RegistryL2` the sequencer uptime oracle answers that the sequencer is down, and the function does not depend on it. `RegistryL1_Symbolic_Test` and `RegistryL2_Symbolic_Test` both run each proof of `Registry.symbolic.t.sol`.

| Claim | Status | Evidence |
|---|---|---|
| it reverts with `FunctionIsPaused` for every caller while deposits are paused | proven | test/symbolic/registries/Registry.symbolic.t.sol:792 `prove_batchProcessDeposit_RevertsWhenPaused`, for lists of one asset |
| it reverts with `OnlyAccount` for a caller for which the factory answers that it is no account | proven | test/symbolic/registries/Registry.symbolic.t.sol:812 `prove_batchProcessDeposit_RevertsForACallerThatIsNoAccount`, for lists of one asset |
| for lengths up to three, it reverts with `LengthMismatch` when the lengths of the lists differ | proven | test/symbolic/registries/Registry.symbolic.t.sol:829 `prove_batchProcessDeposit_RevertsWhenTheLengthsDiffer` |
| for up to three assets, with a creditor, while not paused, it calls `processDirectDeposit` of the module of each once, in order, with the creditor, asset, id and amount | proven | test/symbolic/registries/Registry.symbolic.t.sol:914 `prove_batchProcessDeposit_WithACreditor_ProcessesEveryAssetWithinMaxRecursiveCalls` |
| for up to three assets, with a creditor, while not paused, it reverts exactly at the first without an asset module, whose module reverts, or whose module returns more than `maxRecursiveCalls` (with `MaxRecursiveCallsReached`) | proven | test/symbolic/registries/Registry.symbolic.t.sol:914 `prove_batchProcessDeposit_WithACreditor_ProcessesEveryAssetWithinMaxRecursiveCalls` |
| for up to three assets, without a creditor, while not paused, it reverts exactly at the first without an asset module, whose module reverts, or that is not allowed (with `AssetNotAllowed`) | proven | test/symbolic/registries/Registry.symbolic.t.sol:974 `prove_batchProcessDeposit_WithoutACreditor_PassesWhenEveryAssetIsAllowed`, for modules that answer `isAllowed` with a boolean |
