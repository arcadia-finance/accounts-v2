# AccountV5.increaseOpenPosition

Code: `src/accounts/AccountV5.sol` `increaseOpenPosition` (:837-853), behind a proxy. Any owner, liquidator, creditor, numeraire, registry, minimum margin, auction flag, last action and time. Any caller and open position. Fixed: one stored ERC20, ERC721 and ERC1155, each with any contract, id and balance. The guard and the registry are mocks that revert with any word or not, with any collateral value.

| Claim | Status | Evidence |
|---|---|---|
| reverts at its first failing check: `OnlyCreditor`, the revert of `lock`, `AccountInAuction`, for an open position above zero the revert of `getCollateralValue` or `Panic(0x11)` when the open position plus the minimum margin is 2^256 or more, then `AccountUnhealthy` for a collateral value below that sum, the revert of `unLock` | proven | test/symbolic/accounts/AccountV5.symbolic.t.sol:834 `prove_increaseOpenPosition_NeedsACollateralValueOfTheUsedMargin`. When both the call and the sum fail, the order is that of the compiler (:848): the bytecode of solc reverts with `Panic(0x11)`, that of Solar with the revert of `getCollateralValue` |
| else returns version 5 and writes only the last action; the guard checks the pause | proven | test/symbolic/accounts/AccountV5.symbolic.t.sol:834 `prove_increaseOpenPosition_NeedsACollateralValueOfTheUsedMargin` |
