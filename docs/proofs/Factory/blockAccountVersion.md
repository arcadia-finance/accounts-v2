# Factory.blockAccountVersion

Code: `src/Factory.sol` `blockAccountVersion` (:324-331). Any owner, guardian, pause timestamp, pause flag and latest version, any caller. Any version and flag.

| Claim | Status | Evidence |
|---|---|---|
| reverts with `UNAUTHORIZED` unless the owner calls and with `InvalidAccountVersion` for zero and above the latest version; else sets only the flag of the version and emits `AccountVersionBlocked`. No function clears a flag | proven | test/symbolic/Factory.symbolic.t.sol:751 `prove_blockAccountVersion_BlocksAnExistingVersionForTheOwner` |
