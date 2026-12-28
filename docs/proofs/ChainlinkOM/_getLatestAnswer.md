# ChainlinkOM._getLatestAnswer

Code: `src/oracle-modules/ChainlinkOM.sol` `_getLatestAnswer` (:116-134). Run through `isActive` and `getRate`. Any information of the oracle, block time and answer. The oracle is a mock at a fixed address whose first and fifth words fit a `uint80`.

| Claim | Status | Evidence |
|---|---|---|
| `success` is true exactly when the oracle answers with `roundId > 0`, an answer of zero or more and `block.timestamp - cutOffTime < updatedAt <= block.timestamp` | proven | test/symbolic/oracle-modules/ChainlinkOM.symbolic.t.sol:191 `prove_isActive_IsTrueForAPositiveRoundWithAFreshAnswer`, for a block time of at least `cutOffTime` |
| with success, `answer` is the answer of the oracle | proven | test/symbolic/oracle-modules/ChainlinkOM.symbolic.t.sol:219 `prove_getRate_IsTheAnswerTimesTheUnitCorrectionOfAnActiveOracle` |
| an oracle that reverts gives no success | proven | test/symbolic/oracle-modules/ChainlinkOM.symbolic.t.sol:191 `prove_isActive_IsTrueForAPositiveRoundWithAFreshAnswer` |
| it reverts for an id without an oracle and for an answer of fewer than five words | proven | test/symbolic/oracle-modules/ChainlinkOM.symbolic.t.sol:269 `prove_isActive_getRate_RevertForAnUnknownOracle`, test/symbolic/oracle-modules/ChainlinkOM.symbolic.t.sol:286 `prove_isActive_getRate_RevertForAnAnswerOfFewerThanFiveWords` |
