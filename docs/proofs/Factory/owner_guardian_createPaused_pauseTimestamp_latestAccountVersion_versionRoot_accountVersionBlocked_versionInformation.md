# Factory.owner_guardian_createPaused_pauseTimestamp_latestAccountVersion_versionRoot_accountVersionBlocked_versionInformation

Code: `src/Factory.sol`, `src/guardians/FactoryGuardian.sol`, `src/guardians/BaseGuardian.sol`, the public getters. Any state, any version without data.

| Claim | Status | Evidence |
|---|---|---|
| each returns its own stored value | proven | test/symbolic/Factory.symbolic.t.sol:566 `prove_owner_guardian_createPaused_pauseTimestamp_latestAccountVersion_versionRoot_ReadTheirWords` |
