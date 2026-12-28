# AccountV4.constructor

Code: `src/accounts/AccountV4.sol` `constructor` (:131-139). Any factory, guard and distributor.

| Claim | Status | Evidence |
|---|---|---|
| deploys for every argument, stores the three as immutables, makes the deployer the owner, and has version 4 and a cool-down of 300 seconds | proven | test/symbolic/accounts/AccountV4.symbolic.t.sol:205 `prove_constructor_SetsTheFactoryTheGuardAndTheDistributor` |
| the getters `FACTORY`, `ACCOUNTS_GUARD` and `MERKL_DISTRIBUTOR` return the arguments of the constructor, `ACCOUNT_VERSION` returns 4 and `COOL_DOWN_PERIOD` 300 | proven | test/symbolic/accounts/AccountV4.symbolic.t.sol:205 `prove_constructor_SetsTheFactoryTheGuardAndTheDistributor` |
