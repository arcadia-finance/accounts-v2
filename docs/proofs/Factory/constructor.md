# Factory.constructor

Code: `src/Factory.sol` `constructor` (:74). Any owner.

| Claim | Status | Evidence |
|---|---|---|
| deploys for every owner, sets the owner and the ERC-721 name and symbol, and starts without guardian, version, base URI or account | proven | test/symbolic/Factory.symbolic.t.sol:346 `prove_constructor_SetsTheOwnerAndTheNames` |
