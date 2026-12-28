# AccountV5.skim

Code: `src/accounts/AccountV5.sol` `skim` (:1394-1439). Any owner, liquidator, creditor, numeraire, registry, minimum margin, auction flag, last action and time. The owner that calls is a mock, every other caller and owner is any address. One stored asset of every type, all of one contract, with any id and stored balance; any token balance of the account below 2^128. The guard, the token and the owner are mocks that revert with any word or not.

| Claim | Status | Evidence |
|---|---|---|
| reverts at its first failing check: `OnlyOwner`, the revert of `lock`, for the native token the revert of the transfer as a string, `UnknownAssetType`, the revert of `balanceOf`, the revert of the transfer, the revert of `unLock`. The guard does not check the pause | proven | test/symbolic/accounts/AccountV5Assets.symbolic.t.sol:1052 `prove_skim_TransfersOnlyWhatIsNotStoredToTheOwner` |
| transfers to the owner the whole native balance, the balance of an ERC20 or ERC1155 above the stored one, or an ERC721 whose id is not stored, and nothing when there is none | proven | test/symbolic/accounts/AccountV5Assets.symbolic.t.sol:1052 `prove_skim_TransfersOnlyWhatIsNotStoredToTheOwner` |
| writes only the last action: a stored balance or list is never touched | proven | test/symbolic/accounts/AccountV5Assets.symbolic.t.sol:1052 `prove_skim_TransfersOnlyWhatIsNotStoredToTheOwner` |
| the type is that of the caller and is not checked against the registry: a stored ERC721 skimmed as another type keeps its place in the list | proven | test/symbolic/accounts/AccountV5Assets.symbolic.t.sol:1052 `prove_skim_TransfersOnlyWhatIsNotStoredToTheOwner` for the list; whether the token accepts the call is up to the token |
