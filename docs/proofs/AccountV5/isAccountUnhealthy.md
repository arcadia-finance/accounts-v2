# AccountV5.isAccountUnhealthy

Code: `src/accounts/AccountV5.sol` `isAccountUnhealthy` (:521-526), `isAccountLiquidatable` (:532-537), behind a proxy. Any owner, liquidator, creditor, numeraire, registry, minimum margin, auction flag, last action and time. Fixed: one stored ERC20, ERC721 and ERC1155, each with any contract, id and balance. The creditor is a mock or none, with any open position; the registry is a mock with any collateral and liquidation value. Neither reverts.

| Claim | Status | Evidence |
|---|---|---|
| each is true exactly when there is a creditor, the open position is above zero and the value is below the open position plus the minimum margin; a value equal to that sum is healthy | proven | test/symbolic/accounts/AccountV5.symbolic.t.sol:659 `prove_isAccountUnhealthy_isAccountLiquidatable_NeedAnOpenPositionAboveTheValue`, for a sum below 2^256 |
| without an open position both are false for every value and minimum margin | proven | test/symbolic/accounts/AccountV5.symbolic.t.sol:659 `prove_isAccountUnhealthy_isAccountLiquidatable_NeedAnOpenPositionAboveTheValue` |
| `isAccountUnhealthy` compares with the collateral value, `isAccountLiquidatable` with the liquidation value | proven | test/symbolic/accounts/AccountV5.symbolic.t.sol:659 `prove_isAccountUnhealthy_isAccountLiquidatable_NeedAnOpenPositionAboveTheValue` |
