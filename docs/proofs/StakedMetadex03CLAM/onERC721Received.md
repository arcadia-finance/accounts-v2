# StakedMetadex03CLAM.onERC721Received

Code: `src/asset-modules/Slipstream/StakedSlipstreamAM.sol` `onERC721Received` (:661-663). Any operator, sender and id. Fixed: the data is 32 bytes of any value.

| Claim | Status | Evidence |
|---|---|---|
| it returns its selector for any caller and any NFT | proven | test/symbolic/asset-modules/StakedMetadex03CLAM/StakedSlipstreamAM.symbolic.t.sol:126 `prove_onERC721Received_ReturnsItsSelector` |
