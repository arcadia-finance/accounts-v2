# Metadex03CLAM.constructor

Code: `src/asset-modules/Metadex03/Metadex03CLAM.sol` `constructor` (:25-27), `src/asset-modules/Slipstream/SlipstreamAM.sol` `constructor` (:69-72). Any owner and registry. The position manager has one fixed address, since it is called, and returns any factory or reverts with any word.

| Claim | Status | Evidence |
|---|---|---|
| sets the `owner`, `REGISTRY` and `ASSET_TYPE` 2, the position manager and the factory that the position manager returns | proven | test/symbolic/asset-modules/Metadex03CLAM/Metadex03CLAM.symbolic.t.sol:78 `prove_constructor_SetsTheOwnerTheRegistryThePositionManagerAndItsFactory` |
| reverts only when the position manager reverts | proven | test/symbolic/asset-modules/Metadex03CLAM/Metadex03CLAM.symbolic.t.sol:78 `prove_constructor_SetsTheOwnerTheRegistryThePositionManagerAndItsFactory` |
