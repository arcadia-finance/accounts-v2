# Factory.changeGuardian

Code: `src/guardians/BaseGuardian.sol` `changeGuardian` (:76-78), on the Factory. Any owner, guardian, pause timestamp, pause flag and latest version, any caller.

| Claim | Status | Evidence |
|---|---|---|
| reverts with `UNAUTHORIZED` unless the owner calls; else writes only the guardian and emits `GuardianChanged` | proven | test/symbolic/Factory.symbolic.t.sol:1192 `prove_changeGuardian_WritesOnlyTheGuardianForTheOwner` |
