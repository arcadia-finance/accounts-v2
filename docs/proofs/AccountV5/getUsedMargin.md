# AccountV5.getUsedMargin

Code: `src/accounts/AccountV5.sol` `getUsedMargin` (:493-500), `getFreeMargin` (:508-515), behind a proxy. Any owner, liquidator, creditor, numeraire, registry, minimum margin, auction flag, last action and time. Fixed: one stored ERC20, ERC721 and ERC1155, each with any contract, id and balance. The creditor is a mock or none, with any open position; the registry is a mock with any collateral value. Neither reverts.

| Claim | Status | Evidence |
|---|---|---|
| the used margin is zero without a creditor, else the open position plus the minimum margin | proven | test/symbolic/accounts/AccountV5.symbolic.t.sol:624 `prove_getUsedMargin_getFreeMargin_AreTheOpenPositionWithTheMinimumMarginAndTheRest`, for a sum below 2^256 |
| the free margin is the collateral value minus the used margin, zero when that is negative | proven | test/symbolic/accounts/AccountV5.symbolic.t.sol:624 `prove_getUsedMargin_getFreeMargin_AreTheOpenPositionWithTheMinimumMarginAndTheRest` |
