# Registry.batchProcessWithdrawal

Code: `src/registries/RegistryL1.sol` `batchProcessWithdrawal` (:430-456); `src/registries/RegistryL2.sol` `batchProcessWithdrawal` (:505-531). Any assets, ids and amounts, equal ones included, each asset with any type and an asset module or none. The asset modules are mocks that answer any words or revert. On `RegistryL2` the sequencer uptime oracle answers that the sequencer is down, and the function does not depend on it. `RegistryL1_Symbolic_Test` and `RegistryL2_Symbolic_Test` both run each proof of `Registry.symbolic.t.sol`.

| Claim | Status | Evidence |
|---|---|---|
| it reverts with `FunctionIsPaused` for every caller while withdrawals are paused | proven | test/symbolic/registries/Registry.symbolic.t.sol:852 `prove_batchProcessWithdrawal_RevertsWhenPaused`, for lists of one asset |
| it reverts with `OnlyAccount` for a caller for which the factory answers that it is no account | proven | test/symbolic/registries/Registry.symbolic.t.sol:872 `prove_batchProcessWithdrawal_RevertsForACallerThatIsNoAccount`, for lists of one asset |
| for lengths up to three, it reverts with `LengthMismatch` when the lengths of the lists differ | proven | test/symbolic/registries/Registry.symbolic.t.sol:889 `prove_batchProcessWithdrawal_RevertsWhenTheLengthsDiffer` |
| for up to three assets, with a creditor, while not paused, it calls `processDirectWithdrawal` of the module of each once, in order, with the creditor, asset, id and amount, and returns the stored types | proven | test/symbolic/registries/Registry.symbolic.t.sol:1021 `prove_batchProcessWithdrawal_WithACreditor_ProcessesEveryAssetAndReturnsItsType` |
| for up to three assets, with a creditor, while not paused, it reverts exactly at the first without an asset module or whose module reverts: no `maxRecursiveCalls` makes it revert | proven | test/symbolic/registries/Registry.symbolic.t.sol:1021 `prove_batchProcessWithdrawal_WithACreditor_ProcessesEveryAssetAndReturnsItsType` |
| for up to three assets, without a creditor, while not paused, it reverts with `UnknownAsset` exactly when one has type 0, returns the stored types and calls no asset module | proven | test/symbolic/registries/Registry.symbolic.t.sol:1075 `prove_batchProcessWithdrawal_WithoutACreditor_ReturnsTheTypeOfEveryKnownAsset` |
