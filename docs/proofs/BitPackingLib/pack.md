# BitPackingLib.pack

Code: `src/libraries/BitPackingLib.sol` `pack` (:21-50). Any directions and any `uint80` ids, in two lists of the same length. The function checks neither length: lists of different lengths or of more than three oracles are outside these claims.

| Claim | Status | Evidence |
|---|---|---|
| for up to three oracles, the word is the length in the two lowest bits, then per oracle `i` its direction at bit `81 i + 2` and its id at the 80 bits from `81 i + 3`, and no other bit is set | proven | test/symbolic/libraries/BitPackingLib.symbolic.t.sol:18 `prove_pack_PutsEveryOracleInItsOwn81Bits` |
| for up to three oracles, `unpack` of the word returns the same directions and ids | proven | test/symbolic/libraries/BitPackingLib.symbolic.t.sol:60 `prove_unpack_ReturnsWhatWasPacked` |
