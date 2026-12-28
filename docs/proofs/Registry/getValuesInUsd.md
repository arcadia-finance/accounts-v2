# Registry.getValuesInUsd

Code: `src/registries/RegistryL1.sol` `getValuesInUsd` (:594-618); `src/registries/RegistryL2.sol` `getValuesInUsd` (:671-695). Any assets, ids and amounts, in lists of equal length, equal ones included, each asset with any type and an asset module or none. The asset modules are mocks that answer any words or revert. Any `minUsdValue`. `RegistryL1_Symbolic_Test` and `RegistryL2_Symbolic_Test` both run each proof of `Registry.symbolic.t.sol`.

| Claim | Status | Evidence |
|---|---|---|
| for up to three assets, it reverts exactly at the first without an asset module or whose module reverts, on `RegistryL2` with the sequencer up | proven | test/symbolic/registries/Registry.symbolic.t.sol:1254 `prove_getValuesInUsd_ReturnsTheValuesOfTheAssetModulesMinusMinUsdValueDownToZero` |
| for up to three assets, it else returns the value and the factors `getValue` of the module of each returns, in order, with `minUsdValue` of the creditor subtracted from each value, down to zero | proven | test/symbolic/registries/Registry.symbolic.t.sol:1254 `prove_getValuesInUsd_ReturnsTheValuesOfTheAssetModulesMinusMinUsdValueDownToZero` |
| on `RegistryL2`, it reverts with `SequencerDown` while the sequencer is down or up for less than `gracePeriod` of the creditor | proven | test/symbolic/registries/RegistryL2.symbolic.t.sol:257 `prove_getValuesInUsd_getValuesInNumeraire_getTotalValue_getCollateralValue_getLiquidationValue_RevertWhileTheSequencerIsDown`, on a list of one asset with an asset module that answers |
| on `RegistryL2`, it panics for an answer other than 1 with `startedAt` after the block time | proven | test/symbolic/registries/RegistryL2.symbolic.t.sol:291 `prove_getValuesInUsd_getValuesInNumeraire_getTotalValue_getCollateralValue_getLiquidationValue_PanicForAStartInTheFuture`, on a list of one asset with an asset module that answers |
