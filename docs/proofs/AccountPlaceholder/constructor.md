# AccountPlaceholder.constructor

Code: `src/accounts/AccountPlaceholder.sol` `constructor` (:95-103). Any factory, guard and version.

| Claim | Status | Evidence |
|---|---|---|
| deploys for every argument, stores the three as immutables, makes the deployer the owner, and has a cool-down of 300 seconds | proven | test/symbolic/accounts/AccountPlaceholder.symbolic.t.sol:32 `prove_constructor_SetsTheFactoryTheGuardAndTheVersion` |
| the getters `FACTORY`, `ACCOUNTS_GUARD` and `ACCOUNT_VERSION` return the arguments of the constructor, and `COOL_DOWN_PERIOD` returns 300 | proven | test/symbolic/accounts/AccountPlaceholder.symbolic.t.sol:32 `prove_constructor_SetsTheFactoryTheGuardAndTheVersion` |
