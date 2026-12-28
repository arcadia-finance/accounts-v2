# ChainlinkOM.addOracle

Code: `src/oracle-modules/ChainlinkOM.sol` `addOracle` (:66-85). Any caller, owner, pair, `cutOffTime`, `uint8` decimals and id of the registry, a mock that answers. The oracle is a mock at a fixed address that answers its decimals.

| Claim | Status | Evidence |
|---|---|---|
| it reverts for a caller that is not the owner, with `OracleAlreadyAdded` and with `Max18Decimals` for more than 18 decimals, in this order | proven | test/symbolic/oracle-modules/ChainlinkOM.symbolic.t.sol:119 `prove_addOracle_RevertsForAStrangerAnAddedOracleOrMoreThan18Decimals` |
| for the owner, a new oracle of at most 18 decimals passes: it returns the id the registry gives and stores the oracle, its pair, `cutOffTime` and a unit correction of 10^(18 - decimals) under it | proven | test/symbolic/oracle-modules/ChainlinkOM.symbolic.t.sol:146 `prove_addOracle_StoresANewOracleWithTheUnitCorrectionTo18Decimals` |
| no other slot changes (`otherSlot` is any slot but the four that are written and slot 0, which holds the owner) | proven | test/symbolic/oracle-modules/ChainlinkOM.symbolic.t.sol:146 `prove_addOracle_StoresANewOracleWithTheUnitCorrectionTo18Decimals` |
