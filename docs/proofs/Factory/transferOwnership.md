# Factory.transferOwnership

Code: `lib/solmate/src/auth/Owned.sol` `transferOwnership`, on the Factory. Any owner, guardian, pause timestamp, pause flag and latest version, any caller.

| Claim | Status | Evidence |
|---|---|---|
| reverts with `UNAUTHORIZED` unless the owner calls; else writes only the owner and emits `OwnershipTransferred` | proven | test/symbolic/Factory.symbolic.t.sol:1293 `prove_transferOwnership_WritesOnlyTheOwnerForTheOwner` |
