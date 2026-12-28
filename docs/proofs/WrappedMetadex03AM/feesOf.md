# WrappedMetadex03AM.feesOf

Code: `src/asset-modules/Aerodrome-Finance/WrappedAerodromeAM.sol` `feesOf` (:579-590), `_getCurrentFees` (:556-567). Any stored words of the position and its pool, and any claimable fees and indexes of the pool. Not covered: a view of the pool that reverts.

| Claim | Status | Evidence |
|---|---|---|
| the current fees of a pool are, for each token, the claimable fees plus `totalWrapped` times the growth of the index over 1e18, rounded down, and zero for a `totalWrapped` of zero. They revert exactly when the growth is negative or the product or the sum does not fit a word | proven | test/symbolic/asset-modules/WrappedMetadex03AM/WrappedMetadex03AM.symbolic.t.sol:647 `prove_getCurrentFees_AreTheClaimableFeesAndThoseOfTheWrappedLiquidity` |
| `feesOf` returns the fees that `_getFeeBalances` stores for the position with the current fees of the pool, and reverts exactly when one of the two does | proven | test/symbolic/asset-modules/WrappedMetadex03AM/WrappedMetadex03AM.symbolic.t.sol:668 `prove_feesOf_AreTheStoredFeesAndTheCurrentFeesOfThePool` |
| on the code of the Metadex03 pool the current fees are what `claimFees` of the pool pays, for an asset module that holds `totalWrapped` pool tokens, and one reverts exactly when the other does | proven | test/symbolic/asset-modules/WrappedMetadex03AM/WrappedMetadex03AM_Pool.symbolic.t.sol:62 `prove_getCurrentFees_AreTheFeesThePoolPaysForTheWrappedLiquidity` |
| on the code of the Metadex03 pool `claimFees` pays the claimable fees plus the whole balance times the growth of the index over 1e18, rounded down. When both transfers succeed it reverts exactly when, for a balance above zero, the growth is negative or the product or the sum does not fit a word | proven | test/symbolic/asset-modules/WrappedMetadex03AM/WrappedMetadex03AM_Pool.symbolic.t.sol:98 `prove_claimFees_OfThePool_PaysTheFeesOfTheWholeBalance` |
