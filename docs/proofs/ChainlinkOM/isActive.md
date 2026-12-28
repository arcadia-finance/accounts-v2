# ChainlinkOM.isActive

Code: `src/oracle-modules/ChainlinkOM.sol` `isActive` (:96-98). Any id, information of the oracle, block time and answer. The oracle is a mock at a fixed address whose first and fifth words fit a `uint80`.

| Claim | Status | Evidence |
|---|---|---|
| it returns `success` of [_getLatestAnswer](_getLatestAnswer.md) | proven | test/symbolic/oracle-modules/ChainlinkOM.symbolic.t.sol:191 `prove_isActive_IsTrueForAPositiveRoundWithAFreshAnswer` |
| it reverts exactly when `_getLatestAnswer` does: a panic for a valid round and answer at a block time below `cutOffTime`, and a revert for an id without an oracle or an answer of fewer than five words | proven | test/symbolic/oracle-modules/ChainlinkOM.symbolic.t.sol:191 `prove_isActive_IsTrueForAPositiveRoundWithAFreshAnswer`, test/symbolic/oracle-modules/ChainlinkOM.symbolic.t.sol:269 `prove_isActive_getRate_RevertForAnUnknownOracle`, test/symbolic/oracle-modules/ChainlinkOM.symbolic.t.sol:286 `prove_isActive_getRate_RevertForAnAnswerOfFewerThanFiveWords` |
