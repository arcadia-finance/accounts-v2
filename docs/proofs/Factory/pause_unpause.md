# Factory.pause_unpause

Code: `src/guardians/FactoryGuardian.sol` `pause` (:66-68), `unpause` (:77-79, :85-87), on the Factory. Any owner, guardian, pause timestamp, pause flag and latest version, any caller.

| Claim | Status | Evidence |
|---|---|---|
| `pause` reverts with `OnlyGuardian` unless the guardian calls; else sets only the pause flag, also when it is set, and emits it | proven | test/symbolic/Factory.symbolic.t.sol:1223 `prove_pause_PausesTheCreationForTheGuardian` |
| `unpause` with an argument reverts with `UNAUTHORIZED` unless the owner calls; else it clears the flag for a false argument, never sets it, writes nothing else and emits it | proven | test/symbolic/Factory.symbolic.t.sol:1250 `prove_unpause_OnlyClearsThePauseFlagForTheOwner` |
| `unpause` without an argument reverts with `FunctionNotImplemented` for every caller | proven | test/symbolic/Factory.symbolic.t.sol:1280 `prove_unpause_WithoutArgumentAlwaysReverts` |
