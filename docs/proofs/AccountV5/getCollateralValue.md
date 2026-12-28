# AccountV5.getCollateralValue

Code: `src/accounts/AccountV5.sol` `getCollateralValue` (:457-462), `getLiquidationValue` (:476-481), `getAccountValue` (:1452-1456), behind a proxy. Any owner, liquidator, creditor, numeraire, registry, minimum margin, auction flag, last action and time. Fixed: one stored ERC20, ERC721 and ERC1155, each with any contract, id and balance. The registry is a mock that reverts with any word or returns any value.

| Claim | Status | Evidence |
|---|---|---|
| each returns or reverts with the answer of the registry for all stored assets in the numeraire of the account, `getAccountValue` in the given numeraire | proven | test/symbolic/accounts/AccountV5.symbolic.t.sol:589 `prove_getCollateralValue_getLiquidationValue_getAccountValue_ReturnTheValueOfTheRegistry` |
