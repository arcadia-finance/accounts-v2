# AccountV5.constructor

Code: `src/accounts/AccountV5.sol` `constructor` (:174-182). Any factory, guard and distributor.

| Claim | Status | Evidence |
|---|---|---|
| deploys for every argument, stores the three as immutables, makes the deployer the owner, and has version 5 | proven | test/symbolic/accounts/AccountV5.symbolic.t.sol:175 `prove_constructor_SetsTheFactoryTheGuardAndTheDistributor` |
| the getters `FACTORY`, `ACCOUNTS_GUARD` and `MERKL_DISTRIBUTOR` return the arguments of the constructor, `ACCOUNT_VERSION` returns 5 and `ASSET_LIMIT` 15 | proven | test/symbolic/accounts/AccountV5.symbolic.t.sol:175 `prove_constructor_SetsTheFactoryTheGuardAndTheDistributor` |
