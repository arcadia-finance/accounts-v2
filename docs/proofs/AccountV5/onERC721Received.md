# AccountV5.onERC721Received

Code: `src/accounts/AccountV5.sol` `onERC721Received` (:1523-1525), `onERC1155Received` (:1532-1534). Any caller and arguments, 32 bytes of data.

| Claim | Status | Evidence |
|---|---|---|
| each returns its selector for every caller and writes nothing | proven | test/symbolic/accounts/AccountManagers.symbolic.t.sol:358 `prove_onERC721Received_onERC1155Received_ReturnTheirSelector`, a static call |
