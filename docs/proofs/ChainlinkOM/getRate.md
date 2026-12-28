# ChainlinkOM.getRate

Code: `src/oracle-modules/ChainlinkOM.sol` `getRate` (:146-162). Any id, information of the oracle, block time and answer. The oracle is a mock at a fixed address whose first and fifth words fit a `uint80`.

| Claim | Status | Evidence |
|---|---|---|
| at a block time of `cutOffTime` or later, or without a valid round and answer, it reverts with `InactiveOracle` exactly when `_getLatestAnswer` gives no success | proven | test/symbolic/oracle-modules/ChainlinkOM.symbolic.t.sol:219 `prove_getRate_IsTheAnswerTimesTheUnitCorrectionOfAnActiveOracle` |
| else it returns `answer * unitCorrection` modulo 2^256, the exact product for every answer up to `type(uint256).max / 10^18` | proven | test/symbolic/oracle-modules/ChainlinkOM.symbolic.t.sol:219 `prove_getRate_IsTheAnswerTimesTheUnitCorrectionOfAnActiveOracle` |
| it panics for a valid round and answer at a block time below `cutOffTime`, and reverts for an id without an oracle or an answer of fewer than five words | proven | test/symbolic/oracle-modules/ChainlinkOM.symbolic.t.sol:250 `prove_getRate_PanicsAtATimeBeforeTheCutOffTime`, test/symbolic/oracle-modules/ChainlinkOM.symbolic.t.sol:269 `prove_isActive_getRate_RevertForAnUnknownOracle`, test/symbolic/oracle-modules/ChainlinkOM.symbolic.t.sol:286 `prove_isActive_getRate_RevertForAnAnswerOfFewerThanFiveWords` |
