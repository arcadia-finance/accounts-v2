# Proofs

One file per function or property: `<Contract or library>/<function>.md` for a claim table, `<Contract or library>/invariants.md` for the properties of every reachable state. Each file names the code it covers by file and line range and states each claim with its status and evidence. [INDEX.md](INDEX.md) lists every file with its opening statement. The states and the invariants the claims refer to are in [states-and-invariants.md](../states-and-invariants.md).

Status:
- `proven`: every step is a passing forge proof (`forge test --symbolic`) or a Lean theorem that builds, on the domain the evidence states: read the proof's `vm.assume` lines and the theorem's hypotheses. A step that rests on reading the code is named in the evidence.
- `open`: not proven. The evidence says what is missing.

Evidence cites each proof as `file:line` `name`: forge proofs under `test/symbolic`, Lean theorems under `test/symbolic/lean/Proofs`.

## Method

### Forge

Every proof runs in the profile `symbolic`: solar (`solc = "solar"`), the tests of `test/symbolic`, on the real libraries unless the section on summaries names one. A contract starts from symbolic state: its stored words are written with `vm.store` from the arguments of the proof, and one more word at any other slot shows that a call writes nothing else. The block time is below 2^64 in the proofs on the accounts, and below 2^32 in those on the owner of an account and its NFT.

A proof runs the real contract. What the contract calls answers any word or reverts with any word:

| File | What it stands for |
|---|---|
| `test/symbolic/accounts/AccountsMock.sol` | the factory, on whether an address is an account |
| `test/symbolic/accounts/CalleeMock.sol`, `test/symbolic/accounts/ExternalCallsMock.sol` | every contract that an account, the `Factory`, `WrappedMetadex03AM` or `StakedMetadex03CLAM` calls. The calls are kept in their order. A view call gets the answer staged for its calldata and the number of calls before it, and reverts without one |
| `test/symbolic/asset-modules/RegistryMock.sol` | the registry a derived asset module calls, which can write a word of the asset module during the call |
| `test/symbolic/registries/AnswersMock.sol`, `test/symbolic/registries/AssetModuleCallsMock.sol`, `test/symbolic/registries/CallsMock.sol`, `test/symbolic/registries/OracleAnswerMock.sol` | the asset modules, the oracle modules and the oracles the registry calls; `AnswersMock` also the pools and the factories that `Metadex03PoolAM` reads, `CallsMock` also the callback of a `Creditor` |
| `test/symbolic/asset-modules/UniswapV3AM/UniswapV3PoolMock.sol`, `test/symbolic/asset-modules/Metadex03CLAM/CLPoolMock.sol`, `test/symbolic/asset-modules/DefaultUniswapV4AM/PoolManagerMock.sol` | the stored words of a pool |
| `test/symbolic/asset-modules/Metadex03Staker/StepCalleeMock.sol`, `test/symbolic/asset-modules/Metadex03Staker/StepsMock.sol` | every contract that `StakedMetadex03AM` and its stakers call. Each answer is staged for one place in the order of the calls and one calldata, and any other call reverts |
| `test/symbolic/asset-modules/StakedMetadex03AM/LeafVoterMock.sol`, `test/symbolic/asset-modules/StakedMetadex03AM/GaugeFactoryMock.sol` | the voter and the gauge factory of the `V2Gauge` of `lib/metadex` that `StakedMetadex03AMInvariants_Symbolic_Test` runs on |
| `test/symbolic/asset-modules/StakedMetadex03CLAM/GaugeMock.sol` | the gauge and the voter of `StakedMetadex03CLAM_Rewards_Symbolic_Test`: each position has any emissions, and `earned` is what a claim mints |
| `test/symbolic/abstracts/ReentrancyGuardHarness.sol` | every function with the modifier `nonReentrant` of solmate: its body calls any contract |

A harness (`*Harness.sol`) inherits the contract it is named after. `DerivedAMHarness` answers the functions a derived asset module implements. The harnesses of `UniswapV3AM`, `DefaultUniswapV4AM`, `Metadex03CLAM`, `Metadex03PoolAM`, `StakedMetadex03AM`, `WrappedMetadex03AM` and `StakedMetadex03CLAM` answer `_processDeposit` and `_processWithdrawal`, whose claims are in [AbstractDerivedAM](AbstractDerivedAM/_processDeposit.md). `PoolHarness` is the volatile pool of `lib/metadex` with any claimable fees and indexes.

A loop is proven for lists of up to three entries, or as many as the evidence states: at most two stored assets of the type of a deposited one, a list of one to four at a withdrawal, two stored assets of every type in `generateAssetData`, one asset in each part of a flash action, and Merkle proofs of at most two nodes. The Lean theorems take these to a list of any length.

### Libraries replaced by a summary

The proofs of `DefaultUniswapV4AM`, `UniswapV3AM`, `Metadex03CLAM` and `Metadex03PoolAM` run with the libraries for divisions, roots, ticks and liquidity amounts replaced by summaries, each through a `--remappings` argument for one file. A summary answers any word, and the same word for the same inputs, so a proof on it holds for every function that meets the facts of [DefaultUniswapV4AM/summaries.md](DefaultUniswapV4AM/summaries.md). The proofs on the value of `StakedMetadex03AM` and `StakedMetadex03CLAM` do so too, with the arguments in [StakedMetadex03AM/summaries.md](StakedMetadex03AM/summaries.md) and [StakedMetadex03CLAM/getValue.md](StakedMetadex03CLAM/getValue.md). Every other proof runs on the real libraries, without `--remappings`.

| Library | Summary, under `test/symbolic/asset-modules` | What it keeps of the library | Evidence, in `SummarisedLibraries_Symbolic_Test` unless another contract is named |
|---|---|---|---|
| `FixedPointMathLib` of solmate, `mulDivDown` and `mulDivUp` | `DefaultUniswapV4AM/summaries/FixedPointMathLib.sol` | revert for a denominator of zero, pass for two factors below 2^128 or a factor of zero, revert for a second factor of 1e28 exactly when the product does not fit, are zero for a factor of zero, and answer or revert freely otherwise | `prove_mulDivDown_RevertsAsItsSummary`, `prove_mulDivUp_RevertsAsItsSummary` |
| `FixedPointMathLib` of solmate, `sqrt` | the same file | any word below 2^128 | `prove_binding_sqrt` in `Sqrt_Symbolic_Test` and `Sqrt.sqrt_IsBelowTwoPow128` in Lean |
| `FullMath` of Uniswap V3 and V4 | `DefaultUniswapV4AM/summaries/FullMath.sol` | `mulDiv` reverts for a denominator of zero, passes for a second factor of at most the denominator and for factors below 2^128 and 2^160 over a denominator of at least 2^96, answers a word below 2^64 for a share of 1e18, and answers or reverts freely otherwise | `prove_mulDiv_RevertsForADenominatorOfZero`, `prove_mulDiv_PassesForAFactorUpToTheDenominator`, `prove_mulDiv_PassesForSmallFactorsOverALargeDenominator`, `prove_mulDiv_AShareOfOneEtherIsAtMostOneEther` |
| `TickMath` of Uniswap V4 and V3 | `DefaultUniswapV4AM/summaries/TickMath.sol`, `UniswapV3AM/summaries/TickMath.sol` | reverts outside the ticks, and answers any price between the lowest and the highest for a tick | `prove_getSqrtPriceAtTick_RevertsOutsideTheTicks`, `prove_getSqrtRatioAtTick_RevertsOutsideTheTicks`, `test_getSqrtRatioAtTick_IsBetweenItsBoundsForEveryTick`, which runs every tick |
| `LiquidityAmounts` | `DefaultUniswapV4AM/summaries/LiquidityAmounts.sol` | answers any two amounts, which needs no evidence, and does not revert | `prove_getAmountsForLiquidity_PassesForAPriceAboveTheRange`, `prove_mulDiv_PassesForAFactorUpToTheDenominator` |
| `FixedPointMathLib` of solmate, for `StakedMetadex03AM` | `StakedMetadex03AM/summaries/FixedPointMathLib.sol` | `mulDivDown` over 10,000 passes for two factors below 2^128, and every other answer and revert is free | `prove_mulDivDown_OverTenThousandIsTheQuotient` |
| `FixedPointMathLib` of solady | `Metadex03PoolAM/summaries/FixedPointMathLib.sol` | `cbrtWad` answers any word below 2^128 | `prove_binding_cbrt`, `prove_binding_fullMulDivUnchecked` and `prove_binding_cbrtWad` in `Cbrt_Symbolic_Test` and `CbrtWad.cbrtWad_IsBelowTwoPow128` in Lean |

`DefaultUniswapV4AM/summaries/Answers.sol` keeps the answers in the storage of an account whose words are arbitrary.

The command for a proof of these four contracts:

```sh
S=test/symbolic/asset-modules; C=lib/v4-periphery/lib/v4-core/src/libraries; V=src/asset-modules/UniswapV3/libraries
timeout 600 env FOUNDRY_PROFILE=symbolic FOUNDRY_SYMBOLIC_TIMEOUT=600 forge test --symbolic --match-contract '^<Contract>_Symbolic_Test$' --match-test '^<proof>\(' \
  --remappings lib/solmate/src/utils/FixedPointMathLib.sol=$S/DefaultUniswapV4AM/summaries/FixedPointMathLib.sol \
  --remappings $C/FullMath.sol=$S/DefaultUniswapV4AM/summaries/FullMath.sol \
  --remappings $C/TickMath.sol=$S/DefaultUniswapV4AM/summaries/TickMath.sol \
  --remappings $V/FullMath.sol=$S/DefaultUniswapV4AM/summaries/FullMath.sol \
  --remappings $V/TickMath.sol=$S/UniswapV3AM/summaries/TickMath.sol \
  --remappings $V/LiquidityAmounts.sol=$S/DefaultUniswapV4AM/summaries/LiquidityAmounts.sol
```

For `Metadex03PoolAM` it also takes `FOUNDRY_TEST=$S/Metadex03PoolAM` and `--remappings lib/solady/src/utils/FixedPointMathLib.sol=$S/Metadex03PoolAM/summaries/FixedPointMathLib.sol`: the proofs of `Cbrt_Symbolic_Test` do not compile with that summary.

That both roots round down is proven in Lean, in `Proofs/Sqrt.lean` and `Proofs/CbrtWad.lean`, on the steps of `test/symbolic/libraries/SqrtSteps.sol` and `CbrtSteps.sol`. The theorems have no hypotheses, and the bindings in `Sqrt_Symbolic_Test` and `Cbrt_Symbolic_Test` prove that the steps are the real functions. [DefaultUniswapV4AM/cbrt.derivation.md](DefaultUniswapV4AM/cbrt.derivation.md) derives the cube root.

The other facts are proofs and tests of `SummarisedLibraries_Symbolic_Test`, on the real libraries:

```sh
timeout 600 env FOUNDRY_PROFILE=symbolic FOUNDRY_SYMBOLIC_TIMEOUT=600 forge test --symbolic --match-contract '^SummarisedLibraries_Symbolic_Test$' --match-test '^<proof>\('
FOUNDRY_PROFILE=symbolic forge test --match-contract '^SummarisedLibraries_Symbolic_Test$' --match-test '^test'
```

Without the `--remappings` a proof of the four contracts proves the same claim on the real libraries, or the solver does not finish it. With them `SummarisedLibraries_Symbolic_Test` fails in `setUp`, which checks one known answer per library. The wrappers of these four contracts in `out/reverts` take the same `--remappings`, and that of `Metadex03PoolAM` has to be the only file there.

### Running the suite

Requirements: `forge` with `forge test --symbolic`, `solar` and `z3` on `PATH`, `python3` for the check, `lake` for Lean. The proofs run locally, not in CI: the other profiles skip `test/symbolic`.

From the repository root:

1. A clean build:

```sh
FOUNDRY_PROFILE=symbolic forge build --force
```

2. One invocation per `prove_` function, with a 600 s wall limit:

```sh
timeout 600 env FOUNDRY_PROFILE=symbolic FOUNDRY_SYMBOLIC_TIMEOUT=600 forge test --symbolic --match-contract '^<Contract>$' --match-test '^<proof>\('
```

   Invocations run side by side only with their own `FOUNDRY_OUT` and `FOUNDRY_CACHE_PATH` per concurrent worker. Add `--symbolic-dump-smt` to keep each solver query in the output for diagnosis. `prove_decreaseLiquidity_OnTheRootChainWithAPenalty_PassesAndPaysWhatRewardOfReturns` needs `timeout 1200`.

3. The check that no proof passes on inputs it does not cover. `forge test --symbolic` drops an input for which a direct call or checked arithmetic of the proof itself reverts, and reports the proof as passed. The script writes a wrapper per proof to `out/reverts`, which fails when any path of the proof reverts, other than in `vm.assume`:

```sh
python3 -I test/symbolic/tools/reverts.py
FOUNDRY_PROFILE=symbolic FOUNDRY_TEST=out/reverts FOUNDRY_SYMBOLIC_TIMEOUT=600 forge test --symbolic --match-test '^prove_reverts_'
```

   The wrappers of the proofs with an inline `max_depth` need `FOUNDRY_SYMBOLIC_MAX_DEPTH=100000`, that of `prove_tokenURI_IsTheBaseURIAndTheDecimalsOfTheId` also `FOUNDRY_SYMBOLIC_MAX_PATHS=10000`.

4. The check that the Lean modules and the docs still match the code:

```sh
python3 -I test/symbolic/tools/references.py
```

   `test/symbolic/lean/references.json` holds a hash of the definitions and the statements of every module, of every source line its header names, and of every forge proof it names with the test functions that the proof calls. Per contract of `src` it lists the bases, the entry points with their modifiers, and the functions that write each storage variable, once per write. The script exits 1 when one changed, and when a proof, test or function that `docs` cites is not at the cited line. Read the changed side against the other before recording the new hashes with `--write`.

5. The Lean build of the next section.

### Results of the suite

With forge 1.11.0-nightly (commit `e0d6316`), z3 5.5.0 and solar 0.3.1 every proof passes. No proof has a counterexample.

The command for a proof on solc, in the default profile:

```sh
timeout 600 env FOUNDRY_TEST=<test file> FOUNDRY_SKIP="[]" FOUNDRY_NO_MATCH_PATH="**/script/*" FOUNDRY_OUT=out/solc FOUNDRY_CACHE_PATH=cache/solc FOUNDRY_SYMBOLIC_TIMEOUT=600 \
  forge test --symbolic --match-contract '^<Contract>$' --match-test '^<proof>\(' \
  --symbolic-max-depth 10000000 --symbolic-max-paths 1000000 --symbolic-max-solver-queries 10000000
```

On solc the engine tries the constants of every file of `src` and of the test folder as keys of a mapping, and stops when there are too many. So `FOUNDRY_TEST` names one file, the proofs of `Factory` also take `FOUNDRY_SRC=src/Factory.sol`, and those of `StakedMetadex03AMValue` `FOUNDRY_SRC=src/asset-modules/Metadex03/StakedMetadex03AM.sol`. The proofs with summaries take the `--remappings` of the section above.

These proofs hold on the bytecode of solar only. On the bytecode of solc they are open:

| Contract | Proof | On solc |
|---|---|---|
| `Factory_Symbolic_Test` | `prove_createAccount_DeploysAtTheAddressOfGetAccountAddress` | too many keys |
| `Factory_Symbolic_Test` | `prove_createAccount_RevertsForASaltThatIsUsed` | too many keys |
| `Factory_Symbolic_Test` | `prove_createAccount_WithoutAnyVersionAddsAnAccountWithoutImplementation` | too many keys |
| `Factory_Symbolic_Test` | `prove_createAccount_RevertsAtItsFirstFailingCheckAndAddsTheAccount` | time limit |
| `Factory_Symbolic_Test` | `prove_setNewAccountInfo_RevertsAtItsFirstFailingCheckAndAddsTheNextVersion` | time limit |
| `RegistryL1_Symbolic_Test`, `RegistryL2_Symbolic_Test` | `prove_checkOracleSequence_OfUpToTwoOracles_IsTrueForActiveOraclesInAChainThatEndsInUsd` | time limit |
| `RegistryL1_Symbolic_Test`, `RegistryL2_Symbolic_Test` | `prove_checkOracleSequence_OfThreeDifferentOracles_IsTrueForActiveOraclesInAChainThatEndsInUsd` | time limit |
| `RegistryL1_Symbolic_Test`, `RegistryL2_Symbolic_Test` | `prove_checkOracleSequence_OfThreeOraclesOfWhichTwoAreTheSame_IsTrueForActiveOraclesInAChainThatEndsInUsd` | time limit |
| `RegistryL1_Symbolic_Test`, `RegistryL2_Symbolic_Test` | `prove_checkOracleSequence_getRateInUsd_GiveNoRateForAnUnknownOracle` | time limit |
| `RegistryL1_Symbolic_Test`, `RegistryL2_Symbolic_Test` | `prove_getRateInUsd_OfUpToTwoOracles_MultipliesOrDividesByTheRateOfEachOracle` | time limit |
| `RegistryL1_Symbolic_Test`, `RegistryL2_Symbolic_Test` | `prove_getRateInUsd_OfThreeDifferentOracles_MultipliesOrDividesByTheRateOfEachOracle` | time limit |
| `RegistryL1_Symbolic_Test`, `RegistryL2_Symbolic_Test` | `prove_getRateInUsd_OfThreeOraclesOfWhichTwoAreTheSame_MultipliesOrDividesByTheRateOfEachOracle` | time limit |
| `RegistryL1_Symbolic_Test`, `RegistryL2_Symbolic_Test` | `prove_getRateInUsd_RevertsWhenAnOracleReverts` | time limit |

### Lean

`test/symbolic/lean` is a Lean 4 project (`lean-toolchain`) without dependencies, one library `Proofs` whose modules `Proofs.lean` imports. Build it with no warnings:

```sh
cd test/symbolic/lean && lake build --wfail
```

The modules hold no `sorry`, no `axiom` and no `native_decide`, and every theorem depends on no axiom but `propext`, `Classical.choice` and `Quot.sound` (`#print axioms`).

A module restates lines of `src` as functions on natural numbers. Its header names those lines and the forge proofs that check them against the code. What it rests on beyond those proofs is read, not proven:

- `AssetValuationLib` and `Registry`: that the for-loops do the same for every length as for up to three assets.
- `UsdExposure` and `Exposure`: that a transaction is a sequence of the listed steps, and that no other function writes the words of the state, which `references.json` lists.
- `Factors`: that `lowest` and `weighted` are the formulas of the asset modules named in its header.
- `PositionValue`: that its definitions are the lines of the libraries and asset modules named in its header.
- `AccountV5Assets`: that a transaction is a sequence of the listed steps, each of which moves one asset.
- `AccountV5Deposit`: that `generateAssetData` lists a deposited asset with a larger amount or as a new entry for any number of assets, as it does for two of every type.
- `Factory`: that the loops of `toString` and `verify` do the same for every length as for ids below 1000 and two nodes.
- `StakedPositions`, `StakedRewards` and `WrappedPositions`: that a transaction is one of the listed steps, with the words that the forge proofs in their headers check for one call.
- `Sqrt`, `Cbrt`, `FullMulDiv` and `CbrtWad`: that their definitions are the functions of `SqrtSteps.sol` and `CbrtSteps.sol`, one for one.

| Module | What it proves |
|---|---|
| `Evm`, `Sums` | checked arithmetic and `mulDivDown` on words, and the sum of a list with one entry replaced |
| `AssetValuationLib` | the collateral and the liquidation value of a list of any length: when they revert, and their order for ordered factors |
| `Registry` | the values of an account of any number of assets in the numeraire |
| `Exposure` | the exposure to an asset as what the accounts and the derived assets of a creditor hold, along any sequence of steps |
| `UsdExposure` | the USD exposure to a protocol as the sum over its assets, along any sequence of steps |
| `Factors` | the risk factors of a derived asset, ordered and at most 10,000 for ordered factors of its underlying assets |
| `PositionValue` | a liquidity position or a share of a pool is worth at most what it holds, for any external price |
| `AccountV5Assets` | the lists of stored assets hold every asset with a balance exactly once, along any sequence of deposits and withdrawals |
| `AccountV5Deposit` | a deposit of any number of assets does not lower the collateral value of an account |
| `Factory` | the decimals of an id of any length, and the root of a Merkle proof of any length |
| `StakedPositions`, `StakedRewards` | the stake, the rewards and the reward balance of both staking modules, along any sequence of calls |
| `WrappedPositions` | the wrapped liquidity and the fees owed to every position, along any sequence of calls |
| `Sqrt`, `Cbrt`, `CbrtWad` | the square root of solmate and the cube roots of solady, rounded down for every word |
| `FullMulDiv` | the quotient of a product of 512 bits, for a quotient that fits a word |

## Claim tables

| Unit | Function | Claims |
|---|---|---|
| AbstractAM | [_getAssetFromKey](AbstractAM/_getAssetFromKey.md) | 2 proven |
| AbstractAM | [_getKeyFromAsset](AbstractAM/_getKeyFromAsset.md) | 2 proven |
| AbstractAM | [constructor](AbstractAM/constructor.md) | 3 proven |
| AbstractDerivedAM | [_getAndUpdateExposureAsset](AbstractDerivedAM/_getAndUpdateExposureAsset.md) | 3 proven |
| AbstractDerivedAM | [_getRateUnderlyingAssetsToUsd](AbstractDerivedAM/_getRateUnderlyingAssetsToUsd.md) | 1 proven |
| AbstractDerivedAM | [_processDeposit](AbstractDerivedAM/_processDeposit.md) | 7 proven |
| AbstractDerivedAM | [_processWithdrawal](AbstractDerivedAM/_processWithdrawal.md) | 6 proven |
| AbstractDerivedAM | [constructor](AbstractDerivedAM/constructor.md) | 2 proven |
| AbstractDerivedAM | [getValue](AbstractDerivedAM/getValue.md) | 2 proven |
| AbstractDerivedAM | [processDirectDeposit](AbstractDerivedAM/processDirectDeposit.md) | 2 proven |
| AbstractDerivedAM | [processDirectWithdrawal](AbstractDerivedAM/processDirectWithdrawal.md) | 3 proven |
| AbstractDerivedAM | [processIndirectDeposit](AbstractDerivedAM/processIndirectDeposit.md) | 2 proven |
| AbstractDerivedAM | [processIndirectWithdrawal](AbstractDerivedAM/processIndirectWithdrawal.md) | 2 proven |
| AbstractDerivedAM | [setRiskParameters](AbstractDerivedAM/setRiskParameters.md) | 2 proven |
| AbstractPrimaryAM | [constructor](AbstractPrimaryAM/constructor.md) | 2 proven |
| AbstractPrimaryAM | [getRiskFactors](AbstractPrimaryAM/getRiskFactors.md) | 1 proven |
| AbstractPrimaryAM | [getValue](AbstractPrimaryAM/getValue.md) | 2 proven |
| AbstractPrimaryAM | [processDirectDeposit](AbstractPrimaryAM/processDirectDeposit.md) | 3 proven |
| AbstractPrimaryAM | [processDirectWithdrawal](AbstractPrimaryAM/processDirectWithdrawal.md) | 4 proven |
| AbstractPrimaryAM | [processIndirectDeposit](AbstractPrimaryAM/processIndirectDeposit.md) | 4 proven |
| AbstractPrimaryAM | [processIndirectWithdrawal](AbstractPrimaryAM/processIndirectWithdrawal.md) | 5 proven |
| AbstractPrimaryAM | [setOracles](AbstractPrimaryAM/setOracles.md) | 3 proven |
| AbstractPrimaryAM | [setRiskParameters](AbstractPrimaryAM/setRiskParameters.md) | 2 proven |
| AccountPlaceholder | [constructor](AccountPlaceholder/constructor.md) | 2 proven |
| AccountPlaceholder | [getters](AccountPlaceholder/getters.md) | 1 proven |
| AccountPlaceholder | [initialize](AccountPlaceholder/initialize.md) | 2 proven |
| AccountPlaceholder | [transferOwnership](AccountPlaceholder/transferOwnership.md) | 1 proven |
| AccountPlaceholder | [upgradeAccount](AccountPlaceholder/upgradeAccount.md) | 3 proven |
| AccountPlaceholder | [upgradeHook](AccountPlaceholder/upgradeHook.md) | 1 proven |
| AccountStorageV1 | [getters](AccountStorageV1/getters.md) | 1 proven |
| AccountV4 | [assetManagers](AccountV4/assetManagers.md) | 4 proven |
| AccountV4 | [constructor](AccountV4/constructor.md) | 2 proven |
| AccountV4 | [deposit](AccountV4/deposit.md) | 3 proven |
| AccountV4 | [flashAction](AccountV4/flashAction.md) | 6 proven |
| AccountV4 | [getters](AccountV4/getters.md) | 1 proven |
| AccountV4 | [initialize](AccountV4/initialize.md) | 2 proven |
| AccountV4 | [receive](AccountV4/receive.md) | 3 proven |
| AccountV4 | [transferOwnership](AccountV4/transferOwnership.md) | 2 proven |
| AccountV4 | [upgradeAccount](AccountV4/upgradeAccount.md) | 2 proven |
| AccountV4 | [upgradeHook](AccountV4/upgradeHook.md) | 2 proven |
| AccountV4 | [withdraw](AccountV4/withdraw.md) | 3 proven |
| AccountV5 | [auctionBid](AccountV5/auctionBid.md) | 8 proven |
| AccountV5 | [auctionBoughtIn](AccountV5/auctionBoughtIn.md) | 3 proven |
| AccountV5 | [closeMarginAccount](AccountV5/closeMarginAccount.md) | 2 proven |
| AccountV5 | [constructor](AccountV5/constructor.md) | 2 proven |
| AccountV5 | [deposit](AccountV5/deposit.md) | 7 proven |
| AccountV5 | [endAuction](AccountV5/endAuction.md) | 1 proven |
| AccountV5 | [fallback](AccountV5/fallback.md) | 2 proven |
| AccountV5 | [flashAction](AccountV5/flashAction.md) | 6 proven |
| AccountV5 | [flashActionByCreditor](AccountV5/flashActionByCreditor.md) | 5 proven |
| AccountV5 | [generateAssetData](AccountV5/generateAssetData.md) | 1 proven |
| AccountV5 | [getCollateralValue](AccountV5/getCollateralValue.md) | 1 proven |
| AccountV5 | [getUsedMargin](AccountV5/getUsedMargin.md) | 2 proven |
| AccountV5 | [getters](AccountV5/getters.md) | 1 proven |
| AccountV5 | [increaseOpenPosition](AccountV5/increaseOpenPosition.md) | 2 proven |
| AccountV5 | [initialize](AccountV5/initialize.md) | 3 proven |
| AccountV5 | [invariants](AccountV5/invariants.md) | 14 proven, 1 open |
| AccountV5 | [isAccountUnhealthy](AccountV5/isAccountUnhealthy.md) | 3 proven |
| AccountV5 | [onERC721Received](AccountV5/onERC721Received.md) | 1 proven |
| AccountV5 | [openMarginAccount](AccountV5/openMarginAccount.md) | 4 proven |
| AccountV5 | [removeAssetManager](AccountV5/removeAssetManager.md) | 1 proven |
| AccountV5 | [removeMerklOperator](AccountV5/removeMerklOperator.md) | 2 proven |
| AccountV5 | [setApprovedCreditor](AccountV5/setApprovedCreditor.md) | 1 proven |
| AccountV5 | [setAssetManagers](AccountV5/setAssetManagers.md) | 2 proven |
| AccountV5 | [setMerklOperators](AccountV5/setMerklOperators.md) | 3 proven |
| AccountV5 | [setNumeraire](AccountV5/setNumeraire.md) | 1 proven |
| AccountV5 | [skim](AccountV5/skim.md) | 4 proven |
| AccountV5 | [startLiquidation](AccountV5/startLiquidation.md) | 3 proven |
| AccountV5 | [transferOwnership](AccountV5/transferOwnership.md) | 2 proven |
| AccountV5 | [upgradeAccount](AccountV5/upgradeAccount.md) | 3 proven |
| AccountV5 | [upgradeHook](AccountV5/upgradeHook.md) | 1 proven |
| AccountV5 | [withdraw](AccountV5/withdraw.md) | 11 proven |
| AccountsGuard | [changeGuardian](AccountsGuard/changeGuardian.md) | 1 proven |
| AccountsGuard | [constructor](AccountsGuard/constructor.md) | 1 proven |
| AccountsGuard | [lock](AccountsGuard/lock.md) | 2 proven |
| AccountsGuard | [owner_guardian_paused_ARCADIA_FACTORY](AccountsGuard/owner_guardian_paused_ARCADIA_FACTORY.md) | 1 proven |
| AccountsGuard | [pause](AccountsGuard/pause.md) | 1 proven |
| AccountsGuard | [setPauseFlag](AccountsGuard/setPauseFlag.md) | 1 proven |
| AccountsGuard | [transferOwnership](AccountsGuard/transferOwnership.md) | 1 proven |
| AccountsGuard | [unLock](AccountsGuard/unLock.md) | 2 proven |
| AssetValuationLib | [_calculateCollateralValue](AssetValuationLib/_calculateCollateralValue.md) | 5 proven |
| AssetValuationLib | [_calculateLiquidationValue](AssetValuationLib/_calculateLiquidationValue.md) | 3 proven |
| BaseGuardian | [changeGuardian](BaseGuardian/changeGuardian.md) | 5 proven |
| BaseGuardian | [constructor](BaseGuardian/constructor.md) | 1 proven |
| BitPackingLib | [pack](BitPackingLib/pack.md) | 2 proven |
| BitPackingLib | [unpack](BitPackingLib/unpack.md) | 3 proven |
| ChainlinkOM | [_getLatestAnswer](ChainlinkOM/_getLatestAnswer.md) | 4 proven |
| ChainlinkOM | [addOracle](ChainlinkOM/addOracle.md) | 3 proven |
| ChainlinkOM | [constructor](ChainlinkOM/constructor.md) | 2 proven |
| ChainlinkOM | [getRate](ChainlinkOM/getRate.md) | 3 proven |
| ChainlinkOM | [isActive](ChainlinkOM/isActive.md) | 2 proven |
| CreateProxyLib | [createProxy](CreateProxyLib/createProxy.md) | 3 proven |
| CreateProxyLib | [getProxyAddress](CreateProxyLib/getProxyAddress.md) | 1 proven |
| Creditor | [constructor_setRiskManager_setAccountVersion](Creditor/constructor_setRiskManager_setAccountVersion.md) | 4 proven |
| Creditor | [flashActionCallback](Creditor/flashActionCallback.md) | 4 proven |
| DefaultUniswapV4AM | [assetToUnderlyingAssets](DefaultUniswapV4AM/assetToUnderlyingAssets.md) | 1 proven |
| DefaultUniswapV4AM | [constructor](DefaultUniswapV4AM/constructor.md) | 2 proven |
| DefaultUniswapV4AM | [getRiskFactors](DefaultUniswapV4AM/getRiskFactors.md) | 3 proven |
| DefaultUniswapV4AM | [getValue](DefaultUniswapV4AM/getValue.md) | 9 proven |
| DefaultUniswapV4AM | [inherited](DefaultUniswapV4AM/inherited.md) | 8 proven |
| DefaultUniswapV4AM | [invariants](DefaultUniswapV4AM/invariants.md) | 9 proven |
| DefaultUniswapV4AM | [isAllowed](DefaultUniswapV4AM/isAllowed.md) | 2 proven |
| DefaultUniswapV4AM | [processDirectDeposit](DefaultUniswapV4AM/processDirectDeposit.md) | 3 proven |
| DefaultUniswapV4AM | [processIndirectDeposit](DefaultUniswapV4AM/processIndirectDeposit.md) | 4 proven |
| DefaultUniswapV4AM | [summaries](DefaultUniswapV4AM/summaries.md) | 11 proven |
| ERC20PrimaryAM | [addAsset](ERC20PrimaryAM/addAsset.md) | 4 proven |
| ERC20PrimaryAM | [constructor](ERC20PrimaryAM/constructor.md) | 1 proven |
| ERC20PrimaryAM | [inherited](ERC20PrimaryAM/inherited.md) | 11 proven |
| ERC20PrimaryAM | [isAllowed](ERC20PrimaryAM/isAllowed.md) | 1 proven |
| Emissions | [isMintable](Emissions/isMintable.md) | 2 proven |
| Emissions | [resolve](Emissions/resolve.md) | 4 proven |
| Factory | [approve_setApprovalForAll](Factory/approve_setApprovalForAll.md) | 2 proven |
| Factory | [blockAccountVersion](Factory/blockAccountVersion.md) | 1 proven |
| Factory | [changeGuardian](Factory/changeGuardian.md) | 1 proven |
| Factory | [constructor](Factory/constructor.md) | 1 proven |
| Factory | [createAccount](Factory/createAccount.md) | 5 proven |
| Factory | [getAccountAddress](Factory/getAccountAddress.md) | 1 proven |
| Factory | [invariants](Factory/invariants.md) | 4 proven |
| Factory | [isAccount_ownerOfAccount_allAccounts_accountIndex_allAccountsLength](Factory/isAccount_ownerOfAccount_allAccounts_accountIndex_allAccountsLength.md) | 1 proven |
| Factory | [ownerOf_balanceOf_getApproved_isApprovedForAll](Factory/ownerOf_balanceOf_getApproved_isApprovedForAll.md) | 1 proven |
| Factory | [owner_guardian_createPaused_pauseTimestamp_latestAccountVersion_versionRoot_accountVersionBlocked_versionInformation](Factory/owner_guardian_createPaused_pauseTimestamp_latestAccountVersion_versionRoot_accountVersionBlocked_versionInformation.md) | 1 proven |
| Factory | [pause_unpause](Factory/pause_unpause.md) | 3 proven |
| Factory | [safeTransferAccount](Factory/safeTransferAccount.md) | 3 proven |
| Factory | [safeTransferFrom](Factory/safeTransferFrom.md) | 4 proven |
| Factory | [setBaseURI](Factory/setBaseURI.md) | 1 proven |
| Factory | [setNewAccountInfo](Factory/setNewAccountInfo.md) | 2 proven |
| Factory | [supportsInterface](Factory/supportsInterface.md) | 1 proven |
| Factory | [tokenURI](Factory/tokenURI.md) | 2 proven |
| Factory | [transferFrom](Factory/transferFrom.md) | 3 proven |
| Factory | [transferOwnership](Factory/transferOwnership.md) | 1 proven |
| Factory | [upgradeAccountVersion](Factory/upgradeAccountVersion.md) | 4 proven |
| FactoryGuardian | [pause](FactoryGuardian/pause.md) | 2 proven |
| FactoryGuardian | [unpause](FactoryGuardian/unpause.md) | 3 proven |
| Metadex03CLAM | [assetToUnderlyingAssets](Metadex03CLAM/assetToUnderlyingAssets.md) | 1 proven |
| Metadex03CLAM | [constructor](Metadex03CLAM/constructor.md) | 2 proven |
| Metadex03CLAM | [getRiskFactors](Metadex03CLAM/getRiskFactors.md) | 3 proven |
| Metadex03CLAM | [getValue](Metadex03CLAM/getValue.md) | 8 proven |
| Metadex03CLAM | [inherited](Metadex03CLAM/inherited.md) | 5 proven |
| Metadex03CLAM | [invariants](Metadex03CLAM/invariants.md) | 9 proven |
| Metadex03CLAM | [isAllowed](Metadex03CLAM/isAllowed.md) | 2 proven |
| Metadex03CLAM | [processDirectDeposit](Metadex03CLAM/processDirectDeposit.md) | 4 proven |
| Metadex03CLAM | [processDirectWithdrawal](Metadex03CLAM/processDirectWithdrawal.md) | 3 proven |
| Metadex03CLAM | [processIndirectDeposit](Metadex03CLAM/processIndirectDeposit.md) | 5 proven |
| Metadex03CLAM | [processIndirectWithdrawal](Metadex03CLAM/processIndirectWithdrawal.md) | 2 proven |
| Metadex03CLAM | [setProtocol](Metadex03CLAM/setProtocol.md) | 2 proven |
| Metadex03PoolAM | [addAsset](Metadex03PoolAM/addAsset.md) | 5 proven |
| Metadex03PoolAM | [assetToInformation](Metadex03PoolAM/assetToInformation.md) | 1 proven |
| Metadex03PoolAM | [assetToUnderlyingAssets](Metadex03PoolAM/assetToUnderlyingAssets.md) | 1 proven |
| Metadex03PoolAM | [constructor](Metadex03PoolAM/constructor.md) | 2 proven |
| Metadex03PoolAM | [getRiskFactors](Metadex03PoolAM/getRiskFactors.md) | 2 proven |
| Metadex03PoolAM | [getValue](Metadex03PoolAM/getValue.md) | 7 proven, 1 open |
| Metadex03PoolAM | [inherited](Metadex03PoolAM/inherited.md) | 9 proven |
| Metadex03PoolAM | [invariants](Metadex03PoolAM/invariants.md) | 8 proven |
| Metadex03PoolAM | [isAllowed](Metadex03PoolAM/isAllowed.md) | 1 proven |
| Metadex03Staker | [constructor](Metadex03Staker/constructor.md) | 1 proven |
| Metadex03Staker | [deposit](Metadex03Staker/deposit.md) | 1 proven |
| Metadex03Staker | [emergencyWithdraw](Metadex03Staker/emergencyWithdraw.md) | 2 proven |
| Metadex03Staker | [initialize](Metadex03Staker/initialize.md) | 3 proven |
| NativeTokenAM | [addAsset](NativeTokenAM/addAsset.md) | 3 proven |
| NativeTokenAM | [constructor](NativeTokenAM/constructor.md) | 2 proven |
| NativeTokenAM | [inherited](NativeTokenAM/inherited.md) | 11 proven |
| NativeTokenAM | [isAllowed](NativeTokenAM/isAllowed.md) | 1 proven |
| PenaltyWindows | [isOpen](PenaltyWindows/isOpen.md) | 2 proven |
| Proxy | [constructor](Proxy/constructor.md) | 1 proven |
| Proxy | [receive_fallback](Proxy/receive_fallback.md) | 1 proven |
| RedStonePushOM | [inherited](RedStonePushOM/inherited.md) | 6 proven |
| ReentrancyGuard | [nonReentrant](ReentrancyGuard/nonReentrant.md) | 4 proven |
| Registry | [_convertValueInUsdToValueInNumeraire](Registry/_convertValueInUsdToValueInNumeraire.md) | 3 proven |
| Registry | [addAsset](Registry/addAsset.md) | 2 proven |
| Registry | [addAssetModule](Registry/addAssetModule.md) | 2 proven |
| Registry | [addOracle](Registry/addOracle.md) | 2 proven |
| Registry | [addOracleModule](Registry/addOracleModule.md) | 2 proven |
| Registry | [batchGetAssetTypes](Registry/batchGetAssetTypes.md) | 1 proven |
| Registry | [batchProcessDeposit](Registry/batchProcessDeposit.md) | 6 proven |
| Registry | [batchProcessWithdrawal](Registry/batchProcessWithdrawal.md) | 6 proven |
| Registry | [checkOracleSequence](Registry/checkOracleSequence.md) | 4 proven |
| Registry | [constructor](Registry/constructor.md) | 4 proven |
| Registry | [getCollateralValue](Registry/getCollateralValue.md) | 4 proven |
| Registry | [getLiquidationValue](Registry/getLiquidationValue.md) | 4 proven |
| Registry | [getRateInUsd](Registry/getRateInUsd.md) | 4 proven |
| Registry | [getRiskFactors](Registry/getRiskFactors.md) | 2 proven |
| Registry | [getTotalValue](Registry/getTotalValue.md) | 5 proven |
| Registry | [getUsdValueExposureToUnderlyingAssetAfterDeposit](Registry/getUsdValueExposureToUnderlyingAssetAfterDeposit.md) | 2 proven |
| Registry | [getUsdValueExposureToUnderlyingAssetAfterWithdrawal](Registry/getUsdValueExposureToUnderlyingAssetAfterWithdrawal.md) | 2 proven |
| Registry | [getValuesInNumeraire](Registry/getValuesInNumeraire.md) | 4 proven |
| Registry | [getValuesInUsd](Registry/getValuesInUsd.md) | 4 proven |
| Registry | [getValuesInUsdRecursive](Registry/getValuesInUsdRecursive.md) | 2 proven |
| Registry | [invariants](Registry/invariants.md) | 18 proven, 1 open |
| Registry | [isAllowed](Registry/isAllowed.md) | 2 proven |
| Registry | [setRiskParameters](Registry/setRiskParameters.md) | 2 proven |
| Registry | [setRiskParametersOfDerivedAM](Registry/setRiskParametersOfDerivedAM.md) | 2 proven |
| Registry | [setRiskParametersOfPrimaryAsset](Registry/setRiskParametersOfPrimaryAsset.md) | 2 proven |
| RegistryGuardian | [pause](RegistryGuardian/pause.md) | 2 proven |
| RegistryGuardian | [unpause](RegistryGuardian/unpause.md) | 5 proven |
| RegistryL2 | [_isSequencerDown](RegistryL2/_isSequencerDown.md) | 2 proven |
| RegistryL2 | [setSequencerUptimeOracle](RegistryL2/setSequencerUptimeOracle.md) | 3 proven |
| StakedMetadex03AM | [addAsset](StakedMetadex03AM/addAsset.md) | 2 proven |
| StakedMetadex03AM | [approve_setApprovalForAll](StakedMetadex03AM/approve_setApprovalForAll.md) | 2 proven |
| StakedMetadex03AM | [assetState_positionState_bookedSurplus_surplusRecipient_assetToGauge_totalStaked](StakedMetadex03AM/assetState_positionState_bookedSurplus_surplusRecipient_assetToGauge_totalStaked.md) | 1 proven |
| StakedMetadex03AM | [burn](StakedMetadex03AM/burn.md) | 1 proven |
| StakedMetadex03AM | [claimDeferredRewards](StakedMetadex03AM/claimDeferredRewards.md) | 3 proven |
| StakedMetadex03AM | [claimReward](StakedMetadex03AM/claimReward.md) | 5 proven |
| StakedMetadex03AM | [claimSurplus](StakedMetadex03AM/claimSurplus.md) | 3 proven |
| StakedMetadex03AM | [claimableSurplus](StakedMetadex03AM/claimableSurplus.md) | 1 proven |
| StakedMetadex03AM | [constructor](StakedMetadex03AM/constructor.md) | 4 proven |
| StakedMetadex03AM | [decreaseLiquidity](StakedMetadex03AM/decreaseLiquidity.md) | 5 proven |
| StakedMetadex03AM | [emergencyBurn](StakedMetadex03AM/emergencyBurn.md) | 4 proven |
| StakedMetadex03AM | [getRiskFactors](StakedMetadex03AM/getRiskFactors.md) | 2 proven |
| StakedMetadex03AM | [getStaker](StakedMetadex03AM/getStaker.md) | 2 proven |
| StakedMetadex03AM | [getValue](StakedMetadex03AM/getValue.md) | 5 proven |
| StakedMetadex03AM | [increaseLiquidity](StakedMetadex03AM/increaseLiquidity.md) | 4 proven |
| StakedMetadex03AM | [inherited](StakedMetadex03AM/inherited.md) | 10 proven |
| StakedMetadex03AM | [initialize](StakedMetadex03AM/initialize.md) | 2 proven |
| StakedMetadex03AM | [invariants](StakedMetadex03AM/invariants.md) | 19 proven |
| StakedMetadex03AM | [isAllowed](StakedMetadex03AM/isAllowed.md) | 1 proven |
| StakedMetadex03AM | [mint](StakedMetadex03AM/mint.md) | 4 proven |
| StakedMetadex03AM | [ownerOf_balanceOf_getApproved_isApprovedForAll](StakedMetadex03AM/ownerOf_balanceOf_getApproved_isApprovedForAll.md) | 3 proven |
| StakedMetadex03AM | [rewardOf](StakedMetadex03AM/rewardOf.md) | 3 proven |
| StakedMetadex03AM | [safeTransferFrom](StakedMetadex03AM/safeTransferFrom.md) | 2 proven |
| StakedMetadex03AM | [setBaseURI](StakedMetadex03AM/setBaseURI.md) | 1 proven |
| StakedMetadex03AM | [setSurplusRecipient](StakedMetadex03AM/setSurplusRecipient.md) | 1 proven |
| StakedMetadex03AM | [summaries](StakedMetadex03AM/summaries.md) | 3 proven |
| StakedMetadex03AM | [supportsInterface](StakedMetadex03AM/supportsInterface.md) | 1 proven |
| StakedMetadex03AM | [tokenURI](StakedMetadex03AM/tokenURI.md) | 2 proven |
| StakedMetadex03AM | [transferFrom](StakedMetadex03AM/transferFrom.md) | 2 proven |
| StakedMetadex03CLAM | [addGauge](StakedMetadex03CLAM/addGauge.md) | 2 proven |
| StakedMetadex03CLAM | [approve_setApprovalForAll](StakedMetadex03CLAM/approve_setApprovalForAll.md) | 2 proven |
| StakedMetadex03CLAM | [burn](StakedMetadex03CLAM/burn.md) | 5 proven |
| StakedMetadex03CLAM | [claimDeferredRewards](StakedMetadex03CLAM/claimDeferredRewards.md) | 2 proven |
| StakedMetadex03CLAM | [claimReward](StakedMetadex03CLAM/claimReward.md) | 5 proven |
| StakedMetadex03CLAM | [claimableSurplus_claimSurplus](StakedMetadex03CLAM/claimableSurplus_claimSurplus.md) | 3 proven |
| StakedMetadex03CLAM | [constructor](StakedMetadex03CLAM/constructor.md) | 4 proven |
| StakedMetadex03CLAM | [emergencyBurn](StakedMetadex03CLAM/emergencyBurn.md) | 3 proven |
| StakedMetadex03CLAM | [getValue](StakedMetadex03CLAM/getValue.md) | 8 proven |
| StakedMetadex03CLAM | [inherited](StakedMetadex03CLAM/inherited.md) | 11 proven |
| StakedMetadex03CLAM | [initialize](StakedMetadex03CLAM/initialize.md) | 2 proven |
| StakedMetadex03CLAM | [invariants](StakedMetadex03CLAM/invariants.md) | 17 proven |
| StakedMetadex03CLAM | [isAllowed](StakedMetadex03CLAM/isAllowed.md) | 1 proven |
| StakedMetadex03CLAM | [mint](StakedMetadex03CLAM/mint.md) | 6 proven |
| StakedMetadex03CLAM | [onERC721Received](StakedMetadex03CLAM/onERC721Received.md) | 1 proven |
| StakedMetadex03CLAM | [ownerOf_balanceOf_getApproved_isApprovedForAll](StakedMetadex03CLAM/ownerOf_balanceOf_getApproved_isApprovedForAll.md) | 1 proven |
| StakedMetadex03CLAM | [positionState_poolToGauge_surplusRecipient_assetToUnderlyingAssets](StakedMetadex03CLAM/positionState_poolToGauge_surplusRecipient_assetToUnderlyingAssets.md) | 2 proven |
| StakedMetadex03CLAM | [rewardOf](StakedMetadex03CLAM/rewardOf.md) | 3 proven |
| StakedMetadex03CLAM | [safeTransferFrom](StakedMetadex03CLAM/safeTransferFrom.md) | 2 proven |
| StakedMetadex03CLAM | [setBaseURI_tokenURI](StakedMetadex03CLAM/setBaseURI_tokenURI.md) | 3 proven |
| StakedMetadex03CLAM | [setSurplusRecipient](StakedMetadex03CLAM/setSurplusRecipient.md) | 2 proven |
| StakedMetadex03CLAM | [supportsInterface](StakedMetadex03CLAM/supportsInterface.md) | 1 proven |
| StakedMetadex03CLAM | [transferFrom](StakedMetadex03CLAM/transferFrom.md) | 2 proven |
| Strings | [toString](Strings/toString.md) | 2 proven |
| UniswapV3AM | [assetToUnderlyingAssets](UniswapV3AM/assetToUnderlyingAssets.md) | 1 proven |
| UniswapV3AM | [constructor](UniswapV3AM/constructor.md) | 2 proven |
| UniswapV3AM | [getRiskFactors](UniswapV3AM/getRiskFactors.md) | 3 proven |
| UniswapV3AM | [getValue](UniswapV3AM/getValue.md) | 8 proven |
| UniswapV3AM | [inherited](UniswapV3AM/inherited.md) | 5 proven |
| UniswapV3AM | [invariants](UniswapV3AM/invariants.md) | 9 proven |
| UniswapV3AM | [isAllowed](UniswapV3AM/isAllowed.md) | 2 proven |
| UniswapV3AM | [processDirectDeposit](UniswapV3AM/processDirectDeposit.md) | 4 proven |
| UniswapV3AM | [processDirectWithdrawal](UniswapV3AM/processDirectWithdrawal.md) | 3 proven |
| UniswapV3AM | [processIndirectDeposit](UniswapV3AM/processIndirectDeposit.md) | 5 proven |
| UniswapV3AM | [processIndirectWithdrawal](UniswapV3AM/processIndirectWithdrawal.md) | 2 proven |
| UniswapV3AM | [setProtocol](UniswapV3AM/setProtocol.md) | 2 proven |
| UniswapV4HooksRegistry | [addAssetModule](UniswapV4HooksRegistry/addAssetModule.md) | 2 proven |
| UniswapV4HooksRegistry | [addHooks](UniswapV4HooksRegistry/addHooks.md) | 2 proven |
| UniswapV4HooksRegistry | [constructor](UniswapV4HooksRegistry/constructor.md) | 2 proven |
| UniswapV4HooksRegistry | [getAssetModule](UniswapV4HooksRegistry/getAssetModule.md) | 3 proven |
| UniswapV4HooksRegistry | [getUsdValueExposureToUnderlyingAssetAfterDeposit](UniswapV4HooksRegistry/getUsdValueExposureToUnderlyingAssetAfterDeposit.md) | 2 proven |
| UniswapV4HooksRegistry | [getUsdValueExposureToUnderlyingAssetAfterWithdrawal](UniswapV4HooksRegistry/getUsdValueExposureToUnderlyingAssetAfterWithdrawal.md) | 2 proven |
| UniswapV4HooksRegistry | [getValue_getRiskFactors](UniswapV4HooksRegistry/getValue_getRiskFactors.md) | 2 proven |
| UniswapV4HooksRegistry | [getValuesInUsdRecursive_getRiskFactors](UniswapV4HooksRegistry/getValuesInUsdRecursive_getRiskFactors.md) | 1 proven |
| UniswapV4HooksRegistry | [inRegistry](UniswapV4HooksRegistry/inRegistry.md) | 1 proven |
| UniswapV4HooksRegistry | [inherited](UniswapV4HooksRegistry/inherited.md) | 2 proven |
| UniswapV4HooksRegistry | [invariants](UniswapV4HooksRegistry/invariants.md) | 7 proven |
| UniswapV4HooksRegistry | [isAllowed](UniswapV4HooksRegistry/isAllowed.md) | 2 proven |
| UniswapV4HooksRegistry | [isAssetModule_hooksToAssetModule](UniswapV4HooksRegistry/isAssetModule_hooksToAssetModule.md) | 1 proven |
| UniswapV4HooksRegistry | [processDirectDeposit](UniswapV4HooksRegistry/processDirectDeposit.md) | 3 proven |
| UniswapV4HooksRegistry | [processDirectWithdrawal](UniswapV4HooksRegistry/processDirectWithdrawal.md) | 3 proven |
| UniswapV4HooksRegistry | [processIndirectDeposit](UniswapV4HooksRegistry/processIndirectDeposit.md) | 3 proven |
| UniswapV4HooksRegistry | [processIndirectWithdrawal](UniswapV4HooksRegistry/processIndirectWithdrawal.md) | 3 proven |
| UniswapV4HooksRegistry | [setProtocol](UniswapV4HooksRegistry/setProtocol.md) | 2 proven |
| UniswapV4HooksRegistry | [setRiskParametersOfDerivedAM](UniswapV4HooksRegistry/setRiskParametersOfDerivedAM.md) | 2 proven |
| WrappedMetadex03AM | [_getFeeBalances](WrappedMetadex03AM/_getFeeBalances.md) | 5 proven |
| WrappedMetadex03AM | [addAsset](WrappedMetadex03AM/addAsset.md) | 2 proven |
| WrappedMetadex03AM | [approve_setApprovalForAll](WrappedMetadex03AM/approve_setApprovalForAll.md) | 2 proven |
| WrappedMetadex03AM | [claimFees](WrappedMetadex03AM/claimFees.md) | 4 proven |
| WrappedMetadex03AM | [constructor](WrappedMetadex03AM/constructor.md) | 1 proven |
| WrappedMetadex03AM | [decreaseLiquidity](WrappedMetadex03AM/decreaseLiquidity.md) | 6 proven |
| WrappedMetadex03AM | [feesOf](WrappedMetadex03AM/feesOf.md) | 4 proven |
| WrappedMetadex03AM | [getValue](WrappedMetadex03AM/getValue.md) | 7 proven |
| WrappedMetadex03AM | [increaseLiquidity](WrappedMetadex03AM/increaseLiquidity.md) | 3 proven |
| WrappedMetadex03AM | [inherited](WrappedMetadex03AM/inherited.md) | 11 proven |
| WrappedMetadex03AM | [initialize](WrappedMetadex03AM/initialize.md) | 2 proven |
| WrappedMetadex03AM | [invariants](WrappedMetadex03AM/invariants.md) | 12 proven |
| WrappedMetadex03AM | [isAllowed](WrappedMetadex03AM/isAllowed.md) | 1 proven |
| WrappedMetadex03AM | [mint](WrappedMetadex03AM/mint.md) | 4 proven |
| WrappedMetadex03AM | [ownerOf_balanceOf_getApproved_isApprovedForAll](WrappedMetadex03AM/ownerOf_balanceOf_getApproved_isApprovedForAll.md) | 1 proven |
| WrappedMetadex03AM | [poolState_positionState_totalWrapped_token0_token1](WrappedMetadex03AM/poolState_positionState_totalWrapped_token0_token1.md) | 1 proven |
| WrappedMetadex03AM | [safeTransferFrom](WrappedMetadex03AM/safeTransferFrom.md) | 2 proven |
| WrappedMetadex03AM | [setBaseURI_tokenURI](WrappedMetadex03AM/setBaseURI_tokenURI.md) | 3 proven |
| WrappedMetadex03AM | [skim](WrappedMetadex03AM/skim.md) | 2 proven |
| WrappedMetadex03AM | [supportsInterface](WrappedMetadex03AM/supportsInterface.md) | 1 proven |
| WrappedMetadex03AM | [transferFrom](WrappedMetadex03AM/transferFrom.md) | 2 proven |
