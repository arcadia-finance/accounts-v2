# Factory.createAccount

Code: `src/Factory.sol` `createAccount` (:92-119). Any owner, guardian, pause timestamp, pause flag and latest version, any caller. Any salt, version, creditor, registry and blocked flag. The implementation is a mock whose `initialize` reverts with any word or succeeds. Fixed: at most two accounts exist.

| Claim | Status | Evidence |
|---|---|---|
| with a version set, reverts at its first failing check: `FunctionIsPaused`, `InvalidAccountVersion` above the latest version, `AccountVersionBlocked`, `INVALID_RECIPIENT` for the zero caller, else the revert of `initialize` | proven | test/symbolic/Factory.symbolic.t.sol:367 `prove_createAccount_RevertsAtItsFirstFailingCheckAndAddsTheAccount` |
| else it deploys a proxy of the version (the latest for version zero), initialises it once with the caller, the registry of the version and the creditor, gives it the next id in `allAccounts` and `accountIndex`, mints that id to the caller, writes nothing else, and emits `Transfer` and `AccountUpgraded` | proven | test/symbolic/Factory.symbolic.t.sol:367 `prove_createAccount_RevertsAtItsFirstFailingCheckAndAddsTheAccount` |
| deploys at the address `getAccountAddress` returns for the origin of the transaction, not for the caller | proven | test/symbolic/Factory.symbolic.t.sol:452 `prove_createAccount_DeploysAtTheAddressOfGetAccountAddress`, two versions |
| reverts with `ProxyCreationFailed` for a salt the same origin used for the same implementation, whoever calls | proven | test/symbolic/Factory.symbolic.t.sol:480 `prove_createAccount_RevertsForASaltThatIsUsed` |
| without any version, version zero adds an account whose implementation is the zero address | proven | test/symbolic/Factory.symbolic.t.sol:499 `prove_createAccount_WithoutAnyVersionAddsAnAccountWithoutImplementation` |
