# PenaltyWindows.isOpen

Code: `src/asset-modules/Metadex03/libraries/PenaltyWindows.sol` `isOpen` (:22-26), called through a harness. Any account. The gauge answers any deposit block and flag, or reverts with any word.

| Claim | Status | Evidence |
|---|---|---|
| is true exactly for an account with a deposit block other than zero for which `isPenaltyActive` of the gauge is true | proven | test/symbolic/asset-modules/PenaltyWindows/PenaltyWindows.symbolic.t.sol:37 `prove_isOpen_IsTheActivePenaltyOfAnAccountWithADepositBlock` |
| asks the gauge for the penalty only with a deposit block other than zero, and reverts only with the reason of the gauge | proven | test/symbolic/asset-modules/PenaltyWindows/PenaltyWindows.symbolic.t.sol:37 `prove_isOpen_IsTheActivePenaltyOfAnAccountWithADepositBlock` |
