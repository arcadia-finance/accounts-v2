# BitPackingLib.unpack

Code: `src/libraries/BitPackingLib.sol` `unpack` (:65-108). Any word.

| Claim | Status | Evidence |
|---|---|---|
| for every word, both arrays have the length of its two lowest bits, and entry `i` is the direction at bit `81 i + 2` and the id at the 80 bits from `81 i + 3` | proven | test/symbolic/libraries/BitPackingLib.symbolic.t.sol:38 `prove_unpack_ReadsTheLengthAndEveryOracleOfAnyWord` |
| memory allocated after the call does not overlap the arrays | proven | test/symbolic/libraries/BitPackingLib.symbolic.t.sol:38 `prove_unpack_ReadsTheLengthAndEveryOracleOfAnyWord` |
| for up to three oracles, it returns what `pack` packed | proven | test/symbolic/libraries/BitPackingLib.symbolic.t.sol:60 `prove_unpack_ReturnsWhatWasPacked` |
