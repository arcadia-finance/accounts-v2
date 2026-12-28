# ReentrancyGuard.nonReentrant

Code: `lib/solmate/src/utils/ReentrancyGuard.sol` `nonReentrant` (:10-18). Any word of the lock, and a body that calls `nonReentrant` again and then returns or reverts with any word. The claims hold for every function with this modifier: no contract overrides it, and `locked` is private, so a body cannot write it except in assembly, which none does. That is read in the code. The proofs of a function with the modifier show that it reverts with `REENTRANCY` for a lock other than one.

| Claim | Status | Evidence |
|---|---|---|
| reverts with `REENTRANCY` for every lock other than one, and leaves the lock as it is | proven | test/symbolic/abstracts/ReentrancyGuard.symbolic.t.sol:53 `prove_nonReentrant_RevertsUnlessTheLockIsOneAndLocksTheBody` |
| the lock is two while the body runs, and a call of a function with the modifier reverts with `REENTRANCY` then | proven | test/symbolic/abstracts/ReentrancyGuard.symbolic.t.sol:53 `prove_nonReentrant_RevertsUnlessTheLockIsOneAndLocksTheBody` |
| when the body returns, the call returns its answer and the lock is one | proven | test/symbolic/abstracts/ReentrancyGuard.symbolic.t.sol:53 `prove_nonReentrant_RevertsUnlessTheLockIsOneAndLocksTheBody` |
| when the body reverts, the call reverts with its reason and the lock is one, as before the call | proven | test/symbolic/abstracts/ReentrancyGuard.symbolic.t.sol:53 `prove_nonReentrant_RevertsUnlessTheLockIsOneAndLocksTheBody` |
