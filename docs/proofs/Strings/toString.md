# Strings.toString

Code: `src/libraries/Strings.sol` `toString` (:8-29), an internal function, called by `Factory.tokenURI`.

| Claim | Status | Evidence |
|---|---|---|
| returns the decimals of every value below 1000, without leading zeros, and `0` for zero | proven | test/symbolic/Factory.symbolic.t.sol:1059 `prove_tokenURI_IsTheBaseURIAndTheDecimalsOfTheId`, through `Factory.tokenURI` |
| returns the decimals of every value above zero: digits without a leading zero that add up to the value | proven | test/symbolic/lean/Proofs/Factory.lean:41 `Factory.toString_ReturnsTheDecimals`, on the loops as read into `Factory.count` and `Factory.fill`, which the forge proof runs up to three decimals |
