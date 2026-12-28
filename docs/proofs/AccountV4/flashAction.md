# AccountV4.flashAction

Code: `src/accounts/AccountV4.sol` `flashAction` (:332-367), `_withdraw` (:508-539), `_transferFromOwner` (:546-580), `_transferFromOwnerWithPermit` (:588-617), `_deposit` (:455-482), behind a proxy. Any owner, liquidator, creditor, numeraire, registry, minimum margin, auction flag, last action and time. The owner that calls is the test contract, every other caller and owner is any address. An asset manager calls only in the row on access. Fixed: at most one asset in each part of the action, with an amount below 2^128, and 32 or 64 bytes of data. The guard, the tokens, Permit2 and the action target are mocks that revert with any word or not.

| Claim | Status | Evidence |
|---|---|---|
| only the owner and an asset manager of the owner can call it: reverts with "A: Only Asset Manager", then the revert of `lock`; the guard checks the pause | proven | test/symbolic/accounts/AccountV4.symbolic.t.sol:403 `prove_flashAction_OnlyForTheOwnerOrItsAssetManager`, any caller |
| withdraws to the action target, transfers from the owner with an approval and with a permit, calls `executeAction` and deposits from the action target, in that order, and reverts at the first call that reverts | proven | test/symbolic/accounts/AccountV4.symbolic.t.sol:429 `prove_flashAction_MakesItsCallsInOrder`, one ERC20 in every part |
| makes no call to a registry or a creditor and writes only the last action | proven | test/symbolic/accounts/AccountV4.symbolic.t.sol:429 `prove_flashAction_MakesItsCallsInOrder` |
| a part without assets or with an amount of zero makes no transfer | proven | test/symbolic/accounts/AccountV4.symbolic.t.sol:448 `prove_flashAction_MakesNoTransferForAPartWithoutAssetsOrAmount` |
| withdraws, transfers and deposits an ERC20, ERC721 or ERC1155, and reverts with `UnknownAssetType` for another type | proven | test/symbolic/accounts/AccountV4.symbolic.t.sol:472 `prove_flashAction_TransfersAnAssetOfAnyType` |
| withdraws the native token to the action target and keeps the value of the call: reverts exactly for an amount above the balance plus that value, or with the reason of the action target as a string | proven | test/symbolic/accounts/AccountV4.symbolic.t.sol:494 `prove_flashAction_WithdrawsTheNativeTokenAndKeepsItsValue`, an action with no other part, for a balance and value below 2^128 |
