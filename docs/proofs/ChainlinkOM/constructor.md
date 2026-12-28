# ChainlinkOM.constructor

Code: `src/oracle-modules/ChainlinkOM.sol` `constructor` (:53-53); `src/oracle-modules/abstracts/AbstractOM.sol` `constructor` (:54-56). Any arguments and any stored words.

| Claim | Status | Evidence |
|---|---|---|
| the owner and `REGISTRY` are the arguments | proven | test/symbolic/oracle-modules/ChainlinkOM.symbolic.t.sol:86 `prove_constructor_SetsTheOwnerAndTheRegistry` |
| `assetPair`, `oracleToOracleId` and `oracleInformation` return each field from its own bits of its own word | proven | test/symbolic/oracle-modules/ChainlinkOM.symbolic.t.sol:96 `prove_assetPair_oracleToOracleId_oracleInformation_ReadTheirWords` |
