# Factory.setNewAccountInfo

Code: `src/Factory.sol` `setNewAccountInfo` (:291-314). Any owner, guardian, pause timestamp, pause flag and latest version, any caller. The registry and the implementation are mocks that revert with any word or return any version and factory. Fixed: 32 bytes of data.

| Claim | Status | Evidence |
|---|---|---|
| reverts at its first failing check: `UNAUTHORIZED`, `VersionRootIsZero`, `ImplIsZero`, the revert of `ACCOUNT_VERSION`, `VersionMismatch` unless it is the next version, the revert of either `FACTORY`, `FactoryMismatch` unless both are this factory | proven | test/symbolic/Factory.symbolic.t.sol:931 `prove_setNewAccountInfo_RevertsAtItsFirstFailingCheckAndAddsTheNextVersion` |
| else the latest version is one higher and has the registry, implementation and data, the version root is replaced, nothing else is written, and `AccountVersionAdded` is emitted | proven | test/symbolic/Factory.symbolic.t.sol:931 `prove_setNewAccountInfo_RevertsAtItsFirstFailingCheckAndAddsTheNextVersion` |
