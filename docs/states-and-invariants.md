# States and invariants

The model the test suite is checked against. It covers `AccountV4`, `AccountV5`, `Factory`, `AccountsGuard`, `RegistryL1`, `RegistryL2`, the guardians, the oracle modules, the libraries, the primary asset modules, and the Uniswap V3, Uniswap V4 and Metadex asset modules with the abstracts they inherit.

`RegistryL1` and `RegistryL2` share one model. `RegistryL2` adds the sequencer states.

## 1. States

### 1.1 AccountV5

| Variable | Regimes |
|---|---|
| `creditor` | none, set |
| Open position at the creditor | zero, non-zero |
| `minimumMargin` | zero, non-zero. Fixed when the margin account is opened |
| Health | no open position; collateral value at or above the used margin; collateral value below the used margin with the liquidation value at or above it; liquidation value below the used margin |
| `inAuction` | false, true |
| `numeraire` | none (values in USD, 18 decimals), a token of 0 to 18 decimals |
| `registry` | the registry of the latest version, an older one |
| Stored assets | 0, 1, 2 to 14, 15 (`ASSET_LIMIT`), and per type (ERC20, ERC721, ERC1155) none, one, several |
| ERC721 and ERC1155 entries | distinct addresses, one address with several ids |
| Position of a withdrawn asset in its array | only entry, first, middle, last |
| Real balance against stored balance | equal, larger (tokens sent straight to the account) |
| `lastActionTimestamp` | at most 5 minutes ago, longer ago |
| `approvedCreditor[owner]` | none, the current creditor, another creditor |
| `isAssetManager[owner][manager]` | false, true, set by an earlier owner |
| Merkl operator of the account | disabled, enabled |

### 1.2 AccountV4

An account without margin. It stores no assets: what it holds is what the tokens report.

| Variable | Regimes |
|---|---|
| `creditor`, `inAuction` | none and false |
| State left by an earlier version, read once by `upgradeHook` | empty, stored assets of each type, a creditor set, in auction |
| Native balance | zero, non-zero |
| `lastActionTimestamp`, `isAssetManager`, Merkl operator | as in `AccountV5` |

### 1.3 AccountsGuard

| Variable | Regimes |
|---|---|
| `paused` | false, true |
| `account` (transient) | none, the caller, another account |

### 1.4 Factory

| Variable | Regimes |
|---|---|
| `latestAccountVersion` | zero, non-zero |
| Requested version | zero (the latest), existing, blocked, above the latest |
| `versionRoot` and proof | the pair (current version, new version) allowed, not allowed |
| `createPaused` | false, true |
| Recipient of an account | an address without code, a contract that accepts ERC721, a contract that refuses it, the account itself, the zero address |

### 1.5 Registry

| Variable | Regimes |
|---|---|
| Asset | unknown, added |
| `withdrawPaused`, `depositPaused` | the four combinations |
| Time since `pauseTimestamp` | at most 1,440 minutes, more than 1,440 and at most 1,441 minutes, more than 1,441 minutes |
| `minUsdValue` of a creditor | zero, below the value of an asset, above it |
| `maxRecursiveCalls` of a creditor | zero, below the calls a deposit makes, equal, above |
| Sequencer oracle (`RegistryL2`) | reverts, up for longer than `gracePeriod`, up within `gracePeriod`, down |

### 1.6 Oracles

| Variable | Regimes |
|---|---|
| Latest round | the call reverts, `roundId` zero, answer negative, answer zero, answer positive |
| `updatedAt` | older than `cutOffTime`, exactly `cutOffTime` ago, within it, in the future |
| Decimals | 0 to 18, above 18 |
| Oracle sequence | length 0, 1, 2, 3, each oracle read base to quote or quote to base, last asset USD or not, neighbouring assets equal or not |

### 1.7 Primary asset modules

| Variable | Regimes |
|---|---|
| Exposure of a creditor to an asset | zero, below `maxExposure`, one below it, at or above it after `maxExposure` was lowered |
| `maxExposure` | zero, `type(uint112).max`, between |
| `collateralFactor`, `liquidationFactor` | zero, equal, collateral below liquidation, 10,000 |
| Oracle sequence of the asset | active, inactive |
| `assetUnit` | 1 to 1e18 |

### 1.8 Derived asset modules

| Variable | Regimes |
|---|---|
| Exposure of a creditor to an asset | zero, non-zero, up to `type(uint112).max` |
| Exposure of an asset to its underlying assets since the last sync | equal, larger, smaller, moved from one underlying asset to the other |
| USD exposure of an asset since the last sync | equal, larger, smaller |
| USD exposure of a creditor to the protocol | below `maxUsdExposureProtocol`, one below it, at or above it after it was lowered or after prices moved |
| Underlying asset | a primary asset, a derived asset |
| `riskFactor` | zero, between, 10,000 |

### 1.9 Concentrated liquidity modules

`UniswapV3AM`, `Metadex03CLAM` (which inherits `SlipstreamAM`), and `DefaultUniswapV4AM` behind the `UniswapV4HooksRegistry`.

| Variable | Regimes |
|---|---|
| Position id | never minted, burned, at most `type(uint96).max`, above it |
| Liquidity | zero, non-zero |
| Liquidity at the position manager since the deposit (V3, Metadex) | equal, raised by someone else |
| Trusted price against the range | below, inside, above |
| Pool price against the range | below, inside, above |
| Pool price against the trusted price | equal, moved |
| Fees of each token | zero, below the cap, above it. The two tokens can differ |
| Fee growth since the last update | zero, positive, wrapped past `type(uint256).max` |
| Fees already owed (V3, Metadex) | zero, non-zero |
| Price of an underlying token | zero, non-zero. A V4 position with a zero price of either token has no value: the call reverts |
| Underlying tokens | both allowed, one not allowed, the native token (V4) |
| Hooks of the pool (V4) | none, without a remove flag, `BEFORE_REMOVE_LIQUIDITY`, `AFTER_REMOVE_LIQUIDITY`, both |
| Module of hooks with a remove flag (V4) | none, added |

### 1.10 Metadex03PoolAM

It inherits `AerodromePoolAM`.

| Variable | Regimes |
|---|---|
| Pool | of the stable factory, of the volatile factory, of neither |
| `POOL_TYPE` | `V2_STABLE`, `V2_VOLATILE`, another value |
| Decimals of the tokens | equal, different, 18, below 18 |
| Reserves against the trusted price | balanced, moved to either side |
| Price of an underlying token | zero, non-zero |
| Trusted prices of a stable pool | equal, token 0 lower, token 1 lower, so far apart that the ratio of the reserves rounds to zero |

### 1.11 WrappedMetadex03AM

It inherits `WrappedAerodromeAM`.

| Variable | Regimes |
|---|---|
| Pool | not added, added |
| Position | never minted, live, burned |
| `totalWrapped` of the pool | zero, one position, several positions |
| Fees of the pool since the last claim | zero, non-zero, for each token |
| Fees stored for the position | zero, non-zero |
| Fee counters per unit of liquidity | rising, wrapped past `type(uint128).max` |
| Growth of these counters since the last interaction of a position | zero, below 2^128, 2^128 and more |
| Balance of the module in the pool token | `totalWrapped`, larger (tokens sent straight to the module) |
| Pools of the module | one, several that share a token |

### 1.12 Staked Metadex modules

`StakedMetadex03AM` (which inherits `StakingAM`) gives every position its own `Metadex03Staker`. `StakedMetadex03CLAM` (which inherits `StakedSlipstreamAM`) stakes every position itself.

| Variable | Regimes |
|---|---|
| Chain | root (a claim redeems the receipt token), leaf (a claim pays the receipt token) |
| Status of the chain | Active or Sunset (emissions are minted), None, Paused or Suspended (minting reverts) |
| Position | never minted, live, burned, burned through `emergencyBurn` |
| Stake of other positions in the same gauge | zero, non-zero |
| Emissions earned by the position | zero, non-zero |
| Emissions the gauge deferred | zero, non-zero. Per position in `StakedMetadex03AM`, one amount for all positions in `StakedMetadex03CLAM` |
| Amount the root handler holds for the module | zero, non-zero. One amount for all gauges |
| Claimed amount plus that hold (root) | below `MIN_REDEEM_AMOUNT`, equal, above |
| Penalty of the gauge | not set, window open, window passed |
| Reward stored for a position (`StakedMetadex03AM`) | zero, non-zero |
| Reward tokens sent straight to the module | zero, non-zero |
| Stake sent to a staker by someone else (`StakedMetadex03AM`) | zero, non-zero |
| `emergencyWithdrawEnabled` of the gauge factory | false, true |
| Gauge of a pool | none, set, replaced while positions are staked in the old one (`StakedMetadex03CLAM`; a `CLPool` accepts a gauge only once, so the tests write this state to storage) |
| Position price range (`StakedMetadex03CLAM`) | the pool price below, inside, above |
| Reward token (`StakedMetadex03CLAM`) | not a token of the pool, token 0, token 1 |
| Last settlement of the pool (`StakedMetadex03CLAM`) | in an earlier timestamp, in this one with its emissions, in this one by an emergency withdrawal |

## 2. Actors

| Actor | Acts on |
|---|---|
| Account owner | its accounts, through the account and the factory |
| Asset manager | flash actions of accounts whose current owner has set it |
| Creditor | the open position, flash actions, opening and closing the margin account |
| Approved creditor | one flash action that moves the account from its current creditor |
| Liquidator | the auction of an account |
| Factory | initialisation, upgrade and ownership of accounts |
| Owner of the protocol contracts | versions, asset modules, oracle modules, assets, oracle sequences, unpausing |
| Guardian | pausing |
| Risk manager of a creditor | caps, factors, `minUsdValue`, `maxRecursiveCalls`, `gracePeriod` |
| Oracles | prices, stale and broken rounds, the sequencer status |
| Users of the same pools and gauges | pool price, liquidity, fees, stake and rewards |
| Governance of the external protocols | gauges, penalty, emergency and fee settings, the status of the chain, hooks |
| Position owner | its wrapped and staked positions |
| Surplus recipient | the reward tokens no position is owed |
| Donor | tokens sent straight to accounts and modules |
| Stranger | every function that is not its own |

## 3. Transitions

### 3.1 Accounts

| Transition | Caller | Starts from | Leads to |
|---|---|---|---|
| `Factory.createAccount` | anyone | creation not paused, version not blocked | an account without assets, with or without a creditor |
| `Factory.upgradeAccountVersion` | account owner | not in auction, pair in `versionRoot`. For a new registry, the account has a numeraire and the new registry knows it | the implementation and registry of the new version |
| `Factory.safeTransferFrom`, `transferFrom` | account owner or approved | not in auction, more than 5 minutes after `lastActionTimestamp` | a new owner, earlier managers without rights |
| `setNumeraire` | owner | no creditor | another numeraire |
| `openMarginAccount` | owner | not in auction, another creditor or none, no open position there. A creditor in USD only when the account has no numeraire yet | exposures moved to the new creditor, its numeraire, liquidator and minimum margin |
| `closeMarginAccount` | owner | not in auction, creditor set, no open position | no creditor, no liquidator, minimum margin zero, exposures removed |
| `setApprovedCreditor`, `removeAssetManager` | anyone, for themselves | any | the caller's own entry |
| `setAssetManagers`, `setMerklOperators`, `removeMerklOperator` | owner | any | the owner's managers, the account's operators |
| `deposit` | owner | not in auction | stored balances and exposures up |
| `withdraw` | owner | not in auction, healthy afterwards | stored balances and exposures down |
| `skim` | owner | any | the surplus over the stored balances leaves |
| `flashAction` | owner, asset manager | not in auction, healthy afterwards | any mix of stored assets the action target returns |
| `increaseOpenPosition` | creditor | not in auction, healthy with the new position | larger open position |
| `flashActionByCreditor` | creditor, approved creditor | not in auction, healthy afterwards | as `flashAction`, with the approved creditor as the new creditor |

### 3.2 Auctions

| Transition | Caller | Starts from | Leads to |
|---|---|---|---|
| `startLiquidation` | liquidator | open position non-zero, every asset priced, liquidation value below the used margin. Here each asset is rounded down to a unit of the numeraire, in `isAccountLiquidatable` only the sum is | in auction |
| `auctionBid` | liquidator | registry withdrawals open | stored balances and exposures down, amounts capped at the stored balance |
| `auctionBoughtIn` | liquidator | any | the creditor's recipient owns the account and its NFT |
| `endAuction` | liquidator | any | not in auction |

### 3.3 Protocol contracts

| Transition | Caller | Starts from | Leads to |
|---|---|---|---|
| `Factory.setNewAccountInfo` | owner | matching version, factory and registry | `latestAccountVersion` up by one, a new `versionRoot` |
| `Factory.blockAccountVersion` | owner | existing version | the version is blocked for good |
| `Factory.pause`, `AccountsGuard.pause` | guardian | any, not paused | creation paused, account actions paused |
| `Registry.pause` | guardian | more than 1,441 minutes after the last pause | deposits and withdrawals paused |
| `Registry.unpause()` | anyone | more than 1,440 minutes after the last pause | withdrawals open |
| `unpause` with flags, `AccountsGuard.setPauseFlag` | owner | any | the given flags open. Only `setPauseFlag` can also pause |
| `addAssetModule`, `addOracleModule`, `addAsset`, `addOracle` | owner, module | not added before | added for good |
| `setOracles` | owner | the current sequence is broken | a working sequence |
| `setSequencerUptimeOracle` | owner | the current oracle reverts | an oracle that answers |
| `setRiskParameters` and variants | risk manager | any | new caps and factors, stored exposures unchanged |

### 3.4 Position modules

| Transition | Caller | Starts from | Leads to |
|---|---|---|---|
| `UniswapV4HooksRegistry.addAssetModule`, `addHooks` | owner, module | not added before | added for good |
| `Metadex03PoolAM.addAsset` | owner | a pool of a known factory with allowed tokens | the pool can be deposited |
| `WrappedMetadex03AM.addAsset`, `StakedMetadex03AM.addAsset` | anyone | an allowed pool, with a gauge of a known factory for the staked module | the pool can be wrapped or staked |
| `StakedMetadex03CLAM.addGauge` | owner | a gauge of the known factory with allowed tokens | new positions of the pool use this gauge, staked positions keep theirs |
| `mint` | anyone | the pool added, a non-zero amount or liquidity | a position owned by the caller. The fees of a minted concentrated liquidity position go to the caller |
| `increaseLiquidity` | position owner | for `StakedMetadex03AM` no open penalty window, and emissions are minted or none are due | larger position, its reward stored |
| `decreaseLiquidity`, `burn` | position owner | any | the stake and the rewards or fees go to the owner. When minting reverts, the gauge defers the emissions |
| `claimReward` | position owner | emissions are minted or none are due, no open penalty window for `StakedMetadex03AM` | the reward goes to the owner |
| `claimFees` | position owner | any | the fees go to the owner |
| `emergencyBurn` | position owner | `emergencyWithdrawEnabled` | the stake goes to the owner without the unclaimed emissions |
| `claimDeferredRewards` | anyone | a gauge of the module; for `StakedMetadex03AM` a position without an owner | the deferred emissions go to the surplus recipient |
| `claimSurplus` | surplus recipient | any | every reward token that is not owed to a position leaves |
| `setSurplusRecipient` | owner | not the zero address, not the module | another recipient |
| `skim` (`WrappedMetadex03AM`) | owner | the pool added | pool tokens above `totalWrapped` leave |

### 3.5 Outside world

| Transition | Effect |
|---|---|
| A price moves | the health of every account that holds the asset, the USD exposure at the next sync |
| An oracle goes stale or reverts | every valuation that reads it reverts. The asset can still be deposited |
| The price of a numeraire goes to zero | every valuation in that numeraire reverts |
| The sequencer goes down and comes back | account values revert, until the `gracePeriod` of the creditor after it is up |
| Tokens are sent to an account | the real balance rises, the stored balance does not |
| A swap in a pool of a deposited position | the pool price, the reserves and the fees move. The trusted value of the principal does not |
| Someone adds liquidity to a deposited V3 or Metadex position | the liquidity at the position manager rises, the valued liquidity does not |
| Someone stakes or unstakes in the same gauge | the emissions per second of every other position |
| Someone deposits into the gauge for a staker | the stake at the gauge rises above the position's own, its penalty window restarts |
| The chain is suspended and resumed | claims revert, withdrawals defer their emissions, until it is active again |
| The penalty or the emergency setting of a gauge changes | claims of `StakedMetadex03AM` revert or not, `emergencyBurn` works or not |
| Reward tokens are sent to a module | the claimable surplus rises |
| Time passes | the cool-down of an account and of the registry pause end, rounds go stale |

## 4. Invariants

### 4.1 Accounts

| Invariant | Statement |
|---|---|
| Asset limit | An `AccountV5` stores at most `ASSET_LIMIT` assets |
| Stored once | An ERC20 has a stored balance if and only if it is in `erc20Stored`, once. The same holds per address and id for ERC1155. No ERC721 is stored twice |
| Custody | The account holds at least its stored balance of every ERC20 and ERC1155, and owns every stored ERC721 |
| One owner | `owner` of an account equals the owner of its NFT at the factory |
| No position without a creditor | Without a creditor, `liquidator` is the zero address, `minimumMargin` is zero and the account is not in auction |
| Healthy after every action | `withdraw`, `flashAction`, `flashActionByCreditor` and `increaseOpenPosition` leave an account with an open position with a collateral value of at least the used margin, at the prices the call ran at. `deposit` never lowers the collateral value |
| Frozen in auction | During an auction the stored assets, the creditor and the owner change only through the liquidator |
| Cool-down | The owner of an account changes only when more than 5 minutes have passed since `lastActionTimestamp`, except through `auctionBoughtIn` |
| Managers follow the owner | An asset manager acts only on accounts whose current owner has set it |
| Guard released | Between transactions no account holds the `AccountsGuard` |
| Paused | While the `AccountsGuard` is paused, nothing is deposited, no flash action runs and no creditor increases an open position. `withdraw`, `closeMarginAccount` and the auction functions stay open |

### 4.2 Factory

| Invariant | Statement |
|---|---|
| One NFT per account | `accountIndex[allAccounts[i]] == i + 1`, every id has an owner, and the NFT balances sum to `allAccountsLength()` |
| Versions | Every version from 1 to `latestAccountVersion` has an implementation of that version and a registry of this factory |
| Version of an account | The implementation of an account is the one of its `ACCOUNT_VERSION`, and that version is at most `latestAccountVersion` |
| Blocked for good | A blocked version stays blocked, and no account is created with it or upgraded to it |

### 4.3 Registry and exposures

| Invariant | Statement |
|---|---|
| Exposure is what accounts hold | The exposure of a creditor to a primary asset equals the stored balances of its accounts in that asset plus the last synced exposure of every derived asset to it |
| USD exposure adds up | The USD exposure of a creditor to a protocol equals the sum of the last synced USD exposures of its assets |
| Caps | After a deposit, the exposure to each asset is below `maxExposure` and the USD exposure to each protocol is below `maxUsdExposureProtocol` |
| Withdrawals never blocked by caps | No value of `maxExposure`, `maxUsdExposureProtocol` or `maxRecursiveCalls` makes a withdrawal revert. The exposures themselves fit in a `uint112`, or the withdrawal reverts |
| Round trip | When a creditor's last account with an asset withdraws it or leaves, the exposures of that asset are zero |
| Factors | `collateralFactor <= liquidationFactor <= 10,000` and `riskFactor <= 10,000` |
| Order of values | Collateral value <= liquidation value <= total value, in every numeraire |
| Sum of parts | The total value in USD equals the sum of the values of the assets, each minus `minUsdValue` down to zero |
| Append only | Modules, assets and oracles are never removed, and an asset or oracle keeps its module and type |
| Working sequence | A sequence is replaced only when it is broken, by one that is active and ends in USD |
| Withdrawals reopen | 1,440 minutes after a pause anyone can reopen withdrawals, for at least one minute before the guardian can pause again |
| Sequencer | On `RegistryL2`, every account value reverts while the sequencer is down and within the `gracePeriod` of the creditor after it is up. An account without an open position can still deposit and withdraw |

### 4.4 Concentrated liquidity and pool modules

| Invariant | Statement |
|---|---|
| Value at the trusted price | At trusted prices, the principal of a position or a pool share is worth at most what the same liquidity is worth at any pool price, up to rounding |
| Pool price has no effect | For the same liquidity, supply and invariant `k`, the principal amounts do not change when the pool price moves |
| Fee cap | The counted fees of a V3 or Metadex position are at most the principal, per token. Those of a V4 position are at most the value of the whole principal, per token |
| Liquidity of the deposit | A deposited V3 or Metadex position is valued with its liquidity at the deposit. The stored liquidity is non-zero only while the position is deposited |
| Lowest factor | The factors of a position are the lowest of its two tokens, times the `riskFactor` of the module |
| Hooks | A V4 position in a pool with a remove flag is accepted only through the module its hooks were added by. Every other position goes to the default module |
| Same answer | A call through the `UniswapV4HooksRegistry` gives the result of the module it forwards to, and the registry itself has no exposure |

### 4.5 Wrapped positions

| Invariant | Statement |
|---|---|
| Stake adds up | `totalWrapped` of a pool equals the sum of `amountWrapped` of its positions, and the module holds at least that much of a pool token that is no fee token of another added pool |
| Fees are covered | For every token that is not itself an added pool, the module holds or can claim at least the sum of `feesOf` of all positions, over all pools with that token |
| View equals claim | While the fees per unit of liquidity since the last interaction are below 2^128, `claimFees` pays what `feesOf` returned before it in the same block, and at most the share of the position in the fees of pool tokens sent to the module on top |
| No fees from before | A new position has no fees, and added liquidity earns none from before it was added |

### 4.6 Staked positions

| Invariant | Statement |
|---|---|
| Stake adds up | `totalStaked` of a pool equals the sum of `amountStaked` of its positions. The staker of a position has at least `amountStaked` in the gauge |
| Custody | The gauge of a live `StakedMetadex03CLAM` position holds its token id for the module, and the liquidity of that token equals the stored liquidity |
| Reward balance adds up | `StakedMetadex03AM` holds at least `lastRewardBalance`, which equals `bookedSurplus` plus the sum of the rewards stored for positions |
| Nothing owed between calls | `StakedMetadex03CLAM` stores no rewards: its whole reward balance is surplus |
| Surplus is what is not owed | `claimableSurplus` equals the reward balance minus the rewards stored for positions |
| Own rewards only | A position is paid at most the emissions its own stake earned, after penalty and referral. Deferred emissions, amounts released by the root handler and donations go to the surplus recipient |
| Conservation | The reward tokens a module received equal those paid to position owners, those paid to the surplus recipient and its balance |
| View against claim | When `claimReward` succeeds, it pays what `rewardOf` returned before it in the same block, except in `StakedMetadex03CLAM` in the timestamp of an emergency withdrawal from the pool |
| Rewards not valued | A `StakedMetadex03AM` and a `StakedMetadex03CLAM` position are valued without their rewards |
| No penalty on a claim | `claimReward` and `increaseLiquidity` of `StakedMetadex03AM` never lose emissions to a penalty: they revert while the window is open |
| Exit stays open | The owner can burn a live position in every status of the chain and with an open penalty window. With `emergencyWithdrawEnabled`, `emergencyBurn` works even when every call to the voter reverts |

### 4.7 Authorisation

| Invariant | Statement |
|---|---|
| Roles | A value behind a role changes only through a call of its holder. Every call of a stranger reverts |

## 5. Coverage

The fuzz test of every function and state combination, and the test and the proof of every invariant.

The ERC721 functions of `WrappedMetadex03AM`, `StakedMetadex03AM` and `StakedMetadex03CLAM` are those of solmate. Their reverts are not fuzzed: [proofs](proofs/README.md) has a table per function and contract.

### 5.1 Account

A row holds for `AccountV4` and `AccountV5`, unless it starts with one of them.

| Function | Regime combination | Test |
|---|---|---|
| `initialize` | caller not the factory | `testFuzz_Revert_initialize_NotFactory` |
| `initialize` | guard paused | `testFuzz_Revert_initialize_Paused` |
| `initialize` | guard held by another account | `testFuzz_Revert_initialize_Reentered` |
| `initialize` | registry is the zero address | `testFuzz_Revert_initialize_InvalidRegistry` |
| `initialize` | V4: creditor argument ignored, owner and registry stored | `testFuzz_Success_initialize` |
| `initialize` | V5: no creditor | `testFuzz_Success_initialize_WithoutCreditor` |
| `initialize` | V5: creditor with a token numeraire | `testFuzz_Success_initialize_WithCreditor` |
| `initialize` | V5: creditor in USD | `testFuzz_Success_initialize_WithCreditor_Usd` |
| `initialize` | V5: creditor refuses the account version | `testFuzz_Revert_initialize_InvalidAccountVersion` |
| `initialize` | V5: creditor numeraire unknown to the registry | `testFuzz_Revert_initialize_NumeraireNotFound` |
| `upgradeAccount` | caller not the factory | `testFuzz_Revert_upgradeAccount_NonFactory` |
| `upgradeAccount` | guard held by another account | `testFuzz_Revert_upgradeAccount_Reentered` |
| `upgradeAccount` | guard paused, upgrade allowed; V5: no creditor | `testFuzz_Success_upgradeAccount_Paused` |
| `upgradeAccount` | success, implementation switched and cool-down restarted; V5: creditor set and accepts the new version | `testFuzz_Success_upgradeAccountVersion` |
| `upgradeAccount` | V5: account in auction | `testFuzz_Revert_upgradeAccount_NotDuringAuction`, `testFuzz_Revert_upgradeAccountVersion_InAuction` |
| `upgradeAccount` | V5: creditor set and refuses the new version | `testFuzz_Revert_upgradeAccount_InvalidAccountVersion` |
| `upgradeAccount` | V5: new registry does not know the token numeraire | `testFuzz_Revert_upgradeAccount_InvalidRegistry` |
| `upgradeAccount` | V5: new registry knows the token numeraire | `testFuzz_Success_upgradeAccount_NewRegistry` |
| `upgradeAccount` | V5: new registry, account without numeraire | `testFuzz_Revert_upgradeAccount_InvalidRegistry_NoNumeraire` |
| `upgradeHook` | V5: called by the account during an upgrade to version 5 | `testFuzz_Success_upgradeAccountVersion_ToVersion5`, `testFuzz_Success_upgradeAccountVersion` |
| `upgradeHook` | V4: caller not the account | `testFuzz_Revert_upgradeHook_NonSelf` |
| `upgradeHook` | V4: registry is the zero address | `testFuzz_Revert_upgradeHook_InvalidRegistry` |
| `upgradeHook` | V4: creditor left by the earlier version | `testFuzz_Revert_upgradeHook_CreditorSet` |
| `upgradeHook` | V4: auction left by the earlier version | `testFuzz_Revert_upgradeHook_AuctionOngoing` |
| `upgradeHook` | V4: liquidator, minimum margin and numeraire left over, no stored assets | `testFuzz_Success_upgradeHook_MarginAccountState` |
| `upgradeHook` | V4: one stored asset of each type left over | `testFuzz_Success_upgradeHook` |
| `upgradeHook` | V4: several stored assets of one type left over | `testFuzz_Success_upgradeHook_MultipleAssets` |
| `setNumeraire` | V5: caller not the owner | `testFuzz_Revert_setNumeraire_NonAuthorized` |
| `setNumeraire` | V5: guard paused | `testFuzz_Revert_setNumeraire_Paused` |
| `setNumeraire` | V5: guard held by another account | `testFuzz_Revert_setNumeraire_Reentered` |
| `setNumeraire` | V5: creditor set | `testFuzz_Revert_setNumeraire_CreditorSet` |
| `setNumeraire` | V5: token unknown to the registry | `testFuzz_Revert_setNumeraire_NumeraireNotFound` |
| `setNumeraire` | V5: token known to the registry | `testFuzz_Success_setNumeraire` |
| `setNumeraire` | V5: zero address as numeraire | `testFuzz_Revert_setNumeraire_ZeroAddress` |
| `openMarginAccount` | V5: caller not the owner | `testFuzz_Revert_openMarginAccount_NotOwner` |
| `openMarginAccount` | V5: guard paused | `testFuzz_Revert_openMarginAccount_Paused` |
| `openMarginAccount` | V5: guard held by another account | `testFuzz_Revert_openeMarginAccount_Reentered` |
| `openMarginAccount` | V5: account in auction | `testFuzz_Revert_openeMarginAccount_NotDuringAuction` |
| `openMarginAccount` | V5: creditor already the current one | `testFuzz_Revert_openMarginAccount_AlreadySet` |
| `openMarginAccount` | V5: zero creditor while none set | `testFuzz_Revert_openMarginAccount_AlreadySet_NoCreditor` |
| `openMarginAccount` | V5: zero creditor while one is set | `testFuzz_Revert_openMarginAccount_ZeroCreditor` |
| `openMarginAccount` | V5: no earlier creditor, stored ERC20 | `testFuzz_Success_openMarginAccount_FromNoCreditor` |
| `openMarginAccount` | V5: from another creditor without open position, stored ERC20 | `testFuzz_Success_openMarginAccount_FromDifferentCreditor` |
| `openMarginAccount` | V5: from another creditor with open position | `testFuzz_Revert_openMarginAccount_OpenPosition` |
| `openMarginAccount` | V5: stored ERC721 and ERC1155 move to the new creditor | `testFuzz_Success_openMarginAccount_AllAssetTypes` |
| `openMarginAccount` | V5: stored assets above the new creditor's exposure cap; creditor in USD, account without numeraire | `testFuzz_Revert_openMarginAccount_ExposureNotInLimits` |
| `openMarginAccount` | V5: creditor refuses the account version | `testFuzz_Revert_openMarginAccount_InvalidAccountVersion` |
| `openMarginAccount` | V5: creditor numeraire unknown to the registry | `testFuzz_Revert_openMarginAccount_NumeraireNotFound` |
| `openMarginAccount` | V5: creditor numeraire differs from the account's | `testFuzz_Success_openMarginAccount_DifferentNumeraire` |
| `openMarginAccount` | V5: creditor numeraire equals the account's | `testFuzz_Success_openMarginAccount_SameNumeraire` |
| `openMarginAccount` | V5: creditor in USD, account with a token numeraire | `testFuzz_Revert_openMarginAccount_NumeraireNotFound_Usd` |
| `openMarginAccount` | V5: no earlier creditor, only registry withdrawals paused | `testFuzz_Success_openMarginAccount_FromNoCreditor_WithdrawalsPaused` |
| `closeMarginAccount` | V5: caller not the owner | `testFuzz_Revert_closeMarginAccount_NonOwner` |
| `closeMarginAccount` | V5: guard held by another account | `testFuzz_Revert_closeMarginAccount_Reentered` |
| `closeMarginAccount` | V5: account in auction | `testFuzz_Revert_closeMarginAccount_NotDuringAuction` |
| `closeMarginAccount` | V5: no creditor | `testFuzz_Revert_closeMarginAccount_NonSetMarginAccount` |
| `closeMarginAccount` | V5: open position | `testFuzz_Revert_closeMarginAccount_OpenPosition` |
| `closeMarginAccount` | V5: no open position, stored ERC20 exposure removed | `testFuzz_Success_closeMarginAccount` |
| `closeMarginAccount` | V5: stored ERC721 and ERC1155 exposure removed | `testFuzz_Success_closeMarginAccount_AllAssetTypes` |
| `closeMarginAccount` | V5: guard paused, closing allowed | `testFuzz_Success_closeMarginAccount_Paused` |
| `setApprovedCreditor` | V5: guard paused | `testFuzz_Revert_setApprovedCreditor_Paused` |
| `setApprovedCreditor` | V5: guard held by another account | `testFuzz_Revert_setApprovedCreditor_Reentered` |
| `setApprovedCreditor` | V5: any caller sets its own entry | `testFuzz_Success_setApprovedCreditor` |
| `startLiquidation` | V5: caller not the liquidator | `testFuzz_Revert_startLiquidation_NonLiquidator` |
| `startLiquidation` | V5: guard held by another account | `testFuzz_Revert_startLiquidation_Reentered` |
| `startLiquidation` | V5: guard paused, liquidation allowed | `testFuzz_Success_startLiquidation_Paused` |
| `startLiquidation` | V5: stale oracle for a stored asset | `testFuzz_Revert_startLiquidation_InactiveOracle` |
| `startLiquidation` | V5: creditor reverts | `testFuzz_Revert_startLiquidation_CreditorReverts` |
| `startLiquidation` | V5: open position zero | `testFuzz_Revert_startLiquidation_notLiquidatable_zeroOpenDebt` |
| `startLiquidation` | V5: liquidation value at or above the used margin | `testFuzz_Revert_startLiquidation_notLiquidatable_usedMarginSmallerThanLiquidationValue` |
| `startLiquidation` | V5: liquidation value below the used margin, stored ERC20 | `testFuzz_Success_startLiquidation` |
| `startLiquidation` | V5: stored ERC721 and ERC1155 returned to the liquidator | `testFuzz_Success_startLiquidation_AllAssetTypes` |
| `auctionBid` | V5: caller not the liquidator | `testFuzz_Revert_auctionBid_NonLiquidator` |
| `auctionBid` | V5: guard held by another account | `testFuzz_Revert_auctionBid_Reentered` |
| `auctionBid` | V5: guard paused, bid allowed | `testFuzz_Success_auctionBid_Paused` |
| `auctionBid` | V5: registry withdrawals paused | `testFuzz_Revert_auctionBid_Paused` |
| `auctionBid` | V5: id array length differs | `testFuzz_Revert_auctionBid_LengthMismatch_AssetIds` |
| `auctionBid` | V5: amount array length differs | `testFuzz_Revert_auctionBid_LengthMismatch_AssetAmounts` |
| `auctionBid` | V5: asset unknown to the registry | `testFuzz_Revert_auctionBid_UnknownAsset` |
| `auctionBid` | V5: unsupported asset type | `testFuzz_Revert_auctionBid_UnknownAssetType` |
| `auctionBid` | V5: zero bid amounts skipped | `testFuzz_Success_auctionBid_ZeroAmounts` |
| `auctionBid` | V5: partial amounts of ERC20 and ERC1155 | `testFuzz_Success_auctionBid_PartialBuy` |
| `auctionBid` | V5: exact amounts of the whole account | `testFuzz_Success_auctionBid_buyFullAccount_ExactBidAmounts` |
| `auctionBid` | V5: full amount of one of several stored assets | `testFuzz_Success_auctionBid_FullAmountOfOneAsset` |
| `auctionBid` | V5: ERC20 and ERC1155 amounts above the stored balance | `testFuzz_Success_auctionBid_ExceedingBidAmounts` |
| `auctionBid` | V5: held ERC721 with a bid amount above one | `testFuzz_Success_auctionBid_ERC721AmountAboveOne` |
| `auctionBid` | V5: assets the account does not hold | `testFuzz_Success_auctionBid_AssetsNotHeld` |
| `auctionBid` | V5: ERC721 owned by the account but not stored | `testFuzz_Revert_auctionBid_NonDepositedErc721` |
| `auctionBid` | V5: ERC20 with a non-zero id | `testFuzz_Revert_auctionBid_InvalidERC20Id` |
| `auctionBid` | V5: same asset listed twice with a total above the stored balance | `testFuzz_Revert_auctionBid_DuplicateAsset_AboveBalance` |
| `auctionBid` | V5: ERC721 that the account does not hold | `testFuzz_Success_auctionBid_ERC721NotHeld` |
| `auctionBoughtIn` | V5: caller not the liquidator | `testFuzz_Revert_auctionBoughtIn_nonLiquidator` |
| `auctionBoughtIn` | V5: guard held by another account | `testFuzz_Revert_auctionBoughtIn_Reentered` |
| `auctionBoughtIn` | V5: guard paused, transfer allowed | `testFuzz_Success_auctionBoughtIn_Paused` |
| `auctionBoughtIn` | V5: recipient accepts the account | `testFuzz_Success_auctionBoughtIn` |
| `auctionBoughtIn` | V5: within the cool-down period | `testFuzz_Success_auctionBoughtIn_WithinCoolDown` |
| `auctionBoughtIn` | V5: recipient is the zero address; recipient is the account itself | `testFuzz_Revert_auctionBoughtIn_InvalidRecipient` |
| `auctionBoughtIn` | V5: recipient is a contract that refuses ERC721 | `testFuzz_Revert_auctionBoughtIn_UnsafeRecipient` |
| `endAuction` | V5: caller not the liquidator | `testFuzz_Revert_endAuction` |
| `endAuction` | V5: guard held by another account | `testFuzz_Revert_AuctionBuy_Reentered` |
| `endAuction` | V5: guard paused, ending allowed | `testFuzz_Success_endAuction_Paused` |
| `endAuction` | V5: account in auction | `testFuzz_Success_endAuction` |
| `removeAssetManager` | guard held by another account | `testFuzz_Revert_removeAssetManager_Reentered` |
| `removeAssetManager` | guard paused, enabled entry removed | `testFuzz_Success_removeAssetManager_Paused` |
| `removeAssetManager` | any caller, own entry ends disabled | `testFuzz_Success_removeAssetManager` |
| `setAssetManagers` | caller not the owner | `testFuzz_Revert_setAssetManagers_NonOwner` |
| `setAssetManagers` | guard paused | `testFuzz_Revert_setAssetManagers_Paused` |
| `setAssetManagers` | guard held by another account | `testFuzz_Revert_setAssetManagers_Reentered` |
| `setAssetManagers` | statuses array length differs | `testFuzz_Revert_setAssetManagers_LengthMismatch_Statuses` |
| `setAssetManagers` | data array length differs | `testFuzz_Revert_setAssetManagers_LengthMismatch_Datas` |
| `setAssetManagers` | empty hook data | `testFuzz_Success_setAssetManagers_EmptyData` |
| `setAssetManagers` | non-empty hook data, earlier status enabled or disabled; cool-down restarted | `testFuzz_Success_setAssetManagers` |
| `flashAction` | caller neither owner nor asset manager | `testFuzz_Revert_flashAction_NonAssetManager` |
| `flashAction` | asset manager set by an earlier owner | `testFuzz_Revert_flashAction_OwnerChanged` |
| `flashAction` | guard paused | `testFuzz_Revert_flashAction_Paused` |
| `flashAction` | guard held by another account | `testFuzz_Revert_flashAction_Reentered` |
| `flashAction` | V5: account in auction | `testFuzz_Revert_flashAction_InAuction` |
| `flashAction` | caller is the owner, all transfer steps, cool-down restarted | `testFuzz_Success_flashAction_Owner` |
| `flashAction` | caller is an asset manager | `testFuzz_Success_flashActionByAssetManager_AssetManager` |
| `flashAction` | asset manager moves assets of the owner | `testFuzz_Success_flashActionByAssetManager_TransferFromOwner` |
| `flashAction` | ERC721 and ERC1155 in every step | `testFuzz_Success_flashAction_ERC721AndERC1155` |
| `flashAction` | zero amounts skipped in every step | `testFuzz_Success_flashAction_ZeroAmounts` |
| `flashAction` | owner transfer with an unknown asset type | `testFuzz_Revert_flashAction_TransferFromOwner_UnknownAssetType` |
| `flashAction` | permit transfer with a valid signature | `testFuzz_Success_flashAction_permit2` |
| `flashAction` | permit signature of invalid length | `testFuzz_Revert_flashAction_permit2_InvalidSignatureLength` |
| `flashAction` | permit signature invalid | `testFuzz_Revert_flashAction_permit2_InvalidSignature` |
| `flashAction` | permit signed by another key | `testFuzz_Revert_flashAction_permit2_InvalidSigner` |
| `flashAction` | V5: returned assets pass the asset limit | `testFuzz_Revert_flashAction_tooManyAssets` |
| `flashAction` | V5: unhealthy afterwards | `testFuzz_Revert_flashAction_InsufficientReturned` |
| `flashAction` | V5: healthy afterwards with an open position | `testFuzz_Success_flashAction_Owner`, `testFuzz_Success_flashActionByAssetManager_AssetManager` |
| `flashAction` | V5: no creditor | `testFuzz_Success_flashAction_NoCreditor` |
| `flashAction` | V4: no assets in any step | `testFuzz_Success_flashAction_NoAssets` |
| `flashAction` | V4: native token sent with the call | `testFuzz_Success_flashAction_NativeEth` |
| `flashAction` | V4: native token withdrawn to the action target | `testFuzz_Success_flashAction_WithdrawNativeToken` |
| `flashAction` | V4: action target refuses the native token | `testFuzz_Revert_flashAction_Withdraw_NativeTokenRefused` |
| `flashAction` | V4: withdrawal with an unknown asset type | `testFuzz_Revert_flashAction_Withdraw_UnknownAssetType` |
| `flashAction` | V4: owner transfer of the native token | `testFuzz_Revert_flashAction_TransferFromOwner_NativeToken` |
| `flashAction` | V4: deposit with an unknown asset type | `testFuzz_Revert_flashAction_Deposit_UnknownAssetType` |
| `flashAction` | V4: native token listed in the deposit | `testFuzz_Revert_flashAction_Deposit_NativeToken` |
| `flashAction` | permit signed for another spender | `testFuzz_Revert_flashAction_permit2_maliciousSpender`, `testFuzz_Revert_flashAction_permit2_MaliciousSpender` |
| `removeMerklOperator` | caller not the owner | `testFuzz_Revert_removeMerklOperator_NonOwner` |
| `removeMerklOperator` | guard held by another account | `testFuzz_Revert_removeMerklOperator_Reentered` |
| `removeMerklOperator` | guard paused, enabled operator removed | `testFuzz_Success_removeMerklOperator_Paused` |
| `removeMerklOperator` | operator disabled | `testFuzz_Success_removeMerklOperator_StatusOffToOff` |
| `removeMerklOperator` | operator enabled | `testFuzz_Success_removeMerklOperator_StatusOnToOff` |
| `setMerklOperators` | caller not the owner | `testFuzz_Revert_setMerklOperators_NonOwner` |
| `setMerklOperators` | guard paused | `testFuzz_Revert_setMerklOperators_Paused` |
| `setMerklOperators` | guard held by another account | `testFuzz_Revert_setMerklOperators_Reentered` |
| `setMerklOperators` | statuses array length differs | `testFuzz_Revert_setMerklOperators_LengthMismatch_OperatorStatuses` |
| `setMerklOperators` | data array length differs | `testFuzz_Revert_setMerklOperators_LengthMismatch_OperatorDatas` |
| `setMerklOperators` | disabled operator kept disabled | `testFuzz_Success_setMerklOperators_StatusOffToOff` |
| `setMerklOperators` | disabled operator enabled | `testFuzz_Success_setMerklOperators_StatusOffToOn` |
| `setMerklOperators` | enabled operator disabled | `testFuzz_Success_setMerklOperators_StatusOnToOff` |
| `setMerklOperators` | enabled operator kept enabled | `testFuzz_Success_setMerklOperators_StatusOnToOn` |
| `setMerklOperators` | non-empty hook data, claim recipient set for tokens; cool-down restarted | `testFuzz_Success_setMerklOperators_Hook` |
| `setMerklOperators` | empty hook data | `testFuzz_Success_setMerklOperators_EmptyData` |
| `setMerklOperators` | no tokens, claim recipient unchanged | `testFuzz_Success_setMerklOperators_NoTokens` |
| `increaseOpenPosition` | V5: caller not the creditor | `testFuzz_Revert_increaseOpenPosition_NonCreditor` |
| `increaseOpenPosition` | V5: guard paused | `testFuzz_Revert_increaseOpenPosition_Paused` |
| `increaseOpenPosition` | V5: guard held by another account | `testFuzz_Revert_increaseOpenPosition_Reentered` |
| `increaseOpenPosition` | V5: account in auction | `testFuzz_Revert_increaseOpenPosition_InAuction` |
| `increaseOpenPosition` | V5: open position zero | `testFuzz_Success_increaseOpenPosition_ZeroOpenPosition` |
| `increaseOpenPosition` | V5: collateral value below the used margin | `testFuzz_Revert_increaseOpenPosition_AccountUnhealthy` |
| `increaseOpenPosition` | V5: collateral value at or above the used margin | `testFuzz_Success_increaseOpenPosition_Healthy` |
| `flashActionByCreditor` | V5: guard paused | `testFuzz_Revert_flashActionByCreditor_Paused` |
| `flashActionByCreditor` | V5: guard held by another account | `testFuzz_Revert_flashActionByCreditor_Reentered` |
| `flashActionByCreditor` | V5: account in auction | `testFuzz_Revert_flashActionByCreditor_InAuction` |
| `flashActionByCreditor` | V5: caller neither creditor nor approved creditor | `testFuzz_Revert_flashActionByCreditor_NonCreditor` |
| `flashActionByCreditor` | V5: creditor approved by an address other than the owner | `testFuzz_Revert_flashActionByCreditor_NonApprovedCreditorByOwner` |
| `flashActionByCreditor` | V5: creditor callback reverts | `testFuzz_Revert_flashActionByCreditor_CallbackReverts` |
| `flashActionByCreditor` | V5: current creditor, healthy afterwards | `testFuzz_Success_flashActionByCreditor_Creditor` |
| `flashActionByCreditor` | V5: current creditor, assets withdrawn and returned | `testFuzz_Success_flashActionByCreditor_executeAction` |
| `flashActionByCreditor` | V5: current creditor, unhealthy afterwards | `testFuzz_Revert_flashActionByCreditor_Creditor_Unhealthy` |
| `flashActionByCreditor` | V5: current creditor is also the approved creditor | `testFuzz_Success_flashActionByCreditor_Creditor_AlsoApproved` |
| `flashActionByCreditor` | V5: approved creditor replaces a creditor without open position | `testFuzz_Success_flashActionByCreditor_NewCreditor_FromCreditor` |
| `flashActionByCreditor` | V5: approved creditor, no current creditor | `testFuzz_Success_flashActionByCreditor_NewCreditor_FromNoCreditor` |
| `flashActionByCreditor` | V5: approved creditor, old creditor has an open position | `testFuzz_Revert_flashActionByCreditor_NewCreditor_OpenPosition` |
| `flashActionByCreditor` | V5: approved creditor, unhealthy afterwards | `testFuzz_Revert_flashActionByCreditor_NewCreditor_Unhealthy` |
| `flashActionByCreditor` | V5: approved creditor, stored assets above its exposure cap | `testFuzz_Revert_flashActionByCreditor_NewCreditor_OverExposure` |
| `flashActionByCreditor` | V5: approved creditor refuses the account version | `testFuzz_Revert_flashActionByCreditor_NewCreditor_InvalidAccountVersion` |
| `flashActionByCreditor` | V5: approved creditor with another numeraire; approved creditor with assets withdrawn and returned; approved creditor, stored ERC721 and ERC1155 moved; assets transferred from the owner | `testFuzz_Success_flashActionByCreditor_NewCreditor_AllAssetTypes` |
| `flashActionByCreditor` | V5: approved creditor numeraire unknown to the registry | `testFuzz_Revert_flashActionByCreditor_NewCreditor_NumeraireNotFound` |
| `flashActionByCreditor` | V5: returned assets pass the asset limit | `testFuzz_Revert_flashActionByCreditor_TooManyAssets` |
| `flashActionByCreditor` | V5: permit transfer with a valid signature | `testFuzz_Success_flashAction_permit2` |
| `flashActionByCreditor` | V5: permit signature of invalid length | `testFuzz_Revert_flashAction_permit2_InvalidSignatureLength` |
| `flashActionByCreditor` | V5: permit signature invalid | `testFuzz_Revert_flashAction_permit2_InvalidSignature` |
| `flashActionByCreditor` | V5: permit signed by another key | `testFuzz_Revert_flashAction_permit2_InvalidSigner` |
| `deposit` | caller not the owner | `testFuzz_Revert_deposit_NonOwner` |
| `deposit` | guard paused | `testFuzz_Revert_deposit_Paused` |
| `deposit` | guard held by another account | `testFuzz_Revert_deposit_Reentered` |
| `deposit` | V5: account in auction | `testFuzz_Revert_deposit_AuctionOngoing` |
| `deposit` | zero amounts skipped | `testFuzz_Success_deposit_ZeroAmounts` |
| `deposit` | unsupported asset type | `testFuzz_Revert_deposit_UnknownAssetType` |
| `deposit` | V5: id array longer than the address array | `testFuzz_Revert_deposit_WithoutCreditor_LengthOfListDoesNotMatch` |
| `deposit` | id or amount array shorter than the address array | `testFuzz_Revert_deposit_ArraysTooShort` |
| `deposit` | V5: asset unknown to the registry, no creditor | `testFuzz_Revert_deposit_WithoutCreditor_UnknownAsset` |
| `deposit` | V5: asset unknown to the registry, creditor set | `testFuzz_Revert_deposit_WithCreditor_UnknownAsset` |
| `deposit` | V5: ERC20 with a non-zero id | `testFuzz_Revert_deposit_ERC20WithId` |
| `deposit` | V5: ERC721 with an amount other than one | `testFuzz_Revert_deposit_ERC721WithAmount` |
| `deposit` | V5: no creditor, new and already stored assets of each type | `testFuzz_Success_deposit_WithoutCreditor_NonZeroAmounts` |
| `deposit` | V5: creditor set, new and already stored assets of each type | `testFuzz_Success_deposit_WithCreditor_NonZeroAmounts` |
| `deposit` | V5: creditor set, above the exposure cap | `testFuzz_Revert_deposit_WithCreditor_ExposureNotInLimits` |
| `deposit` | V5: exactly the asset limit | `testFuzz_Success_skim_Type2_NonZeroSkim`, `testFuzz_Success_skim_Type2_NothingToSkim` |
| `deposit` | V5: at the asset limit, more of an already stored asset | `testFuzz_Success_deposit_AtAssetLimit_StoredAsset` |
| `deposit` | V5: above the asset limit in one call | `testFuzz_Revert_deposit_tooManyAssets` |
| `deposit` | V5: above the asset limit over two calls | `testFuzz_Revert_deposit_tooManyAssetsNotAtOnce` |
| `deposit` | V5: empty arrays | `testFuzz_Success_deposit_EmptyArrays` |
| `deposit` | V4: assets of each type | `testFuzz_Success_deposit` |
| `deposit` | V4: empty arrays with native token | `testFuzz_Success_deposit_NativeEth` |
| `deposit` | V5: one asset below the maximum, ERC20 and ERC1155 added in one call | `testFuzz_Revert_deposit_tooManyAssets_AllAssetTypes` |
| `withdraw` | caller not the owner | `testFuzz_Revert_withdraw_NonOwner` |
| `withdraw` | guard held by another account | `testFuzz_Revert_withdraw_Reentered` |
| `withdraw` | guard paused, withdrawal allowed | `testFuzz_Success_withdraw_Paused` |
| `withdraw` | V5: account in auction | `testFuzz_Revert_withdraw_InAuction` |
| `withdraw` | unsupported asset type | `testFuzz_Revert_withdraw_UnknownAssetType` |
| `withdraw` | empty arrays | `testFuzz_Success_withdraw_EmptyArrays` |
| `withdraw` | V5: zero amounts skipped | `testFuzz_Success_withdraw_ZeroAmount` |
| `withdraw` | V4: zero amounts skipped | `testFuzz_Success_withdraw_ZeroAmounts` |
| `withdraw` | V5: array lengths differ | `testFuzz_Revert_withdraw_LengthOfListDoesNotMatch` |
| `withdraw` | V4: array lengths differ | `testFuzz_Revert_withdraw_ArraysTooShort` |
| `withdraw` | V5: asset unknown to the registry, no creditor | `testFuzz_Revert_withdraw_WithoutCreditor_UnknownAsset` |
| `withdraw` | V5: asset unknown to the registry, creditor set | `testFuzz_Revert_withdraw_WithCreditor_UnknownAsset` |
| `withdraw` | V5: ERC20 with a non-zero id | `testFuzz_Revert_withdraw_ERC20WithId` |
| `withdraw` | V5: ERC721 with an amount other than one | `testFuzz_Revert_withdraw_ERC721WithAmount` |
| `withdraw` | V5: ERC20 amount above the stored balance | `testFuzz_Revert_withdraw_MoreThanMaxExposure` |
| `withdraw` | V5: ERC1155 amount above the stored balance, real balance larger | `testFuzz_Revert_withdraw_ERC1155_AboveStoredBalance` |
| `withdraw` | V5: only one ERC721 stored, another one requested | `testFuzz_Revert_withdraw_UnknownAsset_OneERC721Deposited` |
| `withdraw` | V5: none or several ERC721 stored, requested one not stored | `testFuzz_Revert_withdraw_UnknownAsset_NotOneERC721Deposited` |
| `withdraw` | V5: partial amounts of ERC20 and ERC1155 | `testFuzz_Success_withdraw_NoDebt_PartialWithdrawal` |
| `withdraw` | V5: only entry of each type removed, no creditor | `testFuzz_Success_withdraw_NoDebt_WithoutCreditor_FullWithdrawal` |
| `withdraw` | V5: only entry of each type removed, creditor without open position | `testFuzz_Success_withdraw_NoDebt_WithCreditor_FullWithdrawal` |
| `withdraw` | V5: one of several stored entries removed | `testFuzz_Success_withdraw_FullAmountOfOneAsset` |
| `withdraw` | V5: open position, healthy afterwards | `testFuzz_Success_withdraw_WithDebt` |
| `withdraw` | V5: open position, unhealthy afterwards | `testFuzz_Revert_withdraw_WithDebt_UnsufficientCollateral` |
| `withdraw` | V4: assets of each type | `testFuzz_Success_withdraw` |
| `withdraw` | V4: native token | `testFuzz_Success_withdraw_ETH` |
| `withdraw` | V4: owner refuses the native token | `testFuzz_Revert_withdraw_NativeTokenRefused` |
| `withdraw` | V5: ERC721 sent without a deposit while another ERC721 is stored | `testFuzz_Revert_withdraw_UnknownAsset_OtherERC721Deposited` |
| `skim` | V5: caller not the owner | `testFuzz_Revert_skim_NonOwner` |
| `skim` | V5: guard held by another account | `testFuzz_Revert_skim_Reentered` |
| `skim` | V5: guard paused, skim allowed | `testFuzz_Success_skim_Paused` |
| `skim` | V5: native balance non-zero | `testFuzz_Success_skim_Ether_NonZeroSkim` |
| `skim` | V5: native balance zero | `testFuzz_Success_skim_Ether_NothingToSkim` |
| `skim` | V5: owner refuses the native token | `testFuzz_Revert_skim_Receive` |
| `skim` | V5: ERC20 balance above the stored balance | `testFuzz_Success_skim_Type1_NonZeroSkim` |
| `skim` | V5: ERC20 balance equal to the stored balance | `testFuzz_Success_skim_Type1_NothingToSkim` |
| `skim` | V5: ERC721 not stored, no ERC721 stored | `testFuzz_Success_skim_Type2_NoStoredAssets` |
| `skim` | V5: ERC721 not stored, others stored | `testFuzz_Success_skim_Type2_NonZeroSkim` |
| `skim` | V5: ERC721 stored, stays in the account | `testFuzz_Success_skim_Type2_OtherERC721Stored` |
| `skim` | V5: ERC721 not owned by the account | `testFuzz_Revert_skim_Type2_NotOwned` |
| `skim` | V5: ERC1155 balance above the stored balance | `testFuzz_Success_skim_Type3_NonZeroSkim` |
| `skim` | V5: ERC1155 balance equal to the stored balance | `testFuzz_Success_skim_Type3_NothingToSkim` |
| `skim` | V5: unknown asset type | `testFuzz_Revert_skim_UnknownAssetType` |
| `receive` | V4: plain native token transfer | `testFuzz_Success_withdraw_ETH` |
| `fallback` | unknown selector | `testFuzz_Revert_fallback_NoFallback` |
| `fallback` | V5: plain native token transfer | `testFuzz_Revert_fallback_NativeToken` |
| `transferOwnership` | caller not the factory | `testFuzz_Revert_transferOwnership_NonFactory` |
| `transferOwnership` | V5: account in auction | `testFuzz_Revert_transferOwnership_AuctionOngoing` |
| `transferOwnership` | cool-down not passed, up to its last second | `testFuzz_Revert_transferOwnership_CoolDownPeriodNotPassed` |
| `transferOwnership` | cool-down passed | `testFuzz_Success_transferOwnership` |
| `transferOwnership` | cool-down passed, guard paused | `testFuzz_Success_transferOwnership_Paused` |
| `getAccountValue` | V5: stored ERC20 below the exposure cap | `testFuzz_Success_getAccountValue` |
| `getUsedMargin` | V5: no creditor | `testFuzz_Success_getUsedMargin_CreditorNotSet` |
| `getUsedMargin` | V5: creditor set, any open position and minimum margin whose sum fits | `testFuzz_Success_getUsedMargin_CreditorIsSet` |
| `getFreeMargin` | V5: no creditor | `testFuzz_Success_getFreeMargin_CreditorNotSet` |
| `getFreeMargin` | V5: collateral value above the used margin | `testFuzz_Success_getFreeMargin_CreditorIsSet_NonZeroFreeMargin` |
| `getFreeMargin` | V5: collateral value at or below the used margin | `testFuzz_Success_getFreeMargin_CreditorIsSet_ZeroFreeMargin` |
| `isAccountUnhealthy` | V5: used margin above the collateral value | `testFuzz_Success_isAccountUnhealthy_InsufficientMargin` |
| `isAccountUnhealthy` | V5: used margin at or below the collateral value | `testFuzz_Success_isAccountUnhealthy_SufficientMargin` |
| `isAccountLiquidatable` | V5: no open position | `testFuzz_Success_isAccountLiquidatable_NoOpenPosition` |
| `isAccountLiquidatable` | V5: used margin above the liquidation value | `testFuzz_Success_isAccountLiquidatable_InsufficientMargin` |
| `isAccountLiquidatable` | V5: used margin at or below the liquidation value | `testFuzz_Success_isAccountLiquidatable_SufficientMargin` |
| `generateAssetData` | V5: one asset of each type stored | `testFuzz_Success_flashAction_NoCreditor`, `testFuzz_Success_flashAction_ZeroAmounts` |
| `generateAssetData` | V5: one or more assets of each type stored, one of them removed | `testFuzz_Success_withdraw_FullAmountOfOneAsset`, `testFuzz_Success_auctionBid_FullAmountOfOneAsset` |
| `onERC721Received` | V5: ERC721 deposited | `testFuzz_Success_deposit_WithoutCreditor_NonZeroAmounts`, `testFuzz_Success_deposit_WithCreditor_NonZeroAmounts` |
| `onERC721Received` | V4: ERC721 deposited | `testFuzz_Success_deposit` |
| `onERC1155Received` | V5: ERC1155 deposited | `testFuzz_Success_deposit_WithoutCreditor_NonZeroAmounts`, `testFuzz_Success_deposit_WithCreditor_NonZeroAmounts` |
| `onERC1155Received` | V4: ERC1155 deposited | `testFuzz_Success_deposit` |

### 5.2 Factory

| Function | Regime combination | Test |
|---|---|---|
| `createAccount` | creation paused | `testFuzz_Revert_createAccount_Paused` |
| `createAccount` | requested version zero, latest version usable | `testFuzz_Success_getAccountAddress_LatestVersion` |
| `createAccount` | requested version zero, latest version blocked | `testFuzz_Revert_createAccount_LatestVersionBlocked` |
| `createAccount` | requested version zero, no version registered yet | `prove_createAccount_WithoutAnyVersionAddsAnAccountWithoutImplementation` |
| `createAccount` | requested version above the latest | `testFuzz_Revert_createAccount_CreateNonExistingAccountVersion` |
| `createAccount` | requested version blocked | `testFuzz_Revert_createAccount_FromBlockedVersion` |
| `createAccount` | explicit version older than the latest | `testFuzz_Success_ExactDeploymentBase` |
| `createAccount` | existing version, no creditor | `testFuzz_Success_createAccount_DeployAccountWithNoCreditor`, `testFuzz_Success_createAccount_DeployNewProxyWithLogicOwner` |
| `createAccount` | existing version, creditor set and accepts it | `testFuzz_Success_createAccount_DeployAccountWithCreditor` |
| `createAccount` | account initialisation reverts | `testFuzz_Revert_createAccount_InitializeReverts` |
| `createAccount` | same origin and salt used twice | `testFuzz_Revert_createAccount_ContractCollision` |
| `createAccount` | same salt, different origins | `testFuzz_Success_createAccount_CreationCannotBeFrontRanWithIdenticalSalt` |
| `createAccount` | proxy deployment fails | `testFuzz_Revert_createAccount_RevertingProxy` |
| `getAccountAddress` | requested version zero, the latest one | `testFuzz_Success_getAccountAddress_LatestVersion` |
| `getAccountAddress` | requested version given | `testFuzz_Success_ExactDeploymentBase`, `testFuzz_Success_createAccount_DeployAccountWithNoCreditor`, `testFuzz_Success_createAccount_DeployAccountWithCreditor` |
| `upgradeAccountVersion` | caller not the owner of the account | `testFuzz_Revert_upgradeAccountVersion_NonOwner` |
| `upgradeAccountVersion` | address that is not an account | `testFuzz_Revert_upgradeAccountVersion_NonAccount` |
| `upgradeAccountVersion` | target version blocked | `testFuzz_Revert_upgradeAccountVersion_BlockedVersion` |
| `upgradeAccountVersion` | version pair not in the version root | `testFuzz_Revert_upgradeAccountVersion_VersionNotAllowed` |
| `upgradeAccountVersion` | pair allowed, account accepts the upgrade | `testFuzz_Success_upgradeAccountVersion`, `testFuzz_Success_upgradeAccountVersion_ToVersion5`, `testFuzz_Success_upgradeAccountVersion_ToVersion4` |
| `upgradeAccountVersion` | pair allowed, accounts guard paused | `testFuzz_Success_upgradeAccount_Paused` |
| `upgradeAccountVersion` | pair allowed, account in auction | `testFuzz_Revert_upgradeAccountVersion_InAuction` |
| `upgradeAccountVersion` | pair allowed, target implementation rejects upgrades | `testFuzz_revert_upgradeAccountVersion_ToAccountPlaceholder` |
| `safeTransferFrom(address,address,address)` | recipient is the account itself | `testFuzz_Revert_SFT1_ToAccount` |
| `safeTransferFrom(address,address,address)` | address that is not an account | `testFuzz_Revert_SFT1_NonAccount` |
| `safeTransferFrom(address,address,address)` | caller neither owner nor approved | `testFuzz_Revert_SFT1_CallerNotOwner` |
| `safeTransferFrom(address,address,address)` | caller is the approved address or an operator | `testFuzz_Success_transferAccount_NotByOwner` |
| `safeTransferFrom(address,address,address)` | sender argument is not the owner | `testFuzz_Revert_transferAccount_FromNotOwner` |
| `safeTransferFrom(address,address,address)` | recipient is the zero address | `testFuzz_Revert_SFT1_ToZeroAddress` |
| `safeTransferFrom(address,address,address)` | account within its cool-down | `testFuzz_Revert_transferAccount_CoolDownPeriodNotPassed` |
| `safeTransferFrom(address,address,address)` | account in auction | `testFuzz_Revert_transferAccount_InAuction` |
| `safeTransferFrom(address,address,address)` | owner, recipient without code | `testFuzz_Success_STF1` |
| `safeTransferFrom(address,address,address)` | recipient contract accepts erc721 | `testFuzz_Success_safeTransferFrom_ToContract` |
| `safeTransferFrom(address,address,address)` | recipient contract refuses erc721 | `testFuzz_Revert_safeTransferFrom_UnsafeRecipient` |
| `safeTransferFrom(address,address,uint256)` | id zero | `testFuzz_Revert_SFT2_ZeroId` |
| `safeTransferFrom(address,address,uint256)` | id not minted | `testFuzz_Revert_SFT2_NonExistingId` |
| `safeTransferFrom(address,address,uint256)` | recipient is the account itself | `testFuzz_Revert_SFT2_InvalidRecipient` |
| `safeTransferFrom(address,address,uint256)` | caller neither owner nor approved | `testFuzz_Revert_SFT2_CallerNotOwner` |
| `safeTransferFrom(address,address,uint256)` | caller is the approved address or an operator | `testFuzz_Success_transferAccount_NotByOwner` |
| `safeTransferFrom(address,address,uint256)` | sender argument is not the owner | `testFuzz_Revert_transferAccount_FromNotOwner` |
| `safeTransferFrom(address,address,uint256)` | recipient is the zero address | `testFuzz_Revert_SFT2_ToZeroAddress` |
| `safeTransferFrom(address,address,uint256)` | account within its cool-down | `testFuzz_Revert_transferAccount_CoolDownPeriodNotPassed` |
| `safeTransferFrom(address,address,uint256)` | account in auction | `testFuzz_Revert_transferAccount_InAuction` |
| `safeTransferFrom(address,address,uint256)` | owner, recipient without code | `testFuzz_Success_SFT2` |
| `safeTransferFrom(address,address,uint256)` | recipient contract accepts erc721 | `testFuzz_Success_safeTransferFrom_ToContract` |
| `safeTransferFrom(address,address,uint256)` | recipient contract refuses erc721 | `testFuzz_Revert_safeTransferFrom_UnsafeRecipient` |
| `safeTransferFrom(address,address,uint256,bytes)` | id zero | `testFuzz_Revert_SFT3_ZeroId` |
| `safeTransferFrom(address,address,uint256,bytes)` | id not minted | `testFuzz_Revert_SFT3_NonExistingId` |
| `safeTransferFrom(address,address,uint256,bytes)` | recipient is the account itself | `testFuzz_Revert_SFT3_ToAccount` |
| `safeTransferFrom(address,address,uint256,bytes)` | caller neither owner nor approved | `testFuzz_Revert_SFT3_CallerNotOwner` |
| `safeTransferFrom(address,address,uint256,bytes)` | caller is the approved address or an operator | `testFuzz_Success_transferAccount_NotByOwner` |
| `safeTransferFrom(address,address,uint256,bytes)` | sender argument is not the owner | `testFuzz_Revert_transferAccount_FromNotOwner` |
| `safeTransferFrom(address,address,uint256,bytes)` | recipient is the zero address | `testFuzz_Revert_SFT3_ToZeroAddress` |
| `safeTransferFrom(address,address,uint256,bytes)` | account within its cool-down | `testFuzz_Revert_transferAccount_CoolDownPeriodNotPassed` |
| `safeTransferFrom(address,address,uint256,bytes)` | account in auction | `testFuzz_Revert_transferAccount_InAuction` |
| `safeTransferFrom(address,address,uint256,bytes)` | owner, recipient without code | `testFuzz_Success_SFT3` |
| `safeTransferFrom(address,address,uint256,bytes)` | recipient contract accepts erc721 and receives the data | `testFuzz_Success_safeTransferFrom_ToContract` |
| `safeTransferFrom(address,address,uint256,bytes)` | recipient contract refuses erc721 | `testFuzz_Revert_safeTransferFrom_UnsafeRecipient` |
| `transferFrom` | id zero | `testFuzz_Revert_TransferFrom_ZeroId` |
| `transferFrom` | id not minted | `testFuzz_Revert_TransferFrom_NonExistingId` |
| `transferFrom` | recipient is the account itself | `testFuzz_Revert_TransferFrom_ToAccount` |
| `transferFrom` | caller neither owner nor approved | `testFuzz_Revert_TransferFrom_CallerNotOwner` |
| `transferFrom` | caller is the approved address or an operator | `testFuzz_Success_transferAccount_NotByOwner` |
| `transferFrom` | sender argument is not the owner | `testFuzz_Revert_transferAccount_FromNotOwner` |
| `transferFrom` | recipient is the zero address | `testFuzz_Revert_TransferFrom_ToZeroAddress` |
| `transferFrom` | account within its cool-down | `testFuzz_Revert_transferAccount_CoolDownPeriodNotPassed` |
| `transferFrom` | account in auction | `testFuzz_Revert_transferAccount_InAuction` |
| `transferFrom` | owner, recipient without code | `testFuzz_Success_TransferFrom` |
| `transferFrom` | recipient contract without erc721 receiver | `testFuzz_Success_TransferFrom_ToContractWithoutReceiver` |
| `safeTransferAccount` | recipient is the zero address | `testFuzz_Revert_safeTransferAccount_ToZeroAddress` |
| `safeTransferAccount` | recipient is the calling account | `testFuzz_Revert_safeTransferAccount_ToAccount` |
| `safeTransferAccount` | caller not an account | `testFuzz_Revert_safeTransferAccount_NonAccount` |
| `safeTransferAccount` | recipient without code, approval set before | `testFuzz_Success_safeTransferAccount` |
| `safeTransferAccount` | recipient contract accepts erc721 | `testFuzz_Success_safeTransferAccount_ToContract` |
| `safeTransferAccount` | recipient contract refuses erc721 | `testFuzz_Revert_safeTransferAccount_UnsafeRecipient` |
| `setNewAccountInfo` | caller not the owner | `testFuzz_Revert_setNewAccountInfo_NonOwner` |
| `setNewAccountInfo` | version root zero | `testFuzz_Revert_setNewAccountInfo_VersionRootIsZero` |
| `setNewAccountInfo` | implementation is the zero address | `testFuzz_Revert_setNewAccountInfo_LogicAddressIsZero` |
| `setNewAccountInfo` | implementation does not report a version | `testFuzz_Revert_setNewAccountInfo_InvalidAccountContract` |
| `setNewAccountInfo` | implementation version is not the next one | `testFuzz_Revert_setNewAccountInfo_InvalidAccountVersion`, `testFuzz_Revert_setNewAccountInfo_NotNextAccountVersion` |
| `setNewAccountInfo` | implementation of another factory | `testFuzz_Revert_setNewAccountInfo_InvalidAccountFactory` |
| `setNewAccountInfo` | registry of another factory | `testFuzz_Revert_setNewAccountInfo_InvalidRegistryFactory` |
| `setNewAccountInfo` | registry does not report a factory | `testFuzz_Revert_setNewAccountInfo_NonContractRegistry` |
| `setNewAccountInfo` | first version, latest version zero | `testFuzz_Success_setNewAccountInfo_FirstVersion` |
| `setNewAccountInfo` | further version, latest version non-zero | `testFuzz_Success_setNewAccountInfo` |
| `blockAccountVersion` | caller not the owner | `testFuzz_Revert_blockAccountVersion_NonOwner` |
| `blockAccountVersion` | version zero | `testFuzz_Revert_blockAccountVersion_BlockZeroVersion` |
| `blockAccountVersion` | version above the latest | `testFuzz_Revert_blockAccountVersion_BlockNonExistingAccountVersion` |
| `blockAccountVersion` | existing version | `testFuzz_Success_blockAccountVersion` |
| `blockAccountVersion` | version already blocked | `testFuzz_Success_blockAccountVersion_AlreadyBlocked` |
| `setBaseURI` | caller not the owner | `testFuzz_Revert_setBaseURI_NonOwner` |
| `setBaseURI` | owner sets a uri | `testFuzz_Success_setBaseURI`, `testFuzz_Success_UriOfId` |
| `setBaseURI` | owner clears the uri | `testFuzz_Success_UriOfId_EmptyBaseUri` |
| `pause` | caller not the guardian | `testFuzz_Revert_pause_OnlyGuard` |
| `pause` | guardian, creation open | `testFuzz_Success_pause`, `testFuzz_Revert_createAccount_Paused` |
| `pause` | guardian, creation already paused | `testFuzz_Success_pause` |
| `unpause(bool)` | caller not the owner | `testFuzz_Revert_unpause_OnlyOwner` |
| `unpause(bool)` | owner, any current flag and any new flag | `testFuzz_Success_unpause` |
| `unpause()` | any caller | `testFuzz_Revert_unpause` |
| `changeGuardian` | caller not the owner | `testFuzz_Revert_changeGuardian_onlyOwner` |
| `changeGuardian` | owner | `testFuzz_Success_changeGuardian` |
| `allAccountsLength` | no account created | `testFuzz_Success_allAccountsLength_AccountIdStartFromZero` |
| `isAccount` | account of the factory | `testFuzz_Success_isAccount_positive` |
| `isAccount` | any other address | `testFuzz_Success_isAccount_negative` |
| `ownerOfAccount` | address that is not an account | `testFuzz_Success_ownerOfAccount_NonAccount` |
| `tokenURI` | id zero, base uri set | `testFuzz_Success_UriOfId_ZeroId` |

### 5.3 AccountsGuard

| Function | Regime combination | Test |
|---|---|---|
| `lock` | pause check, paused | `testFuzz_Revert_lock_Paused` |
| `lock` | held by another account | `testFuzz_Revert_lock_Reentered` |
| `lock` | held by the caller | `testFuzz_Revert_lock_ReenteredByLocker` |
| `lock` | caller not an account | `testFuzz_Revert_lock_NotAnAccount` |
| `lock` | no pause check, paused or not, free | `testFuzz_Success_lock_NoPauseCheck` |
| `lock` | pause check, not paused, free | `testFuzz_Success_lock_PauseCheck` |
| `lock` | left held by an earlier transaction | `testFuzz_Success_lock_NoUnLockCalled` |
| `unLock` | held by another account | `testFuzz_Revert_unLock_OnlyAccount` |
| `unLock` | held by nobody | `testFuzz_Revert_unLock_NotLocked` |
| `unLock` | held by the caller | `testFuzz_Success_unLock` |
| `changeGuardian` | caller not the owner | `testFuzz_Revert_changeGuardian_onlyOwner` |
| `changeGuardian` | owner | `testFuzz_Success_changeGuardian` |
| `pause` | caller not the guardian | `testFuzz_Revert_pause_OnlyGuardian` |
| `pause` | guardian, already paused | `testFuzz_Revert_pause_Paused` |
| `pause` | guardian, not paused | `testFuzz_Success_pause` |
| `setPauseFlag` | caller not the owner | `testFuzz_Revert_setPauseFlag_OnlyOwner` |
| `setPauseFlag` | owner, any current flag and any new flag | `testFuzz_Success_setPauseFlag` |

### 5.4 AccountPlaceholder

| Function | Regime combination | Test |
|---|---|---|
| `initialize` | caller not the factory | `testFuzz_Revert_initialize_NotFactory` |
| `initialize` | guard paused | `testFuzz_Revert_initialize_Paused` |
| `initialize` | guard held by another account | `testFuzz_Revert_initialize_Reentered` |
| `initialize` | registry is the zero address | `testFuzz_Revert_initialize_InvalidRegistry` |
| `initialize` | valid registry, creditor argument ignored | `testFuzz_Success_initialize` |
| `upgradeAccount` | caller not the factory | `testFuzz_Revert_upgradeAccount_NonFactory` |
| `upgradeAccount` | guard held by another account | `testFuzz_Revert_upgradeAccount_Reentered` |
| `upgradeAccount` | guard paused | `testFuzz_Success_upgradeAccount_Paused` |
| `upgradeAccount` | guard free, implementation switched and cool-down restarted | `testFuzz_Success_upgradeAccountVersion_ToVersion5`, `testFuzz_Success_upgradeAccountVersion_ToVersion4` |
| `upgradeHook` | called by an address other than the account | `testFuzz_Revert_upgradeHook_NonSelf` |
| `upgradeHook` | called by the account while upgrading to a placeholder | `testFuzz_revert_upgradeAccountVersion_ToAccountPlaceholder` |
| `transferOwnership` | caller not the factory | `testFuzz_Revert_transferOwnership_NonFactory` |
| `transferOwnership` | cool-down not passed, up to its last second | `testFuzz_Revert_transferOwnership_CoolDownPeriodNotPassed` |
| `transferOwnership` | cool-down passed | `testFuzz_Success_transferOwnership` |
| `transferOwnership` | cool-down passed, guard paused | `testFuzz_Success_transferOwnership_Paused` |
| `fallback` | selector without a function | `testFuzz_Revert_fallback_UnknownSelector` |

### 5.5 Registry

| Function | Regime combination | Test |
|---|---|---|
| `constructor` | L1: deployment stores the factory; L2: sequencer oracle answers | `testFuzz_Success_constructor` |
| `constructor` | L2: sequencer oracle reverts | `testFuzz_Revert_constructor_OracleReverting` |
| `addAssetModule` | caller not the owner | `testFuzz_Revert_addAssetModule_NonOwner` |
| `addAssetModule` | asset module already added | `testFuzz_Revert_addAssetModule_AddExistingAssetModule` |
| `addAssetModule` | new asset module | `testFuzz_Success_addAssetModule` |
| `addOracleModule` | caller not the owner | `testFuzz_Revert_addOracleModule_NonOwner` |
| `addOracleModule` | oracle module already added | `testFuzz_Revert_addOracleModule_AddExistingOracleModule` |
| `addOracleModule` | new oracle module | `testFuzz_Success_addOracleModule` |
| `addAsset` | caller not an asset module | `testFuzz_Revert_addAsset_NonAssetModule` |
| `addAsset` | asset type zero | `testFuzz_Revert_addAsset_InvalidAssetType` |
| `addAsset` | asset already added | `testFuzz_Revert_addAsset_OverwriteAsset2`, `testFuzz_Revert_addAsset_OverwriteAsset` |
| `addAsset` | unknown asset | `testFuzz_Success_addAsset` |
| `addOracle` | caller not an oracle module | `testFuzz_Revert_addOracle_NonAssetModule` |
| `addOracle` | caller an oracle module | `testFuzz_Success_addOracle` |
| `setSequencerUptimeOracle` | L2: caller not the owner | `testFuzz_Revert_setSequencerUptimeOracle_NonOwner` |
| `setSequencerUptimeOracle` | L2: current oracle answers | `testFuzz_Revert_setSequencerUptimeOracle_OracleNotReverting` |
| `setSequencerUptimeOracle` | L2: current oracle reverts, new oracle reverts | `testFuzz_Revert_setSequencerUptimeOracle_OracleReverting` |
| `setSequencerUptimeOracle` | L2: current oracle reverts, new oracle answers | `testFuzz_Success_setSequencerUptimeOracle` |
| `_isSequencerDown` | L2: sequencer oracle reverts | `testFuzz_Success_isSequencerDown_RevertingOracle` |
| `_isSequencerDown` | L2: sequencer down | `testFuzz_Success_isSequencerDown_SequencerDown` |
| `_isSequencerDown` | L2: sequencer up within the grace period | `testFuzz_Success_isSequencerDown_GracePeriodNotPassed` |
| `_isSequencerDown` | L2: sequencer up for the grace period or longer | `testFuzz_Success_isSequencerDown_SequencerUp` |
| `_isSequencerDown` | L2: answer other than one, grace period passed | `testFuzz_Success_isSequencerDown_RandomAnswer` |
| `_isSequencerDown` | L2: answer not one, start time in the future | `testFuzz_Revert_isSequencerDown_StartedInFuture` |
| `setRiskParameters` | caller not the risk manager | `testFuzz_Revert_setRiskParameters_NonRiskManager` |
| `setRiskParameters` | caller the risk manager | `testFuzz_Success_setRiskParameters` |
| `setRiskParametersOfPrimaryAsset` | caller not the risk manager | `testFuzz_Revert_setRiskParametersOfPrimaryAsset_NonRiskManager` |
| `setRiskParametersOfPrimaryAsset` | unknown asset | `testFuzz_Revert_setRiskParametersOfPrimaryAsset_UnknownAsset` |
| `setRiskParametersOfPrimaryAsset` | added asset, valid factors | `testFuzz_Success_setRiskParametersOfPrimaryAsset` |
| `setRiskParametersOfPrimaryAsset` | added asset, collateral factor above liquidation factor | `testFuzz_Revert_setRiskParametersOfPrimaryAsset_CollFactorExceedsLiqFactor` |
| `setRiskParametersOfDerivedAM` | caller not the risk manager | `testFuzz_Revert_setRiskParametersOfDerivedAM_NonRiskManager` |
| `setRiskParametersOfDerivedAM` | caller the risk manager | `testFuzz_Success_setRiskParametersOfDerivedAM` |
| `batchProcessDeposit` | deposits and withdrawals paused | `testFuzz_Revert_batchProcessDeposit_Paused` |
| `batchProcessDeposit` | deposits paused, withdrawals open | `testFuzz_Revert_batchProcessDeposit_DepositPaused` |
| `batchProcessDeposit` | deposits open, withdrawals paused | `testFuzz_Success_batchProcessDeposit_WithdrawPaused` |
| `batchProcessDeposit` | caller not an account | `testFuzz_Revert_batchProcessDeposit_NonAccount` |
| `batchProcessDeposit` | asset ids length differs | `testFuzz_Revert_batchProcessDeposit_LengthMismatch`, `testFuzz_Revert_batchProcessDeposit_LengthMismatch_Ids` |
| `batchProcessDeposit` | amounts length differs | `testFuzz_Revert_batchProcessDeposit_LengthMismatch_Amounts` |
| `batchProcessDeposit` | empty arrays | `testFuzz_Success_batchProcessDeposit_EmptyArrays` |
| `batchProcessDeposit` | no creditor, unknown asset | `testFuzz_Revert_batchProcessDeposit_WithoutCreditor_AssetNotInReg` |
| `batchProcessDeposit` | no creditor, asset id not allowed | `testFuzz_Revert_batchProcessDeposit_WithoutCreditor_NonAllowedAsset` |
| `batchProcessDeposit` | no creditor, allowed assets | `testFuzz_Success_batchProcessDeposit_WithoutCreditor_ZeroAmounts`, `testFuzz_Success_batchProcessDeposit_WithoutCreditor_MultipleAssets` |
| `batchProcessDeposit` | creditor, unknown asset | `testFuzz_Revert_batchProcessDeposit_WithCreditor_AssetNotInReg` |
| `batchProcessDeposit` | creditor, asset module rejects the exposure | `testFuzz_Revert_batchProcessDeposit_WithCreditor_ExposureNotSufficient` |
| `batchProcessDeposit` | creditor, max recursive calls zero | `testFuzz_Revert_batchProcessDeposit_MaxRecursionReached` |
| `batchProcessDeposit` | creditor, max recursive calls non-zero and below the calls made | `testFuzz_Revert_batchProcessDeposit_MaxRecursionReached_DerivedAsset` |
| `batchProcessDeposit` | creditor, max recursive calls equal to the calls made | `testFuzz_Success_batchProcessDeposit_WithCreditor_EqualToMaxRecursiveCalls` |
| `batchProcessDeposit` | creditor, max recursive calls above the calls made | `testFuzz_Success_batchProcessDeposit_WithCreditor_SingleAsset`, `testFuzz_Success_batchProcessDeposit_WithCreditor_MultipleAssets`, `testFuzz_Success_batchProcessDeposit_WithCreditor_ZeroAmounts`, `testFuzz_Success_batchProcessDeposit_directCall` |
| `batchProcessDeposit` | L2: sequencer down | `testFuzz_Success_batchProcessDeposit_SequencerDown` |
| `batchProcessWithdrawal` | deposits and withdrawals paused | `testFuzz_Revert_batchProcessWithdrawal_Paused`, `testFuzz_Revert_auctionBid_Paused` |
| `batchProcessWithdrawal` | withdrawals paused, deposits open | `testFuzz_Revert_batchProcessWithdrawal_WithdrawalPaused` |
| `batchProcessWithdrawal` | withdrawals open, deposits paused | `testFuzz_Success_batchProcessWithdrawal_DepositPaused` |
| `batchProcessWithdrawal` | caller not an account | `testFuzz_Revert_batchProcessWithdrawal_NonAccount` |
| `batchProcessWithdrawal` | asset ids length differs | `testFuzz_Revert_batchProcessWithdrawal_lengthMismatch`, `testFuzz_Revert_batchProcessWithdrawal_LengthMismatch_Ids` |
| `batchProcessWithdrawal` | amounts length differs | `testFuzz_Revert_batchProcessWithdrawal_LengthMismatch_Amounts` |
| `batchProcessWithdrawal` | empty arrays | `testFuzz_Success_batchProcessWithdrawal_EmptyArrays` |
| `batchProcessWithdrawal` | no creditor, unknown asset | `testFuzz_Revert_batchProcessWithdrawal_WithoutCreditor_AssetNotInReg` |
| `batchProcessWithdrawal` | no creditor, added assets of types one to three | `testFuzz_Success_batchProcessWithdrawal_WithoutCreditor`, `testFuzz_Success_batchProcessWithdrawal_WithoutCreditor_ZeroAmounts` |
| `batchProcessWithdrawal` | creditor, unknown asset | `testFuzz_Revert_batchProcessWithdrawal_WithCreditor_AssetNotInReg` |
| `batchProcessWithdrawal` | creditor, asset module reverts | `testFuzz_Revert_batchProcessWithdrawal_WithCreditor_AssetModuleReverts` |
| `batchProcessWithdrawal` | creditor, added assets | `testFuzz_Success_batchProcessWithdrawal_WithCreditor`, `testFuzz_Success_batchProcessWithdrawal_WithCreditor_ZeroAmounts`, `testFuzz_Success_batchProcessWithdrawal_directCall` |
| `batchProcessWithdrawal` | L2: sequencer down | `testFuzz_Success_batchProcessWithdrawal_SequencerDown` |
| `getUsdValueExposureToUnderlyingAssetAfterDeposit` | caller not an asset module | `testFuzz_Revert_getUsdValueExposureToUnderlyingAssetAfterDeposit_NonAssetModule` |
| `getUsdValueExposureToUnderlyingAssetAfterDeposit` | unknown underlying asset | `testFuzz_Revert_getUsdValueExposureToUnderlyingAssetAfterDeposit_UnknownAsset` |
| `getUsdValueExposureToUnderlyingAssetAfterDeposit` | added underlying asset | `testFuzz_Success_getUsdValueExposureToUnderlyingAssetAfterDeposit` |
| `getUsdValueExposureToUnderlyingAssetAfterWithdrawal` | caller not an asset module | `testFuzz_Revert_getUsdValueExposureToUnderlyingAssetAfterWithdrawal_NonAssetModule` |
| `getUsdValueExposureToUnderlyingAssetAfterWithdrawal` | unknown underlying asset | `testFuzz_Revert_getUsdValueExposureToUnderlyingAssetAfterWithdrawal_UnknownAsset` |
| `getUsdValueExposureToUnderlyingAssetAfterWithdrawal` | added underlying asset | `testFuzz_Success_getUsdValueExposureToUnderlyingAssetAfterWithdrawal` |
| `isAllowed` | unknown asset | `testFuzz_Success_isAllowed_Negative_UnknownAsset` |
| `isAllowed` | added asset, id not allowed | `testFuzz_Success_isAllowed_Negative_NonAllowedAsset` |
| `isAllowed` | added asset, id allowed | `testFuzz_Success_isAllowed_Positive` |
| `batchGetAssetTypes` | unknown asset | `testFuzz_Revert_batchGetAssetTypes_UnknownAsset` |
| `batchGetAssetTypes` | added assets | `testFuzz_Success_batchGetAssetTypes` |
| `checkOracleSequence` | length zero | `testFuzz_Revert_checkOracleSequence_ZeroOracles` |
| `checkOracleSequence` | first oracle unknown | `testFuzz_Revert_checkOracleSequence_UnknownOracle` |
| `checkOracleSequence` | later oracle unknown | `testFuzz_Revert_checkOracleSequence_UnknownOracleAfterFirst` |
| `checkOracleSequence` | first oracle inactive | `testFuzz_Success_checkOracleSequence_Negative_InactiveOracle` |
| `checkOracleSequence` | later oracle inactive | `testFuzz_Success_checkOracleSequence_Negative_InactiveOracleAfterFirst` |
| `checkOracleSequence` | neighbouring assets differ, either direction | `testFuzz_Success_checkOracleSequence_Negative_NonMatchingConsecutiveAssets` |
| `checkOracleSequence` | last asset not usd | `testFuzz_Success_checkOracleSequence_Negative_LastBaseAssetNotUsd` |
| `checkOracleSequence` | one to three active oracles ending in usd, either direction | `testFuzz_Success_checkOracleSequence` |
| `getRiskFactors` | unknown asset | `testFuzz_Revert_getRiskFactors_UnknownAsset` |
| `getRiskFactors` | added assets | `testFuzz_Success_getRiskFactors` |
| `getRateInUsd` | unknown oracle | `testFuzz_Revert_getRateInUsd_UnknownOracle` |
| `getRateInUsd` | length zero | `testFuzz_Success_getRateInUsd_ZeroOracles` |
| `getRateInUsd` | one oracle, base to quote | `testFuzz_Success_getRateInUsd_BaseAssetToQuoteAsset` |
| `getRateInUsd` | one oracle, base to quote, overflow | `testFuzz_Revert_getRateInUsd_BaseAssetToQuoteAsset_Overflow` |
| `getRateInUsd` | one oracle, quote to base | `testFuzz_Success_getRateInUsd_QuoteAssetToBaseAsset` |
| `getRateInUsd` | quote to base with a zero rate | `testFuzz_Revert_getRateInUsd_QuoteAssetToBaseAsset_ZeroRate` |
| `getRateInUsd` | two or three oracles | `testFuzz_Success_getRateInUsd_MultipleOracles` |
| `getValuesInUsdRecursive` | unknown asset | `testFuzz_Revert_getValuesInUsdRecursive_UnknownAsset` |
| `getValuesInUsdRecursive` | added asset, value below the minimum usd value is kept | `testFuzz_Success_getValuesInUsdRecursive` |
| `getValuesInUsd` | unknown asset | `testFuzz_Revert_getValuesInUsd_UnknownAsset` |
| `getValuesInUsd` | added asset, minimum usd value zero | `testFuzz_Success_getValuesInUsd` |
| `getValuesInUsd` | minimum usd value non-zero and below the asset value | `testFuzz_Success_getValuesInUsd_AboveMinUsdValue` |
| `getValuesInUsd` | minimum usd value equal to the asset value | `testFuzz_Success_getValuesInUsd_EqualToMinUsdValue` |
| `getValuesInUsd` | minimum usd value above the asset value | `testFuzz_Success_getValuesInUsd_BelowMinUsdValue` |
| `getValuesInUsd` | several assets, with values on both sides of the minimum usd value | `testFuzz_Success_getValuesInUsd_MultipleAssets` |
| `getValuesInUsd` | L2: sequencer down | `testFuzz_Revert_getValuesInUsd_SequencerDown` |
| `getValuesInUsd` | L2: sequencer up within the grace period | `testFuzz_Revert_getValuesInUsd_GracePeriodNotPassed` |
| `getValuesInUsd` | L2: sequencer up for the grace period or longer | `testFuzz_Success_getValuesInUsd`, `testFuzz_Success_getValuesInUsd_GracePeriodExactlyPassed` |
| `getValuesInUsd` | L2: sequencer oracle reverts | `testFuzz_Success_getValuesInUsd_SequencerOracleReverts` |
| `getValuesInNumeraire` | numeraire usd | `testFuzz_Success_getValuesInNumeraire_NumeraireIsUsd` |
| `getValuesInNumeraire` | numeraire not usd | `testFuzz_Success_getValuesInNumeraire_NumeraireIsNotUsd` |
| `getValuesInNumeraire` | unknown asset | `testFuzz_Revert_getValuesInNumeraire_UnknownAsset` |
| `getValuesInNumeraire` | unknown numeraire | `testFuzz_Revert_getValuesInNumeraire_UnknownNumeraireAddress` |
| `getValuesInNumeraire` | numeraire rate zero | `testFuzz_Revert_getValuesInNumeraire_NumeraireWithRateZero` |
| `getValuesInNumeraire` | conversion to the numeraire overflows | `testFuzz_Revert_getValuesInNumeraire_OverflowInNumeraire` |
| `getValuesInNumeraire` | asset value below the minimum usd value | `testFuzz_Success_getValuesInNumeraire_OneAssetBelowMinUsdValue` |
| `getValuesInNumeraire` | L2: sequencer down | `testFuzz_Revert_getValuesInNumeraire_SequencerDown` |
| `getValuesInNumeraire` | L2: sequencer up within the grace period | `testFuzz_Revert_getValuesInNumeraire_GracePeriodNotPassed` |
| `getValuesInNumeraire` | L2: sequencer up for the grace period or longer | `testFuzz_Success_getValuesInNumeraire_NumeraireIsUsd`, `testFuzz_Success_getValuesInNumeraire_NumeraireIsNotUsd` |
| `getValuesInNumeraire` | L2: sequencer oracle reverts | `testFuzz_Success_getValuesInNumeraire_SequencerOracleReverts` |
| `getTotalValue` | numeraire usd | `testFuzz_Success_getTotalValue_NumeraireIsUsd` |
| `getTotalValue` | numeraire not usd | `testFuzz_Success_getTotalValue`, `testFuzz_Success_getTotalValue_CalculateValueInNumeraireFromValueInUsd_token2With18Decimals`, `testFuzz_Success_getTotalValue_CalculateValueInNumeraireFromValueInUsd_token2With6decimals` |
| `getTotalValue` | unknown asset | `testFuzz_Revert_getTotalValue_UnknownAsset` |
| `getTotalValue` | unknown numeraire | `testFuzz_Revert_getTotalValue_UnknownNumeraire` |
| `getTotalValue` | numeraire rate zero | `testFuzz_Revert_getTotalValue_CalculateValueInNumeraireFromValueInUsdWithRateZero` |
| `getTotalValue` | conversion to the numeraire overflows | `testFuzz_Revert_getTotalValue_CalculateValueInNumeraireFromValueInUsdOverflow` |
| `getTotalValue` | asset value below the minimum usd value | `testFuzz_Success_getTotalValue_OneAssetBelowMinUsdValue` |
| `getTotalValue` | L2: sequencer down | `testFuzz_Revert_getTotalValue_SequencerDown` |
| `getTotalValue` | L2: sequencer up within the grace period | `testFuzz_Revert_getTotalValue_GracePeriodNotPassed` |
| `getTotalValue` | L2: sequencer up for the grace period or longer | `testFuzz_Success_getTotalValue`, `testFuzz_Success_getTotalValue_GracePeriodExactlyPassed` |
| `getTotalValue` | L2: sequencer oracle reverts | `testFuzz_Success_getTotalValue_SequencerOracleReverts` |
| `getCollateralValue` | numeraire usd | `testFuzz_Success_getCollateralValue` |
| `getCollateralValue` | numeraire not usd | `testFuzz_Success_getCollateralValue_NumeraireIsNotUsd` |
| `getCollateralValue` | empty arrays | `testFuzz_Success_getCollateralValue_EmptyArrays` |
| `getCollateralValue` | unknown asset | `testFuzz_Revert_getCollateralValue_UnknownAsset` |
| `getCollateralValue` | unknown numeraire | `testFuzz_Revert_getCollateralValue_UnknownNumeraire` |
| `getCollateralValue` | numeraire rate zero | `testFuzz_Revert_getCollateralValue_NumeraireWithRateZero` |
| `getCollateralValue` | conversion to the numeraire overflows | `testFuzz_Revert_getCollateralValue_OverflowInNumeraire` |
| `getCollateralValue` | asset value below the minimum usd value | `testFuzz_Success_getCollateralValue_OneAssetBelowMinUsdValue` |
| `getCollateralValue` | L2: sequencer down | `testFuzz_Revert_getCollateralValue_SequencerDown` |
| `getCollateralValue` | L2: sequencer up within the grace period | `testFuzz_Revert_getCollateralValue_GracePeriodNotPassed` |
| `getCollateralValue` | L2: sequencer up for the grace period or longer | `testFuzz_Success_getCollateralValue`, `testFuzz_Success_getCollateralValue_GracePeriodExactlyPassed` |
| `getCollateralValue` | L2: sequencer oracle reverts | `testFuzz_Success_getCollateralValue_SequencerOracleReverts` |
| `getLiquidationValue` | numeraire usd | `testFuzz_Success_getLiquidationValue` |
| `getLiquidationValue` | numeraire not usd | `testFuzz_Success_getLiquidationValue_NumeraireIsNotUsd` |
| `getLiquidationValue` | empty arrays | `testFuzz_Success_getLiquidationValue_EmptyArrays` |
| `getLiquidationValue` | unknown asset | `testFuzz_Revert_getLiquidationValue_UnknownAsset` |
| `getLiquidationValue` | unknown numeraire | `testFuzz_Revert_getLiquidationValue_UnknownNumeraire` |
| `getLiquidationValue` | numeraire rate zero | `testFuzz_Revert_getLiquidationValue_NumeraireWithRateZero` |
| `getLiquidationValue` | conversion to the numeraire overflows | `testFuzz_Revert_getLiquidationValue_OverflowInNumeraire` |
| `getLiquidationValue` | asset value below the minimum usd value | `testFuzz_Success_getLiquidationValue_OneAssetBelowMinUsdValue` |
| `getLiquidationValue` | L2: sequencer down | `testFuzz_Revert_getLiquidationValue_SequencerDown` |
| `getLiquidationValue` | L2: sequencer up within the grace period | `testFuzz_Revert_getLiquidationValue_GracePeriodNotPassed` |
| `getLiquidationValue` | L2: sequencer up for the grace period or longer | `testFuzz_Success_getLiquidationValue`, `testFuzz_Success_getLiquidationValue_GracePeriodExactlyPassed` |
| `getLiquidationValue` | L2: sequencer oracle reverts | `testFuzz_Success_getLiquidationValue_SequencerOracleReverts` |

### 5.6 BaseGuardian

| Function | Regime combination | Test |
|---|---|---|
| `changeGuardian` | caller not the owner | `testFuzz_Revert_changeGuardian_onlyOwner` |
| `changeGuardian` | owner | `testFuzz_Success_changeGuardian` |

### 5.7 FactoryGuardian

| Function | Regime combination | Test |
|---|---|---|
| `pause` | caller not the guardian | `testFuzz_Revert_pause_OnlyGuard` |
| `pause` | guardian, creation open; guardian, creation already paused, no cool-down | `testFuzz_Success_pause` |
| `unpause(bool)` | caller not the owner | `testFuzz_Revert_unpause_OnlyOwner` |
| `unpause(bool)` | owner, any current flag and any new flag | `testFuzz_Success_unpause` |
| `unpause()` | any caller | `testFuzz_Revert_unpause` |

### 5.8 RegistryGuardian

| Function | Regime combination | Test |
|---|---|---|
| `pause` | caller not the guardian | `testFuzz_Revert_pause_OnlyGuard` |
| `pause` | guardian, within 1441 minutes of the last pause, boundary included | `testFuzz_Revert_pause_TimeNotExpired` |
| `pause` | guardian, more than 1441 minutes after the last pause, any current flags | `testFuzz_Success_pause` |
| `unpause(bool,bool)` | caller not the owner | `testFuzz_Revert_unPause_OnlyOwner` |
| `unpause(bool,bool)` | owner, any current flags and any new flags, any time since the last pause | `testFuzz_Success_unPause` |
| `unpause()` | within 1440 minutes of the last pause, boundary included, any caller | `testFuzz_Revert_unPause_TimeNotExpired` |
| `unpause()` | more than 1440 minutes after the last pause, any current flags, any caller | `testFuzz_Success_unPause` |

### 5.9 ChainlinkOM

| Function | Regime combination | Test |
|---|---|---|
| `addOracle` | caller not the owner | `testFuzz_Revert_addOracle_NonOwner` |
| `addOracle` | oracle already added | `testFuzz_Revert_addOracle_OverwriteOracle` |
| `addOracle` | oracle address without a decimals function | `testFuzz_Revert_addOracle_NonOracle` |
| `addOracle` | decimals above 18 | `testFuzz_Revert_addOracle_BigOracleUnit` |
| `addOracle` | module not added to the registry | `testFuzz_Revert_addOracle_OracleModuleNotInRegistry` |
| `addOracle` | new oracle, decimals 0 to 18 | `testFuzz_Success_addOracle` |
| `isActive` | oracle id unknown to the module | `testFuzz_Revert_isActive_NotInRegistry` |
| `isActive` | latest round reverts | `testFuzz_Success_isActive_RevertingOracle`, `testFuzz_Success_isActive_ZeroRoundId` |
| `isActive` | round id zero, rest of the round healthy | `testFuzz_Success_isActive_ZeroRoundIdPositiveAnswer` |
| `isActive` | round id zero and answer negative | `testFuzz_Success_isActive_ZeroRoundIdNegativeAnswer` |
| `isActive` | answer negative | `testFuzz_Success_isActive_NegativeAnswer` |
| `isActive` | answer zero, updated within cut-off time; answer positive, updated within cut-off time | `testFuzz_Success_isActive_HealthyOracle` |
| `isActive` | updated exactly cut-off time ago | `testFuzz_Success_isActive_ExactlyCutOffTime` |
| `isActive` | updated cut-off time ago or earlier | `testFuzz_Success_isActive_StaleOracle` |
| `isActive` | updated in the future | `testFuzz_Success_isActive_FuturePrice` |
| `isActive` | fresh round after a stale one | `testFuzz_Success_isActive_ReactivateOracle` |
| `isActive` | cut-off time above the block timestamp, round id and answer valid | `testFuzz_Revert_isActive_CutOffTimeAboveTimestamp` |
| `getRate` | oracle id unknown to the module | `testFuzz_Revert_getRate_NotInRegistry` |
| `getRate` | latest round reverts | `testFuzz_Revert_getRate_InactiveOracle` |
| `getRate` | round id zero, rest of the round healthy | `testFuzz_Revert_getRate_ZeroRoundId` |
| `getRate` | answer negative | `testFuzz_Revert_getRate_NegativeAnswer` |
| `getRate` | answer zero, updated within cut-off time; answer positive, decimals 0 to 18, product fits uint256 | `testFuzz_Success_getRate_NoOverflow` |
| `getRate` | updated exactly cut-off time ago or earlier | `testFuzz_Revert_getRate_StaleOracle` |
| `getRate` | updated in the future | `testFuzz_Revert_getRate_FuturePrice` |
| `getRate` | cut-off time above the block timestamp, round id and answer valid | `testFuzz_Revert_getRate_CutOffTimeAboveTimestamp` |
| `getRate` | decimals 0 to 17, product above uint256 wraps | `testFuzz_Success_getRate_Overflow` |

### 5.10 AbstractPrimaryAM

| Function | Regime combination | Test |
|---|---|---|
| `constructor` | deployment stores registry and asset type | `testFuzz_Success_deployment` |
| `setOracles` | caller not the owner | `testFuzz_Revert_setOracles_NonOwner` |
| `setOracles` | asset not added, current sequence empty | `testFuzz_Revert_setOracles_UnknownAsset` |
| `setOracles` | current sequence still active | `testFuzz_Revert_setOracles_OldOraclesActive` |
| `setOracles` | current sequence broken, new sequence has an unknown oracle | `testFuzz_Revert_setOracles_UnknownOracle` |
| `setOracles` | current sequence broken, new sequence has an inactive oracle; current sequence broken, new oracles active, sequence does not chain to USD | `testFuzz_Revert_setOracles_BadSequence` |
| `setOracles` | current sequence broken, new sequence empty | `testFuzz_Revert_setOracles_ZeroNewOracles` |
| `setOracles` | current sequence broken, new sequence valid | `testFuzz_Success_setOracles` |
| `setOracles` | current oracle inactive, one of the new oracles inactive | `testFuzz_Revert_setOracles_NewOracleInactive` |
| `getValue` | oracle active, rate positive, asset unit 1 to 1e18, value fits; rate zero | `testFuzz_Success_getValue` |
| `getValue` | amount times rate overflows | `testFuzz_Revert_getValue_Overflow` |
| `getValue` | risk factors zero to 10,000, collateral at most liquidation, returned | `testFuzz_Success_getValuesInUsd` |
| `getValue` | oracle inactive | `testFuzz_Revert_startLiquidation_InactiveOracle` |
| `getValue` | asset not added | `testFuzz_Revert_getValue_UnknownAsset` |
| `getRiskFactors` | factors zero to 10,000, collateral at most liquidation | `testFuzz_Success_getRiskFactors` |
| `setRiskParameters` | caller not the registry | `testFuzz_Revert_setRiskParameters_NonRegistry` |
| `setRiskParameters` | collateral factor above 10,000 | `testFuzz_Revert_setRiskParameters_CollateralFactorNotInLimits` |
| `setRiskParameters` | liquidation factor above 10,000 | `testFuzz_Revert_setRiskParameters_LiquidationFactorNotInLimits` |
| `setRiskParameters` | collateral factor above liquidation factor | `testFuzz_Revert_setRiskParameters_CollFactorExceedsLiqFactor` |
| `setRiskParameters` | factors within limits, collateral at most liquidation, any max exposure; existing exposure non-zero, stored exposure kept | `testFuzz_Success_setRiskParameters` |
| `processDirectDeposit` | caller not the registry | `testFuzz_Revert_processDirectDeposit_NonRegistry` |
| `processDirectDeposit` | exposure plus amount overflows uint256 | `testFuzz_Revert_processDirectDeposit_ExposureOverflow` |
| `processDirectDeposit` | max exposure zero, any amount including zero; new exposure equal to or above max exposure; stored exposure at or above a lowered max exposure | `testFuzz_Revert_processDirectDeposit_OverExposure` |
| `processDirectDeposit` | new exposure below max exposure, up to one below | `testFuzz_Success_processDirectDeposit` |
| `processDirectWithdrawal` | caller not the registry | `testFuzz_Revert_processDirectWithdrawal_NonRegistry` |
| `processDirectWithdrawal` | amount at most the stored exposure, any max exposure | `testFuzz_Success_processDirectWithdrawal_NoUnderflow` |
| `processDirectWithdrawal` | amount at or above the stored exposure, floored at zero | `testFuzz_Success_processDirectWithdrawal_WithUnderflow` |
| `processIndirectDeposit` | caller not the registry | `testFuzz_Revert_processIndirectDeposit_NonRegistry` |
| `processIndirectDeposit` | positive delta, new exposure below max exposure | `testFuzz_Success_processIndirectDeposit_PositiveDelta` |
| `processIndirectDeposit` | positive delta, new exposure at or above max exposure | `testFuzz_Revert_processIndirectDeposit_PositiveDelta_OverExposure` |
| `processIndirectDeposit` | zero or negative delta within stored exposure, result below max exposure | `testFuzz_Success_processIndirectDeposit_NegativeDelta_DeltaSmallerThanExposureLast` |
| `processIndirectDeposit` | negative delta at or above stored exposure, floored at zero | `testFuzz_Success_processIndirectDeposit_NegativeDelta_DeltaGreaterThanExposureLast` |
| `processIndirectDeposit` | zero or negative delta, result at or above max exposure | `testFuzz_Revert_processIndirectDeposit_NegativeDelta_OverExposure` |
| `processIndirectDeposit` | oracle inactive | `testFuzz_Revert_processIndirectDeposit_InactiveOracle` |
| `processIndirectWithdrawal` | caller not the registry | `testFuzz_Revert_processIndirectWithdrawal_NonRegistry` |
| `processIndirectWithdrawal` | positive delta, new exposure above uint112 max | `testFuzz_Revert_processIndirectWithdrawal_OverExposure` |
| `processIndirectWithdrawal` | positive delta, new exposure at most max exposure; positive delta, new exposure above max exposure, not blocked | `testFuzz_Success_processIndirectWithdrawal_positiveDelta` |
| `processIndirectWithdrawal` | zero or negative delta within stored exposure, any max exposure | `testFuzz_Success_processIndirectWithdrawal_negativeDeltaWithAbsoluteValueSmallerThanExposure` |
| `processIndirectWithdrawal` | negative delta at or above stored exposure, floored at zero | `testFuzz_Success_processIndirectWithdrawal_negativeDeltaGreaterThanExposure` |
| `processIndirectWithdrawal` | oracle inactive | `testFuzz_Revert_processIndirectWithdrawal_InactiveOracle` |

### 5.11 ERC20PrimaryAM

| Function | Regime combination | Test |
|---|---|---|
| `constructor` | deployment stores registry and asset type 1 | `testFuzz_Success_constructor` |
| `addAsset` | caller not the owner | `testFuzz_Revert_addAsset_NonOwner` |
| `addAsset` | oracle sequence does not end in USD | `testFuzz_Revert_addAsset_BadOracleSequence` |
| `addAsset` | oracle sequence has an inactive oracle | `testFuzz_Revert_addAsset_InactiveOracle` |
| `addAsset` | oracle sequence empty or with an unknown oracle | `testFuzz_Revert_addAsset_ZeroOracles`, `testFuzz_Revert_addAsset_UnknownOracle` |
| `addAsset` | asset already added | `testFuzz_Revert_addAsset_OverwriteExistingAsset` |
| `addAsset` | token with more than 18 decimals | `testFuzz_Revert_addAsset_MoreThan18Decimals` |
| `addAsset` | token with 18 decimals; token with fewer than 18 decimals, asset unit stored | `testFuzz_Success_addAsset` |
| `addAsset` | decimals of which the power of ten does not fit in a uint256 | `testFuzz_Revert_addAsset_AssetUnitOverflow` |
| `getValue` | added asset, value fits | `testFuzz_Success_getValue` |
| `getValue` | amount times rate overflows | `testFuzz_Revert_getValue_Overflow` |
| `isAllowed` | asset added, any id | `testFuzz_Success_isAllowed_Positive` |
| `isAllowed` | asset not added | `testFuzz_Success_isAllowed_Negative` |
| `_getKeyFromAsset` | any id, ignored | `testFuzz_Success_getKeyFromAsset` |
| `_getAssetFromKey` | id zero returned | `testFuzz_Success_getAssetFromKey` |

### 5.12 NativeTokenAM

| Function | Regime combination | Test |
|---|---|---|
| `constructor` | decimals above 18 | `testFuzz_Revert_constructor_Max18Decimals` |
| `constructor` | decimals 0 to 18 | `testFuzz_Success_constructor` |
| `addAsset` | caller not the owner | `testFuzz_Revert_addAsset_NonOwner` |
| `addAsset` | oracle sequence does not end in USD | `testFuzz_Revert_addAsset_BadOracleSequence` |
| `addAsset` | oracle sequence has an inactive oracle | `testFuzz_Revert_addAsset_InactiveOracle` |
| `addAsset` | oracle sequence empty or with an unknown oracle | `testFuzz_Revert_addAsset_ZeroOracles`, `testFuzz_Revert_addAsset_UnknownOracle` |
| `addAsset` | alias already added | `testFuzz_Revert_addAsset_OverwriteExistingAsset` |
| `addAsset` | new alias, valid sequence | `testFuzz_Success_addAsset` |
| `getValue` | added alias, value fits | `testFuzz_Success_getValue` |
| `getValue` | amount times rate overflows | `testFuzz_Revert_getValue_Overflow` |
| `isAllowed` | alias added, any id | `testFuzz_Success_isAllowed_Positive` |
| `isAllowed` | alias not added | `testFuzz_Success_isAllowed_Negative` |
| `_getKeyFromAsset` | any id, ignored | `testFuzz_Success_getKeyFromAsset` |
| `_getAssetFromKey` | id zero returned | `testFuzz_Success_getAssetFromKey` |

### 5.13 AbstractDerivedAM

| Function | Regime combination | Test |
|---|---|---|
| `setRiskParameters` | caller is not the registry | `testFuzz_Revert_setRiskParameters_NonRegistry` |
| `setRiskParameters` | risk factor above 10000 | `testFuzz_Revert_setRiskParameters_RiskFactorNotInLimits` |
| `setRiskParameters` | risk factor exactly 10000; registry caller, risk factor in the allowed range | `testFuzz_Success_setRiskParameters` |
| `processDirectDeposit` | caller is not the registry | `testFuzz_Revert_processDirectDeposit_NonRegistry` |
| `processDirectDeposit` | one primary underlying asset, call count returned | `testFuzz_Success_processDirectDeposit` |
| `processDirectDeposit` | asset without prior exposure, exposure stored | `testFuzz_Success_batchProcessDeposit_WithCreditor_EqualToMaxRecursiveCalls`, `testFuzz_Success_processDirectDeposit_DepositAmountOne` |
| `processDirectDeposit` | two primary underlying assets, call count and exposures | `testFuzz_Success_processDirectDeposit_DepositAmountOne` |
| `processDirectDeposit` | zero amount, asset never deposited | `testFuzz_Success_processDirectDeposit_DepositAmountZero_BeforeDeposit` |
| `processDirectDeposit` | zero amount, asset already deposited | `testFuzz_Success_processDirectDeposit_DepositAmountZero_AfterDeposit` |
| `processIndirectDeposit` | caller is not the registry | `testFuzz_Revert_processIndirectDeposit_NonRegistry` |
| `processIndirectDeposit` | exposure to the asset ends at zero | `testFuzz_Success_processIndirectDeposit_ZeroExposureAsset` |
| `processIndirectDeposit` | usd value of the asset exposure is zero | `testFuzz_Success_processIndirectDeposit_ZeroUsdValueExposureAsset` |
| `processIndirectDeposit` | non-zero exposure and usd value, pro rata share of the upper asset | `testFuzz_Success_processIndirectDeposit_NonZeroValues` |
| `processIndirectDeposit` | two primary underlying assets, usd values and calls summed | `testFuzz_Success_processIndirectDeposit_TwoUnderlyingAssets` |
| `processDirectWithdrawal` | caller is not the registry | `testFuzz_Revert_processDirectWithdrawal_NonRegistry` |
| `processDirectWithdrawal` | whole exposure withdrawn, exposures end at zero | `testFuzz_Success_processDirectWithdrawal_WithdrawAmountOne` |
| `processDirectWithdrawal` | zero amount, asset never deposited | `testFuzz_Success_processDirectWithdrawal_WithdrawAmountZero_BeforeDeposit` |
| `processDirectWithdrawal` | zero amount, asset stays deposited | `testFuzz_Success_processDirectWithdrawal_WithdrawAmountZero_AfterDeposit` |
| `processIndirectWithdrawal` | caller is not the registry | `testFuzz_Revert_processIndirectWithdrawal_NonRegistry` |
| `processIndirectWithdrawal` | exposure to the asset ends at zero | `testFuzz_Success_processIndirectWithdrawal_ZeroExposureAsset` |
| `processIndirectWithdrawal` | usd value of the asset exposure is zero | `testFuzz_Success_processIndirectWithdrawal_ZeroUsdValueExposureAsset` |
| `processIndirectWithdrawal` | non-zero exposure and usd value, pro rata share of the upper asset | `testFuzz_Success_processIndirectWithdrawal_NonZeroValues` |
| `processIndirectWithdrawal` | two primary underlying assets, usd values summed | `testFuzz_Success_processIndirectWithdrawal_TwoUnderlyingAssets` |
| `_getAndUpdateExposureAsset` | increase, result up to type(uint112).max | `testFuzz_Success_getAndUpdateExposureAsset_PositiveDelta` |
| `_getAndUpdateExposureAsset` | increase, result above type(uint112).max | `testFuzz_Revert_getAndUpdateExposureAsset_Overflow` |
| `_getAndUpdateExposureAsset` | zero change or decrease within the exposure | `testFuzz_Success_getAndUpdateExposureAsset_NegativeDelta_NoUnderflow` |
| `_getAndUpdateExposureAsset` | decrease of at least the exposure, result zero | `testFuzz_Success_getAndUpdateExposureAsset_NegativeDelta_Underflow` |
| `_processDeposit` | exposure to an underlying asset larger than at last sync; same underlying asset at two indexes | `testFuzz_Success_processDeposit_DuplicateUnderlyingAssets` |
| `_processDeposit` | exposure to an underlying asset smaller than at last sync | `testFuzz_Success_processDeposit_PositiveDeltaUsdExposure_UnderExposure`, `testFuzz_Success_processDeposit_NegativeDeltaUsdExposure_NoUnderflow`, `testFuzz_Success_processDeposit_NegativeDeltaUsdExposure_Underflow` |
| `_processDeposit` | exposure to the underlying assets equal to last sync | `testFuzz_Success_processDirectDeposit_DepositAmountZero_AfterDeposit`, `testFuzz_Success_processIndirectDeposit_DepositAmountZero_AfterDeposit` |
| `_processDeposit` | exposure moved from one underlying asset to the other since last sync | `testFuzz_Success_processDeposit_ExposureMovedToOtherUnderlyingAsset` |
| `_processDeposit` | underlying asset is a derived asset | `testFuzz_Success_processDirectDeposit_DerivedUnderlyingAsset` |
| `_processDeposit` | usd exposure of the asset larger than at last sync, below the protocol cap; usd exposure of the asset equal to last sync; protocol exposure one below the cap | `testFuzz_Success_processDeposit_PositiveDeltaUsdExposure_UnderExposure` |
| `_processDeposit` | usd exposure of the asset smaller, protocol exposure above the decrease | `testFuzz_Success_processDeposit_NegativeDeltaUsdExposure_NoUnderflow` |
| `_processDeposit` | usd exposure of the asset smaller, protocol exposure goes to zero | `testFuzz_Success_processDeposit_NegativeDeltaUsdExposure_Underflow` |
| `_processDeposit` | protocol exposure exactly at the cap; cap zero and protocol exposure zero; protocol exposure at or above the cap while the asset value rises | `testFuzz_Revert_processDeposit_PositiveDeltaUsdExposure_OverExposure` |
| `_processDeposit` | protocol exposure at or above a lowered cap while the asset value falls | `testFuzz_Revert_processDeposit_NegativeDeltaUsdExposure_OverExposure` |
| `_processDeposit` | usd exposure of the asset above type(uint112).max | `testFuzz_Revert_processDeposit_UsdExposureAssetOverflow` |
| `_processWithdrawal` | exposure to an underlying asset larger than at last sync | `testFuzz_Success_processIndirectWithdrawal_TwoUnderlyingAssets` |
| `_processWithdrawal` | exposure to an underlying asset smaller than at last sync | `testFuzz_Success_processWithdrawal_DuplicateUnderlyingAssets`, `testFuzz_Success_processWithdrawal_NegativeDeltaUsdExposure_NoUnderflow`, `testFuzz_Success_processWithdrawal_PositiveDeltaUsdExposure` |
| `_processWithdrawal` | exposure to the underlying assets equal to last sync | `testFuzz_Success_processDirectWithdrawal_WithdrawAmountZero_AfterDeposit` |
| `_processWithdrawal` | exposure moved from one underlying asset to the other since last sync | `testFuzz_Success_processWithdrawal_ExposureMovedToOtherUnderlyingAsset` |
| `_processWithdrawal` | same underlying asset at two indexes | `testFuzz_Success_processWithdrawal_DuplicateUnderlyingAssets` |
| `_processWithdrawal` | underlying asset is a derived asset | `testFuzz_Success_processDirectWithdrawal_DerivedUnderlyingAsset` |
| `_processWithdrawal` | usd exposure of the asset larger than at last sync; usd exposure of the asset equal to last sync | `testFuzz_Success_processWithdrawal_PositiveDeltaUsdExposure` |
| `_processWithdrawal` | usd exposure of the asset smaller, protocol exposure above the decrease | `testFuzz_Success_processWithdrawal_NegativeDeltaUsdExposure_NoUnderflow` |
| `_processWithdrawal` | usd exposure of the asset smaller, protocol exposure goes to zero | `testFuzz_Success_processWithdrawal_NegativeDeltaUsdExposure_Underflow` |
| `_processWithdrawal` | protocol exposure at or above the cap, not blocked | `testFuzz_Success_processWithdrawal_NegativeDeltaUsdExposure_NoUnderflow`, `testFuzz_Success_processIndirectWithdrawal_NonZeroValues` |
| `_processWithdrawal` | protocol exposure above type(uint112).max | `testFuzz_Revert_processWithdrawal_PositiveDeltaUsdExposure_Overflow` |
| `_processWithdrawal` | usd exposure of the asset above type(uint112).max | `testFuzz_Revert_processWithdrawal_UsdExposureAssetOverflow` |
| `getValue` | underlying rates returned by the amounts hook | `testFuzz_Success_getValue_WithRateUnderlyingAssetsToUsd` |
| `getValue` | underlying rates fetched from the registry | `testFuzz_Success_getValue_WithoutRateUnderlyingAssetsToUsd` |
| `getValue` | underlying asset is a derived asset | `testFuzz_Success_getValue_DerivedUnderlyingAsset` |
| `_getRateUnderlyingAssetsToUsd` | one primary underlying asset | `testFuzz_Success_getRateUnderlyingAssetsToUsd` |
| `_getRateUnderlyingAssetsToUsd` | two primary underlying assets | `testFuzz_Success_getValue_valueInUsd` |

### 5.14 UniswapV3AM

| Function | Regime combination | Test |
|---|---|---|
| `constructor` | deployment stores registry, asset type, position manager and factory | `testFuzz_Success_constructor` |
| `setProtocol` | caller not the owner | `testFuzz_Revert_setProtocol_NonOwner` |
| `setProtocol` | module not added to the registry | `testFuzz_Revert_setProtocol_ProtocolNotAddedToReg` |
| `setProtocol` | position manager already added | `testFuzz_Revert_setProtocol_OverwriteExistingProtocol` |
| `setProtocol` | module added, position manager new | `testFuzz_Success_setProtocol` |
| `_addAsset` | id above type(uint96).max | `testFuzz_Revert_addAsset_IdTooLarge` |
| `_addAsset` | id exactly type(uint96).max | `testFuzz_Revert_addAsset_IdTooLarge`, `testFuzz_Success_addAsset` |
| `_addAsset` | id never minted | `testFuzz_Revert_addAsset_UnknownId` |
| `_addAsset` | id burned | `testFuzz_Revert_addAsset_BurnedId` |
| `_addAsset` | liquidity zero | `testFuzz_Revert_addAsset_ZeroLiquidity` |
| `_addAsset` | liquidity non-zero, liquidity and underlying tokens stored | `testFuzz_Success_addAsset` |
| `isAllowed` | asset is not the position manager | `testFuzz_Success_isAllowed_Negative_UnknownAsset` |
| `isAllowed` | id never minted | `testFuzz_Success_isAllowed_Negative_UnknownId` |
| `isAllowed` | id burned | `testFuzz_Success_isAllowed_Negative_BurnedId` |
| `isAllowed` | one underlying token not allowed | `testFuzz_Success_isAllowListed_Negative_NonAllowedUnderlyingAsset` |
| `isAllowed` | tokens allowed, liquidity zero | `testFuzz_Success_isAllowed_Negative_ZeroLiquidity` |
| `isAllowed` | tokens allowed, liquidity non-zero | `testFuzz_Success_isAllowed_Positive` |
| `isAllowed` | asset not the position manager, id of a position | `testFuzz_Success_isAllowed_Negative_UnknownAssetIdOfPosition` |
| `isAllowed` | both underlying tokens not allowed | `testFuzz_Success_isAllowed_Negative_BothUnderlyingAssetsNonAllowed` |
| `isAllowed` | one underlying token not allowed, liquidity zero | `testFuzz_Success_isAllowed_Negative_NonAllowedUnderlyingAssetAndZeroLiquidity` |
| `_getUnderlyingAssets` | position deposited, stored keys | `testFuzz_Success_addAsset` |
| `_getUnderlyingAssets` | position not deposited, keys from the position manager | `testFuzz_Success_getUnderlyingAssets_NotInAssetModule` |
| `_getUnderlyingAssetsAmounts` | amount zero | `testFuzz_Success_GetUnderlyingAssetsAmounts_AmountIsZero` |
| `_getUnderlyingAssetsAmounts` | trusted price below the range | `testFuzz_Success_GetUnderlyingAssetsAmounts`, `testFuzz_Success_GetUnderlyingAssetsAmounts_ZeroPriceToken0` |
| `_getUnderlyingAssetsAmounts` | trusted price inside the range | `testFuzz_Success_GetUnderlyingAssetsAmounts`, `testFuzz_Success_GetUnderlyingAssetsAmounts_PoolPriceMovedBySwap` |
| `_getUnderlyingAssetsAmounts` | trusted price above the range | `testFuzz_Success_GetUnderlyingAssetsAmounts`, `testFuzz_Success_GetUnderlyingAssetsAmounts_ZeroPriceToken1` |
| `_getUnderlyingAssetsAmounts` | trusted price of token0 zero | `testFuzz_Success_GetUnderlyingAssetsAmounts_ZeroPriceToken0` |
| `_getUnderlyingAssetsAmounts` | trusted price of token1 zero | `testFuzz_Success_GetUnderlyingAssetsAmounts_ZeroPriceToken1` |
| `_getUnderlyingAssetsAmounts` | trusted price of token0 above the price math limit, reverts | `testFuzz_Revert_GetUnderlyingAssetsAmounts_Overflow_PriceToken0` |
| `_getUnderlyingAssetsAmounts` | rate of token1 overflows, reverts | `testFuzz_Revert_GetUnderlyingAssetsAmounts_Overflow_PriceToken1` |
| `_getUnderlyingAssetsAmounts` | pool price equal to the trusted price; no fees | `testFuzz_Success_getValue_valueInUsd` |
| `_getUnderlyingAssetsAmounts` | pool price moved from the trusted price | `testFuzz_Success_GetUnderlyingAssetsAmounts_PoolPriceMovedBySwap` |
| `_getUnderlyingAssetsAmounts` | fees of both tokens at most the principal | `testFuzz_Success_GetUnderlyingAssetsAmounts_NoFeesCapped` |
| `_getUnderlyingAssetsAmounts` | fee of token0 above the cap only | `testFuzz_Success_GetUnderlyingAssetsAmounts_FeeToken0Capped` |
| `_getUnderlyingAssetsAmounts` | fee of token1 above the cap only | `testFuzz_Success_GetUnderlyingAssetsAmounts_FeeToken1Capped` |
| `_getUnderlyingAssetsAmounts` | fees of both tokens above the cap | `testFuzz_Success_GetUnderlyingAssetsAmounts_BothFeesCapped` |
| `_getPosition` | position deposited, stored liquidity used after the position manager value changes | `testFuzz_Success_getUnderlyingAssets_InAssetModule`, `testFuzz_Success_getValue_LiquidityIncreasedAfterDeposit` |
| `_getPosition` | position not deposited, liquidity from the position manager | `testFuzz_Success_getUnderlyingAssets_NotInAssetModule` |
| `_getPrincipalAmounts` | valid ticks and prices | `testFuzz_Success_getPrincipalAmounts` |
| `_getSqrtPriceX96` | price of token1 zero | `testFuzz_Success_getSqrtPriceX96_ZeroPriceToken1` |
| `_getSqrtPriceX96` | price ratio below 2^128 | `testFuzz_Success_getSqrtPriceX96` |
| `_getSqrtPriceX96` | price ratio at least 2^128, result truncated | `testFuzz_Success_getSqrtPriceX96_Overflow` |
| `_getSqrtPriceX96` | price of token0 above type(uint256).max / 1e28, reverts | `testFuzz_Revert_GetUnderlyingAssetsAmounts_Overflow_PriceToken0` |
| `_getFeeAmounts` | pool price below the range | `testFuzz_Success_getFeeAmounts_BelowRange` |
| `_getFeeAmounts` | pool price inside the range; pool tick exactly at the lower tick | `testFuzz_Success_getFeeAmounts_InRange` |
| `_getFeeAmounts` | pool price above the range; pool tick exactly at the upper tick | `testFuzz_Success_getFeeAmounts_AboveRange` |
| `_getFeeAmounts` | fee growth since the last update zero, fees owed non-zero | `testFuzz_Success_getFeeAmounts_TokensOwed` |
| `_getFeeAmounts` | fee growth positive, no fees owed | `testFuzz_Success_GetUnderlyingAssetsAmounts_PoolPriceMovedBySwap` |
| `_getFeeAmounts` | fee growth wrapped past type(uint256).max | `testFuzz_Success_getFeeAmounts_FeeGrowthWrapped` |
| `getRiskFactors` | position not deposited | `testFuzz_Success_getRiskFactors_NotDeposited` |
| `getRiskFactors` | position deposited | `testFuzz_Success_getRiskFactors_Deposited` |
| `getRiskFactors` | id without a position, reverts | `testFuzz_Revert_getRiskFactors_UnknownId` |
| `getRiskFactors` | position withdrawn, then burned | `testFuzz_Success_getRiskFactors_BurnedAfterWithdrawal` |
| `_calculateValueAndRiskFactors` | value summed, lowest factors scaled by the risk factor | `testFuzz_Success_calculateValueAndRiskFactors` |
| `getValue` | id without a position, reverts | `testFuzz_Revert_getValue_UnknownId` |
| `getValue` | position not deposited | `testFuzz_Success_getValue_valueInUsd`, `testFuzz_Success_getValue_RiskFactors` |
| `getValue` | position not deposited, liquidity zero | `testFuzz_Success_getValue_ZeroLiquidity` |
| `getValue` | position deposited, liquidity raised by someone else | `testFuzz_Success_getValue_LiquidityIncreasedAfterDeposit` |
| `processDirectDeposit` | caller not the registry | `testFuzz_Revert_processDirectDeposit_NonRegistry` |
| `processDirectDeposit` | amount one, position added and exposures raised | `testFuzz_Success_processDirectDeposit_DepositAmountOne` |
| `processDirectDeposit` | amount one, liquidity zero | `testFuzz_Revert_processDirectDeposit_ZeroLiquidity` |
| `processDirectDeposit` | amount one, one underlying token not allowed | `testFuzz_Revert_processDirectDeposit_NonAllowedUnderlyingAsset` |
| `processDirectDeposit` | amount one, exposure of token0 above the max | `testFuzz_Revert_processDirectDeposit_ExposureToken0ExceedingMax` |
| `processDirectDeposit` | amount one, exposure of token1 above the max | `testFuzz_Revert_processDirectDeposit_ExposureToken1ExceedingMax` |
| `processDirectDeposit` | amount one, protocol usd exposure at or above the max | `testFuzz_Revert_processDirectDeposit_UsdExposureProtocolExceedsMax` |
| `processDirectDeposit` | amount zero, position never deposited | `testFuzz_Success_processDirectDeposit_DepositAmountZero_BeforeDeposit` |
| `processDirectDeposit` | amount zero, position deposited, liquidity raised by someone else | `testFuzz_Success_processDirectDeposit_DepositAmountZero_AfterDeposit` |
| `processIndirectDeposit` | caller not the registry | `testFuzz_Revert_processIndirectDeposit_NonRegistry` |
| `processIndirectDeposit` | delta one, position added | `testFuzz_Success_processIndirectDeposit_DepositAmountOne` |
| `processIndirectDeposit` | delta zero, position never deposited | `testFuzz_Success_processIndirectDeposit_DepositAmountZero_BeforeDeposit` |
| `processIndirectDeposit` | delta zero, position deposited, liquidity raised by someone else | `testFuzz_Success_processIndirectDeposit_DepositAmountZero_AfterDeposit` |
| `processIndirectDeposit` | delta neither zero nor one, reverts | `testFuzz_Revert_processIndirectDeposit_BadDepositAmount` |
| `processDirectWithdrawal` | caller not the registry | `testFuzz_Revert_processDirectWithdrawal_NonRegistry` |
| `processDirectWithdrawal` | amount one, stored liquidity deleted | `testFuzz_Success_processDirectWithdrawal_WithdrawAmountOne` |
| `processDirectWithdrawal` | amount zero, position never deposited | `testFuzz_Success_processDirectWithdrawal_WithdrawAmountZero_BeforeDeposit` |
| `processDirectWithdrawal` | amount zero, position deposited, stored liquidity kept | `testFuzz_Success_processDirectWithdrawal_WithdrawAmountZero_AfterDeposit` |
| `processIndirectWithdrawal` | caller not the registry | `testFuzz_Revert_processIndirectWithdrawal_NonRegistry` |
| `processIndirectWithdrawal` | delta minus one, stored liquidity deleted | `testFuzz_Success_processIndirectWithdrawal_WithdrawAmountOne` |
| `processIndirectWithdrawal` | delta zero, position never deposited | `testFuzz_Success_processIndirectWithdrawal_WithdrawAmountZero_BeforeDeposit` |
| `processIndirectWithdrawal` | delta zero, position deposited, stored liquidity kept | `testFuzz_Success_processIndirectWithdrawal_WithdrawAmountZero_AfterDeposit` |
| `processIndirectWithdrawal` | delta below minus one, stored liquidity kept | `testFuzz_Success_processIndirectWithdrawal_DeltaBelowMinusOne` |
| `processIndirectWithdrawal` | delta above zero, stored liquidity kept | `testFuzz_Success_processIndirectWithdrawal_DeltaAboveZero` |

### 5.15 DefaultUniswapV4AM

| Function | Regime combination | Test |
|---|---|---|
| `constructor` | deployment stores registry, asset type, position manager and pool manager | `testFuzz_Success_constructor` |
| `_addAsset` | id above type(uint96).max | `testFuzz_Revert_addAsset_IdTooLarge` |
| `_addAsset` | id exactly type(uint96).max | `testFuzz_Revert_addAsset_IdTooLarge`, `testFuzz_Success_addAsset` |
| `_addAsset` | id never minted, reverts on zero liquidity | `testFuzz_Revert_addAsset_UnknownId` |
| `_addAsset` | id burned, reverts on zero liquidity | `testFuzz_Revert_addAsset_BurnedId` |
| `_addAsset` | liquidity zero | `testFuzz_Revert_addAsset_ZeroLiquidity` |
| `_addAsset` | both ERC20, liquidity non-zero | `testFuzz_Success_addAsset` |
| `_addAsset` | native token, liquidity non-zero | `testFuzz_Success_addAsset_NativeToken` |
| `_addAsset` | pool with hooks that are not allowed | `testFuzz_Success_addAsset_HooksNotAllowed` |
| `isAllowed` | asset is not the position manager | `testFuzz_Success_isAllowed_Negative_UnknownAsset` |
| `isAllowed` | id never minted | `testFuzz_Success_isAllowed_Negative_UnknownId` |
| `isAllowed` | id burned | `testFuzz_Success_isAllowed_Negative_BurnedId` |
| `isAllowed` | pool without hooks | `testFuzz_Success_isAllowed_Positive_NoHooks` |
| `isAllowed` | hooks without a remove flag, tokens allowed, liquidity non-zero | `testFuzz_Success_isAllowed_Positive` |
| `isAllowed` | hooks with the before remove flag only | `testFuzz_Success_isAllowed_Negative_OnlyBeforeRemoveLiquidityFlag` |
| `isAllowed` | hooks with the after remove flag only | `testFuzz_Success_isAllowed_Negative_OnlyAfterRemoveLiquidityFlag` |
| `isAllowed` | hooks with both remove flags | `testFuzz_Success_isAllowListed_Negative_NonAllowedHook` |
| `isAllowed` | one underlying token not allowed | `testFuzz_Success_isAllowListed_Negative_NonAllowedUnderlyingAsset` |
| `isAllowed` | liquidity zero | `testFuzz_Success_isAllowed_Negative_ZeroLiquidity` |
| `isAllowed` | native token allowed | `testFuzz_Success_isAllowed_NativeToken` |
| `isAllowed` | asset not the position manager, id of a position | `testFuzz_Success_isAllowed_Negative_UnknownAssetIdOfPosition` |
| `isAllowed` | both underlying tokens not allowed | `testFuzz_Success_isAllowed_Negative_BothUnderlyingAssetsNonAllowed` |
| `isAllowed` | one underlying token not allowed, liquidity zero | `testFuzz_Success_isAllowed_Negative_NonAllowedUnderlyingAssetAndZeroLiquidity` |
| `isAllowed` | id without a position, native token allowed | `testFuzz_Success_isAllowed_Negative_UnknownIdNativeTokenAllowed` |
| `_getUnderlyingAssets` | position deposited, stored keys | `testFuzz_Success_getUnderlyingAssets_InAssetModule` |
| `_getUnderlyingAssets` | position not deposited, keys from the position manager | `testFuzz_Success_getUnderlyingAssets_NotInAssetModule` |
| `_getUnderlyingAssetsAmounts` | amount zero | `testFuzz_Success_GetUnderlyingAssetsAmounts_AmountIsZero` |
| `_getUnderlyingAssetsAmounts` | trusted price below the range; trusted price inside the range; trusted price above the range; no fees | `testFuzz_Success_GetUnderlyingAssetsAmounts` |
| `_getUnderlyingAssetsAmounts` | native token underlying | `testFuzz_Success_GetUnderlyingAssetsAmounts_NativeToken` |
| `_getUnderlyingAssetsAmounts` | trusted price of token0 zero, reverts | `testFuzz_Revert_GetUnderlyingAssetsAmounts_ZeroPriceToken0` |
| `_getUnderlyingAssetsAmounts` | trusted price of token1 zero, reverts | `testFuzz_Revert_GetUnderlyingAssetsAmounts_ZeroPriceToken1` |
| `_getUnderlyingAssetsAmounts` | trusted price of token0 above the price math limit, reverts | `testFuzz_Revert_GetUnderlyingAssetsAmounts_Overflow_PriceToken0` |
| `_getUnderlyingAssetsAmounts` | rate of token1 overflows, reverts | `testFuzz_Revert_GetUnderlyingAssetsAmounts_Overflow_PriceToken1` |
| `_getUnderlyingAssetsAmounts` | pool price equal to the trusted price | `testFuzz_Success_getValue` |
| `_getUnderlyingAssetsAmounts` | pool price moved from the trusted price | `testFuzz_Success_GetUnderlyingAssetsAmounts_PoolPriceMoved` |
| `_getUnderlyingAssetsAmounts` | fees of both tokens below the cap | `testFuzz_Success_GetUnderlyingAssetsAmounts_getFeeAmounts_NotCapped` |
| `_getUnderlyingAssetsAmounts` | fee of token0 above the cap only | `testFuzz_Success_GetUnderlyingAssetsAmounts_getFeeAmounts_OnlyToken0Capped` |
| `_getUnderlyingAssetsAmounts` | fee of token1 above the cap only | `testFuzz_Success_GetUnderlyingAssetsAmounts_getFeeAmounts_OnlyToken1Capped` |
| `_getUnderlyingAssetsAmounts` | fees of both tokens at or above the cap | `testFuzz_Success_GetUnderlyingAssetsAmounts_getFeeAmounts_Capped` |
| `_getPrincipalAmounts` | valid ticks and prices | `testFuzz_Success_getPrincipalAmounts` |
| `_getSqrtPriceX96` | price of token1 zero | `testFuzz_Success_getSqrtPriceX96_ZeroPriceToken1` |
| `_getSqrtPriceX96` | price ratio below 2^128 | `testFuzz_Success_getSqrtPriceX96` |
| `_getSqrtPriceX96` | price ratio at least 2^128, result truncated | `testFuzz_Success_getSqrtPriceX96_Overflow` |
| `_getSqrtPriceX96` | price of token0 above type(uint256).max / 1e28, reverts | `testFuzz_Revert_GetUnderlyingAssetsAmounts_Overflow_PriceToken0` |
| `_getFeeAmounts` | pool price below the range | `testFuzz_success_getFeeAmounts_outOfRangeRight` |
| `_getFeeAmounts` | pool price inside the range; pool tick exactly at the lower tick | `testFuzz_success_getFeeAmounts_positionInRange` |
| `_getFeeAmounts` | pool price above the range; pool tick exactly at the upper tick | `testFuzz_success_getFeeAmounts_outOfRangeLeft` |
| `_getFeeAmounts` | fee growth since the last update zero | `testFuzz_Success_GetUnderlyingAssetsAmounts` |
| `_getFeeAmounts` | fee growth positive on a non-zero last value | `testFuzz_success_getFeeAmounts_withFeeGrowthInsideLast_positionInRange` |
| `_getFeeAmounts` | fee growth wrapped past type(uint256).max | `testFuzz_Success_getFeeAmounts_FeeGrowthWrapped` |
| `getRiskFactors` | position not deposited | `testFuzz_Success_getRiskFactors`, `testFuzz_Success_getRiskFactors_DefaultV4AM` |
| `getRiskFactors` | position deposited | `testFuzz_Success_getRiskFactors_Deposited` |
| `getRiskFactors` | id without a position | `testFuzz_Revert_getRiskFactors_UnknownId` |
| `getRiskFactors` | position withdrawn, then burned | `testFuzz_Success_getRiskFactors_BurnedAfterWithdrawal` |
| `_calculateValueAndRiskFactors` | value summed, lowest factors scaled by the risk factor | `testFuzz_Success_calculateValueAndRiskFactors` |
| `getValue` | position not deposited, both ERC20 | `testFuzz_Success_getValue`, `testFuzz_Success_getValue_RiskFactors` |
| `getValue` | position not deposited, native token | `testFuzz_Success_getValue_NativeToken` |
| `getValue` | position deposited | `testFuzz_Success_getValue_Deposited` |
| `getValue` | position not deposited, liquidity zero | `testFuzz_Success_getValue_ZeroLiquidity` |
| `getValue` | id without a position | `testFuzz_Revert_getValue_UnknownId` |
| `processDirectDeposit` | caller not the hooks registry | `testFuzz_Revert_processDirectDeposit_NonRegistry` |
| `processDirectDeposit` | amount one, position added and exposures raised | `testFuzz_Success_processDirectDeposit_DepositAmountOne` |
| `processDirectDeposit` | amount one, native token | `testFuzz_Success_processDirectDeposit_NativeToken` |
| `processDirectDeposit` | amount one, liquidity zero | `testFuzz_Revert_processDirectDeposit_ZeroLiquidity` |
| `processDirectDeposit` | amount one, one underlying token not allowed | `testFuzz_Revert_processDirectDeposit_NonAllowedUnderlyingAsset` |
| `processDirectDeposit` | amount one, exposure of token0 above the max | `testFuzz_Revert_processDirectDeposit_ExposureToken0ExceedingMax` |
| `processDirectDeposit` | amount one, exposure of token1 above the max | `testFuzz_Revert_processDirectDeposit_ExposureToken1ExceedingMax` |
| `processDirectDeposit` | amount one, protocol usd exposure at or above the max | `testFuzz_Revert_processDirectDeposit_UsdExposureProtocolExceedsMax` |
| `processDirectDeposit` | amount zero, position never deposited | `testFuzz_Success_processDirectDeposit_DepositAmountZero_BeforeDeposit` |
| `processDirectDeposit` | amount zero, position deposited | `testFuzz_Success_processDirectDeposit_DepositAmountZero_AfterDeposit` |
| `processIndirectDeposit` | caller not the hooks registry | `testFuzz_Revert_processIndirectDeposit_NonRegistry` |
| `processIndirectDeposit` | delta one, position added | `testFuzz_Success_processIndirectDeposit_DepositAmountOne` |
| `processIndirectDeposit` | delta one, native token | `testFuzz_Success_processIndirectDeposit_NativeToken` |
| `processIndirectDeposit` | delta zero, position never deposited | `testFuzz_Success_processIndirectDeposit_DepositAmountZero_BeforeDeposit` |
| `processIndirectDeposit` | delta zero, position deposited | `testFuzz_Success_processIndirectDeposit_DepositAmountZero_AfterDeposit` |
| `processIndirectDeposit` | delta neither zero nor one, reverts | `testFuzz_Revert_processIndirectDeposit_BadDepositAmount` |
| `processDirectWithdrawal` | caller not the hooks registry | `testFuzz_Revert_processDirectWithdrawal_NonRegistry` |
| `processDirectWithdrawal` | amount one | `testFuzz_Success_processDirectWithdrawal_WithdrawAmountOne` |
| `processDirectWithdrawal` | native token | `testFuzz_Success_processDirectWithdrawal_NativeToken` |
| `processDirectWithdrawal` | amount zero, position never deposited | `testFuzz_Success_processDirectWithdrawal_WithdrawAmountZero_BeforeDeposit` |
| `processDirectWithdrawal` | amount zero, position deposited | `testFuzz_Success_processDirectWithdrawal_WithdrawAmountZero_AfterDeposit` |
| `processIndirectWithdrawal` | caller not the hooks registry | `testFuzz_Revert_processIndirectWithdrawal_NonRegistry` |
| `processIndirectWithdrawal` | delta minus one | `testFuzz_Success_processIndirectWithdrawal_WithdrawAmountOne` |
| `processIndirectWithdrawal` | native token | `testFuzz_Success_processIndirectWithdrawal_NativeToken` |
| `processIndirectWithdrawal` | delta zero, position never deposited | `testFuzz_Success_processIndirectWithdrawal_WithdrawAmountZero_BeforeDeposit` |
| `processIndirectWithdrawal` | delta zero, position deposited | `testFuzz_Success_processIndirectWithdrawal_WithdrawAmountZero_AfterDeposit` |
| `processIndirectWithdrawal` | delta below minus one | `testFuzz_Success_processIndirectWithdrawal_DeltaBelowMinusOne` |
| `processIndirectWithdrawal` | delta above zero | `testFuzz_Success_processIndirectWithdrawal_DeltaAboveZero` |

### 5.16 UniswapV4HooksRegistry

| Function | Regime combination | Test |
|---|---|---|
| `constructor` | default module deployed and marked as asset module | `testFuzz_Success_constructor` |
| `addAssetModule` | caller not the owner | `testFuzz_Revert_addAssetModule_OnlyOwner` |
| `addAssetModule` | module already added | `testFuzz_Revert_addAssetModule_NotUnique` |
| `addAssetModule` | new module | `testFuzz_Success_addAssetModule` |
| `setProtocol` | caller not the owner | `testFuzz_Revert_setProtocol_NonOwner` |
| `setProtocol` | hooks registry not added to the registry | `testFuzz_Revert_setProtocol_ProtocolNotAddedToReg` |
| `setProtocol` | position manager already added | `testFuzz_Revert_setProtocol_OverwriteExistingProtocol` |
| `setProtocol` | hooks registry added, position manager new | `testFuzz_Success_setProtocol` |
| `addHooks` | caller not an asset module | `testFuzz_Revert_addHooks_OnlyAssetModule` |
| `addHooks` | asset type not 2 | `testFuzz_Revert_addHooks_InvalidAssetType` |
| `addHooks` | hooks without a remove flag | `testFuzz_revert_addHooks_AssetAlreadyInRegistry` |
| `addHooks` | hooks with a remove flag already added | `testFuzz_Revert_addHooks_AssetAlreadyInRegistry_RemoveLiquidityFlag` |
| `addHooks` | new hooks with both remove flags | `testFuzz_success_addHooks` |
| `addHooks` | new hooks with the after remove flag only | `testFuzz_Success_inRegistry_OnlyAfterRemoveLiquidityFlag` |
| `addHooks` | new hooks with the before remove flag only | `testFuzz_Success_addHooks_OnlyBeforeRemoveLiquidityFlag` |
| `isAllowed` | caller is an asset module, asset allowed in the registry | `testFuzz_Success_isAllowListed_AMCaller_Positive` |
| `isAllowed` | caller is an asset module, asset not allowed | `testFuzz_Success_isAllowListed_AMCaller_Negative_NonAllowedUnderlyingAsset` |
| `isAllowed` | id never minted | `testFuzz_Success_isAllowed_NonAMCaller_Negative_UnknownId`, `testFuzz_Success_isAllowed_NonAMCaller_Negative_UnknownAsset` |
| `isAllowed` | id burned | `testFuzz_Success_isAllowed_NonAMCaller_Negative_BurnedId` |
| `isAllowed` | hooks with a remove flag, no module | `testFuzz_Success_isAllowListed_NonAMCaller_Negative_NonAllowedHook` |
| `isAllowed` | hooks with a remove flag, module added | `testFuzz_Success_isAllowed_NonAMCaller_SpecificV4AM` |
| `isAllowed` | default module, asset not the position manager | `testFuzz_Success_isAllowed_NonAMCaller_Negative_UnknownAssetIdOfPosition` |
| `isAllowed` | default module, one underlying token not allowed | `testFuzz_Success_isAllowListed_NonAMCaller_Negative_NonAllowedUnderlyingAsset` |
| `isAllowed` | default module, liquidity zero | `testFuzz_Success_isAllowed_NonAMCaller_Negative_ZeroLiquidity` |
| `isAllowed` | default module, allowed position | `testFuzz_Success_isAllowed_NonAMCaller_positive` |
| `inRegistry` | hooks without a remove flag | `testFuzz_Success_inRegistry_DefaultV4AM` |
| `inRegistry` | zero address hooks | `testFuzz_Success_inRegistry_ZeroAddress` |
| `inRegistry` | both remove flags, not added | `testFuzz_Success_inRegistry_False` |
| `inRegistry` | both remove flags, added | `testFuzz_Success_inRegistry_WithFlags` |
| `inRegistry` | after remove flag only, not added | `testFuzz_Success_inRegistry_False_OnlyAfterRemoveLiquidityFlag` |
| `inRegistry` | after remove flag only, added | `testFuzz_Success_inRegistry_OnlyAfterRemoveLiquidityFlag` |
| `inRegistry` | before remove flag only, not added | `testFuzz_Success_inRegistry_False_OnlyBeforeRemoveLiquidityFlag` |
| `inRegistry` | before remove flag only, added | `testFuzz_Success_inRegistry_OnlyBeforeRemoveLiquidityFlag` |
| `inRegistry` | hooks without a flag on removing liquidity | `testFuzz_Success_inRegistry_NoRemoveLiquidityFlag` |
| `getAssetModule` | id never minted | `testFuzz_Success_getAssetModule_InvalidTokenId` |
| `getAssetModule` | id burned | `testFuzz_Success_getAssetModule_BurnedId` |
| `getAssetModule` | pool without hooks | `testFuzz_Success_getAssetModule_DefaultV4AM_NoHooks` |
| `getAssetModule` | hooks without a remove flag | `testFuzz_Success_getAssetModule_DefaultV4AM` |
| `getAssetModule` | both remove flags, no module | `testFuzz_Success_getAssetModule_NoAM` |
| `getAssetModule` | both remove flags, module added | `testFuzz_Success_getAssetModule_SpecificV4AM` |
| `getAssetModule` | after remove flag only, no module | `testFuzz_Success_getAssetModule_NoAM_OnlyAfterRemoveLiquidityFlag` |
| `getAssetModule` | after remove flag only, module added | `testFuzz_Success_getAssetModule_SpecificV4AM_OnlyAfterRemoveLiquidityFlag` |
| `getAssetModule` | before remove flag only | `testFuzz_Success_getAssetModule_NoAM_OnlyBeforeRemoveLiquidityFlag`, `testFuzz_Success_getAssetModule_SpecificV4AM_OnlyBeforeRemoveLiquidityFlag` |
| `getValue` | no module, reverts | `testFuzz_Revert_getValue_NoAssetModule` |
| `getValue` | default module | `testFuzz_Success_getValue_valueInUsd`, `testFuzz_Success_getValue_RiskFactors` |
| `getValue` | specific module | `testFuzz_Success_getValue_SpecificV4AM` |
| `getValue` | id without a position, reverts | `testFuzz_Revert_getValue_UnknownId` |
| `setRiskParametersOfDerivedAM` | caller not the risk manager | `testFuzz_Revert_setRiskParametersOfDerivedAM_NonRiskManager` |
| `setRiskParametersOfDerivedAM` | risk manager, parameters set on the module | `testFuzz_Success_getRiskFactors_DefaultV4AM` |
| `getRiskFactors` | no module, reverts | `testFuzz_Revert_getRiskFactors_NoAssetModule` |
| `getRiskFactors` | default module; list of assets, forwarded to the registry | `testFuzz_Success_getRiskFactors_DefaultV4AM` |
| `getRiskFactors` | specific module | `testFuzz_Success_getRiskFactors_SpecificV4AM` |
| `getRiskFactors` | id without a position, reverts | `testFuzz_Revert_getRiskFactors_UnknownId` |
| `processDirectDeposit` | caller not the registry | `testFuzz_Revert_processDirectDeposit_NonRegistry` |
| `processDirectDeposit` | no module, reverts | `testFuzz_Revert_processDirectDeposit_NoAssetModule` |
| `processDirectDeposit` | default module, amount one | `testFuzz_Success_processDirectDeposit_DepositAmountOne` |
| `processDirectDeposit` | default module, amount zero, never deposited | `testFuzz_Success_processDirectDeposit_DepositAmountZero_BeforeDeposit` |
| `processDirectDeposit` | default module, amount zero, deposited | `testFuzz_Success_processDirectDeposit_DepositAmountZero_AfterDeposit` |
| `processDirectDeposit` | default module reverts, zero liquidity | `testFuzz_Revert_processDirectDeposit_ZeroLiquidity` |
| `processDirectDeposit` | default module reverts, exposure limits | `testFuzz_Revert_processDirectDeposit_ExposureToken0ExceedingMax`, `testFuzz_Revert_processDirectDeposit_ExposureToken1ExceedingMax`, `testFuzz_Revert_processDirectDeposit_UsdExposureProtocolExceedsMax` |
| `processDirectDeposit` | specific module | `testFuzz_Success_processDirectDeposit_SpecificV4AM` |
| `processIndirectDeposit` | caller not the registry | `testFuzz_Revert_processIndirectDeposit_NonRegistry` |
| `processIndirectDeposit` | no module, reverts | `testFuzz_Revert_processIndirectDeposit_NoAssetModule` |
| `processIndirectDeposit` | default module, delta one | `testFuzz_Success_processIndirectDeposit_DepositAmountOne` |
| `processIndirectDeposit` | default module, delta zero, never deposited | `testFuzz_Success_processIndirectDeposit_DepositAmountZero_BeforeDeposit` |
| `processIndirectDeposit` | default module, delta zero, deposited | `testFuzz_Success_processIndirectDeposit_DepositAmountZero_AfterDeposit` |
| `processIndirectDeposit` | default module reverts, bad delta | `testFuzz_Revert_processIndirectDeposit_BadDepositAmount` |
| `processIndirectDeposit` | specific module | `testFuzz_Success_processIndirectDeposit_SpecificV4AM` |
| `processDirectWithdrawal` | caller not the registry | `testFuzz_Revert_processDirectWithdrawal_NonRegistry` |
| `processDirectWithdrawal` | no module, reverts | `testFuzz_Revert_processDirectWithdrawal_NoAssetModule` |
| `processDirectWithdrawal` | default module, amount one | `testFuzz_Success_processDirectWithdrawal_WithdrawAmountOne` |
| `processDirectWithdrawal` | default module, amount zero, never deposited | `testFuzz_Success_processDirectWithdrawal_WithdrawAmountZero_BeforeDeposit` |
| `processDirectWithdrawal` | default module, amount zero, deposited | `testFuzz_Success_processDirectWithdrawal_WithdrawAmountZero_AfterDeposit` |
| `processDirectWithdrawal` | specific module | `testFuzz_Success_processDirectWithdrawal_SpecificV4AM` |
| `processIndirectWithdrawal` | caller not the registry | `testFuzz_Revert_processIndirectWithdrawal_NonRegistry` |
| `processIndirectWithdrawal` | no module, reverts | `testFuzz_Revert_processIndirectWithdrawal_NoAssetModule` |
| `processIndirectWithdrawal` | default module, delta minus one | `testFuzz_Success_processIndirectWithdrawal_WithdrawAmountOne` |
| `processIndirectWithdrawal` | default module, delta zero, never deposited | `testFuzz_Success_processIndirectWithdrawal_WithdrawAmountZero_BeforeDeposit` |
| `processIndirectWithdrawal` | default module, delta zero, deposited | `testFuzz_Success_processIndirectWithdrawal_WithdrawAmountZero_AfterDeposit` |
| `processIndirectWithdrawal` | specific module | `testFuzz_Success_processIndirectWithdrawal_SpecificV4AM` |
| `getUsdValueExposureToUnderlyingAssetAfterDeposit` | caller not an asset module | `testFuzz_Revert_getUsdValueExposureToUnderlyingAssetAfterDeposit_NonAssetModule` |
| `getUsdValueExposureToUnderlyingAssetAfterDeposit` | asset module, forwarded to the registry | `testFuzz_Success_getUsdValueExposureToUnderlyingAssetAfterDeposit` |
| `getUsdValueExposureToUnderlyingAssetAfterWithdrawal` | caller not an asset module | `testFuzz_Revert_getUsdValueExposureToUnderlyingAssetAfterWithdrawal_NonAssetModule` |
| `getUsdValueExposureToUnderlyingAssetAfterWithdrawal` | asset module, forwarded to the registry | `testFuzz_Success_getUsdValueExposureToUnderlyingAssetAfterWithdrawal` |
| `getValuesInUsdRecursive` | unknown asset, reverts | `testFuzz_Revert_getValuesInUsdRecursive_UnknownAsset` |
| `getValuesInUsdRecursive` | primary asset, forwarded to the registry | `testFuzz_Success_getValuesInUsdRecursive` |

### 5.17 Metadex03PoolAM

| Function | Regime combination | Test |
|---|---|---|
| `constructor` | deployment stores owner, registry, both factories and asset type | `testFuzz_Success_constructor` |
| `addAsset` | caller not the owner | `testFuzz_Revert_addAsset_NotOwner` |
| `addAsset` | pool of neither factory | `testFuzz_Revert_addAsset_InvalidPool` |
| `addAsset` | token 0 not allowed | `testFuzz_Revert_addAsset_Token0NotAllowed` |
| `addAsset` | token 1 not allowed | `testFuzz_Revert_addAsset_Token1NotAllowed` |
| `addAsset` | pool type neither stable nor volatile | `testFuzz_Revert_addAsset_InvalidPoolType` |
| `addAsset` | stable pool, token with more than 18 decimals | `testFuzz_Revert_addAsset_StablePool_MoreThan18Decimals` |
| `addAsset` | pool already added | `testFuzz_Revert_addAsset_AlreadyAdded` |
| `addAsset` | module not added to the registry | `testFuzz_Revert_addAsset_AssetModuleNotInRegistry` |
| `addAsset` | volatile pool, token decimals 0 to 18 | `testFuzz_Success_addAsset_VolatilePool` |
| `addAsset` | stable pool, token decimals 0 to 18 | `testFuzz_Success_addAsset_StablePool`, `testFuzz_Success_addAsset_StablePool_FuzzedDecimals` |
| `addAsset` | same token pair added from both factories | `testFuzz_Success_addAsset_SamePairInBothFactories` |
| `isAllowed` | pool not added | `testFuzz_Success_isAllowed_False` |
| `isAllowed` | pool added | `testFuzz_Success_isAllowed_True` |
| `_getUnderlyingAssets` | pool added | `testFuzz_Success_getUnderlyingAssets_InAssetModule` |
| `_getUnderlyingAssets` | pool not added | `testFuzz_Success_getUnderlyingAssets_NotInAssetModule` |
| `_getUnderlyingAssetsAmounts` | volatile pool, price of token 0 zero | `testFuzz_Success_getUnderlyingAssetsAmounts_Volatile_ZeroRate0` |
| `_getUnderlyingAssetsAmounts` | volatile pool, price of token 1 zero | `testFuzz_Success_getUnderlyingAssetsAmounts_Volatile_ZeroRate1` |
| `_getUnderlyingAssetsAmounts` | stable pool, price of token 0 zero | `testFuzz_Success_getUnderlyingAssetsAmounts_Stable_ZeroRate0` |
| `_getUnderlyingAssetsAmounts` | stable pool, price of token 1 zero | `testFuzz_Success_getUnderlyingAssetsAmounts_Stable_ZeroRate1` |
| `_getUnderlyingAssetsAmounts` | volatile pool, reserves off the trusted price | `testFuzz_Success_getUnderlyingAssetsAmounts_Volatile_NonZeroRate_NoPrecisionLoss`, `testFuzz_Success_getUnderlyingAssetsAmounts_Volatile_NonZeroRate_WithPrecisionLoss` |
| `_getUnderlyingAssetsAmounts` | volatile pool, reserves balanced against the trusted price | `testFuzz_Success_getUnderlyingAssetsAmounts_Volatile_Balanced` |
| `_getUnderlyingAssetsAmounts` | volatile pool, reserves moved at constant product | `testFuzz_Success_getUnderlyingAssetsAmounts_Volatile_ReserveShiftKeepsValue` |
| `_getUnderlyingAssetsAmounts` | volatile pool, product of the reserves overflows | `testFuzz_Revert_getUnderlyingAssetsAmounts_Volatile_KOverflows` |
| `_getUnderlyingAssetsAmounts` | volatile pool, trusted reserve calculation overflows | `testFuzz_Revert_getUnderlyingAssetsAmounts_Volatile_OverflowReserve0` |
| `_getUnderlyingAssetsAmounts` | volatile pool, amount of token 0 overflows | `testFuzz_Revert_getUnderlyingAssetsAmounts_Volatile_OverflowUnderlyingAssetAmount0` |
| `_getUnderlyingAssetsAmounts` | volatile pool, amount of token 1 overflows | `testFuzz_Revert_getUnderlyingAssetsAmounts_Volatile_OverflowUnderlyingAssetAmount1` |
| `_getUnderlyingAssetsAmounts` | stable pool, invariant overflows | `testFuzz_Revert_getUnderlyingAssetsAmounts_Stable_KOverflows` |
| `_getUnderlyingAssetsAmounts` | stable pool, amount of token 0 overflows | `testFuzz_Revert_getUnderlyingAssetsAmounts_Stable_OverflowUnderlyingAssetAmount0` |
| `_getUnderlyingAssetsAmounts` | stable pool, amount of token 1 overflows | `testFuzz_Revert_getUnderlyingAssetsAmounts_Stable_OverflowUnderlyingAssetAmount1` |
| `_getUnderlyingAssetsAmounts` | stable pool, trusted price of token 0 lower | `testFuzz_Success_getUnderlyingAssetsAmounts_Stable_NonZeroRate`, `testFuzz_Success_getUnderlyingAssetsAmounts_Stable_LargeKExtremeRatio` |
| `_getUnderlyingAssetsAmounts` | stable pool, trusted price of token 1 lower | `testFuzz_Success_getUnderlyingAssetsAmounts_Stable_NonZeroRate`, `testFuzz_Success_getUnderlyingAssetsAmounts_Stable_Equilibrium` |
| `_getUnderlyingAssetsAmounts` | stable pool, trusted prices equal, reserves balanced | `testFuzz_Success_getUnderlyingAssetsAmounts_Stable_Parity` |
| `_getUnderlyingAssetsAmounts` | stable pool, trusted prices one unit apart | `testFuzz_Success_getUnderlyingAssetsAmounts_Stable_NearParityLargePrices` |
| `_getUnderlyingAssetsAmounts` | stable pool, price ratio down to one wei | `testFuzz_Success_getUnderlyingAssetsAmounts_Stable_RatioDownToOneWei` |
| `_getUnderlyingAssetsAmounts` | stable pool, reserve ratio rounds to zero | `testFuzz_Success_getUnderlyingAssetsAmounts_Stable_PricesTooFarApart` |
| `_getUnderlyingAssetsAmounts` | stable pool, value under the square root is a perfect square | `testFuzz_Success_getUnderlyingAssetsAmounts_Stable_PerfectSquare` |
| `_getUnderlyingAssetsAmounts` | stable pool, reserves moved by a swap | `testFuzz_Success_getUnderlyingAssetsAmounts_Stable_TestFormulas` |
| `_getUnderlyingAssetsAmounts` | volatile pool, swap moves the reserves away from the external price | `testFuzz_Success_getUnderlyingAssetsAmounts_Volatile_TestFormulas` |
| `_calculateValueAndRiskFactors` | either token with the lower risk factors, protocol risk factor applied | `testFuzz_Success_calculateValueAndRiskFactors` |
| `_calculateValueAndRiskFactors` | value of the underlying assets overflows | `testFuzz_Revert_calculateValueAndRiskFactors_ValueOverflows` |
| `getRiskFactors` | stable or volatile pool, either token with the lower risk factors | `testFuzz_Success_getRiskFactors` |
| `setRiskParameters` | caller not the registry | `testFuzz_Revert_setRiskParameters_NonRegistry` |
| `setRiskParameters` | risk factor above 10000 | `testFuzz_Revert_setRiskParameters_RiskFactorNotInLimits` |
| `setRiskParameters` | caller the registry, valid risk factor | `testFuzz_Success_setRiskParameters` |
| `processDirectDeposit` | caller not the registry | `testFuzz_Revert_processDirectDeposit_NonRegistry` |
| `processDirectDeposit` | pool position of this module deposited | `testFuzz_Success_processDirectDeposit` |
| `processIndirectDeposit` | caller not the registry | `testFuzz_Revert_processIndirectDeposit_NonRegistry` |
| `processIndirectDeposit` | pool of this module deposited as underlying asset | `testFuzz_Success_processIndirectDeposit` |
| `processDirectWithdrawal` | caller not the registry | `testFuzz_Revert_processDirectWithdrawal_NonRegistry` |
| `processDirectWithdrawal` | pool position of this module withdrawn | `testFuzz_Success_processDirectWithdrawal` |
| `processIndirectWithdrawal` | caller not the registry | `testFuzz_Revert_processIndirectWithdrawal_NonRegistry` |
| `processIndirectWithdrawal` | pool of this module withdrawn as underlying asset | `testFuzz_Success_processIndirectWithdrawal` |

### 5.18 Metadex03CLAM

| Function | Regime combination | Test |
|---|---|---|
| `constructor` | deployment stores owner, registry, position manager, factory and asset type | `testFuzz_Success_constructor` |
| `setProtocol` | caller not the owner | `testFuzz_Revert_setProtocol_NonOwner` |
| `setProtocol` | module not added to the registry | `testFuzz_Revert_setProtocol_ProtocolNotAddedToReg` |
| `setProtocol` | position manager already added | `testFuzz_Revert_setProtocol_OverwriteExistingProtocol` |
| `setProtocol` | module added, position manager new | `testFuzz_Success_setProtocol` |
| `_addAsset` | id above `type(uint96).max` | `testFuzz_Revert_addAsset_IdTooLarge` |
| `_addAsset` | id never minted | `testFuzz_Revert_addAsset_UnknownId` |
| `_addAsset` | id burned | `testFuzz_Revert_addAsset_BurnedId` |
| `_addAsset` | position without liquidity | `testFuzz_Revert_addAsset_ZeroLiquidity` |
| `_addAsset` | position with liquidity | `testFuzz_Success_addAsset` |
| `processDirectDeposit` | caller not the registry | `testFuzz_Revert_processDirectDeposit_NonRegistry` |
| `processDirectDeposit` | amount one, position without liquidity | `testFuzz_Revert_processDirectDeposit_ZeroLiquidity` |
| `processDirectDeposit` | amount one, exposure of token 0 above its cap | `testFuzz_Revert_processDirectDeposit_ExposureToken0ExceedingMax` |
| `processDirectDeposit` | amount one, exposure of token 1 above its cap | `testFuzz_Revert_processDirectDeposit_ExposureToken1ExceedingMax` |
| `processDirectDeposit` | amount one, underlying token not added to the registry | `testFuzz_Revert_processDirectDeposit_NonAllowedUnderlyingAsset` |
| `processDirectDeposit` | amount one, usd exposure of the protocol above its cap | `testFuzz_Revert_processDirectDeposit_UsdExposureProtocolExceedsMax` |
| `processDirectDeposit` | amount one, within the caps | `testFuzz_Success_processDirectDeposit_DepositAmountOne` |
| `processDirectDeposit` | amount zero, position never deposited | `testFuzz_Success_processDirectDeposit_DepositAmountZero_BeforeDeposit` |
| `processDirectDeposit` | amount zero, position deposited, liquidity raised since | `testFuzz_Success_processDirectDeposit_DepositAmountZero_AfterDeposit` |
| `processIndirectDeposit` | caller not the registry | `testFuzz_Revert_processIndirectDeposit_NonRegistry` |
| `processIndirectDeposit` | delta neither zero nor one | `testFuzz_Revert_processIndirectDeposit_BadDepositAmount` |
| `processIndirectDeposit` | delta one, position without liquidity | `testFuzz_Revert_processIndirectDeposit_ZeroLiquidity` |
| `processIndirectDeposit` | delta one | `testFuzz_Success_processIndirectDeposit_DepositAmountOne` |
| `processIndirectDeposit` | delta zero, position never deposited | `testFuzz_Success_processIndirectDeposit_DepositAmountZero_BeforeDeposit` |
| `processIndirectDeposit` | delta zero, position deposited, liquidity raised since | `testFuzz_Success_processIndirectDeposit_DepositAmountZero_AfterDeposit` |
| `processDirectWithdrawal` | caller not the registry | `testFuzz_Revert_processDirectWithdrawal_NonRegistry` |
| `processDirectWithdrawal` | amount one, position deposited, stored liquidity removed | `testFuzz_Success_processDirectWithdrawal_WithdrawAmountOne` |
| `processDirectWithdrawal` | amount zero, position never deposited | `testFuzz_Success_processDirectWithdrawal_WithdrawAmountZero_BeforeDeposit` |
| `processDirectWithdrawal` | amount zero, position deposited | `testFuzz_Success_processDirectWithdrawal_WithdrawAmountZero_AfterDeposit` |
| `processIndirectWithdrawal` | caller not the registry | `testFuzz_Revert_processIndirectWithdrawal_NonRegistry` |
| `processIndirectWithdrawal` | delta minus one | `testFuzz_Success_processIndirectWithdrawal_WithdrawAmountOne` |
| `processIndirectWithdrawal` | delta zero, position never deposited | `testFuzz_Success_processIndirectWithdrawal_WithdrawAmountZero_BeforeDeposit` |
| `processIndirectWithdrawal` | delta zero, position deposited | `testFuzz_Success_processIndirectWithdrawal_WithdrawAmountZero_AfterDeposit` |
| `processIndirectWithdrawal` | delta below minus one | `testFuzz_Success_processIndirectWithdrawal_DeltaBelowMinusOne` |
| `processIndirectWithdrawal` | delta above zero | `testFuzz_Success_processIndirectWithdrawal_DeltaAboveZero` |
| `setRiskParameters` | caller not the registry | `testFuzz_Revert_setRiskParameters_NonRegistry` |
| `setRiskParameters` | risk factor above 10000 | `testFuzz_Revert_setRiskParameters_RiskFactorNotInLimits` |
| `setRiskParameters` | caller the registry, valid risk factor | `testFuzz_Success_setRiskParameters` |
| `isAllowed` | asset not the position manager | `testFuzz_Success_isAllowed_Negative_UnknownAsset` |
| `isAllowed` | id never minted | `testFuzz_Success_isAllowed_Negative_UnknownId` |
| `isAllowed` | id burned | `testFuzz_Success_isAllowed_Negative_BurnedId` |
| `isAllowed` | one underlying token not allowed | `testFuzz_Success_isAllowed_Negative_NonAllowedUnderlyingAsset` |
| `isAllowed` | position without liquidity | `testFuzz_Success_isAllowed_Negative_ZeroLiquidity` |
| `isAllowed` | both tokens allowed, liquidity non-zero | `testFuzz_Success_isAllowed_Positive` |
| `isAllowed` | asset not the position manager, id of a position | `testFuzz_Success_isAllowed_Negative_UnknownAssetIdOfPosition` |
| `isAllowed` | both underlying tokens not allowed | `testFuzz_Success_isAllowed_Negative_BothUnderlyingAssetsNonAllowed` |
| `isAllowed` | one underlying token not allowed, liquidity zero | `testFuzz_Success_isAllowed_Negative_NonAllowedUnderlyingAssetAndZeroLiquidity` |
| `_getUnderlyingAssets` | keys stored for the position | `testFuzz_Success_getUnderlyingAssets_InAssetModule` |
| `_getUnderlyingAssets` | keys not stored, position exists | `testFuzz_Success_getUnderlyingAssets_NotInAssetModule` |
| `_getPosition` | position deposited, liquidity changed at the manager since | `testFuzz_Success_getPosition_InAssetModule` |
| `_getPosition` | position not deposited | `testFuzz_Success_getPosition_NotInAssetModule` |
| `_getSqrtPriceX96` | price of token 1 zero | `testFuzz_Success_getSqrtPriceX96_ZeroPriceToken1` |
| `_getSqrtPriceX96` | price of token 0 zero, price of token 1 non-zero | `testFuzz_Success_getUnderlyingAssetsAmounts_ZeroPriceToken0` |
| `_getSqrtPriceX96` | price ratio within the uint160 range | `testFuzz_Success_getSqrtPriceX96` |
| `_getSqrtPriceX96` | square root price truncated to uint160 | `testFuzz_Success_getSqrtPriceX96_Overflow` |
| `_getSqrtPriceX96` | price of token 0 overflows the ratio | `testFuzz_Revert_getUnderlyingAssetsAmounts_Overflow_PriceToken0` |
| `_getPrincipalAmounts` | trusted price below the range | `testFuzz_Success_getUnderlyingAssetsAmounts_ZeroPriceToken0` |
| `_getPrincipalAmounts` | trusted price inside the range | `testFuzz_Success_getUnderlyingAssetsAmounts_PoolPriceMovedBySwap` |
| `_getPrincipalAmounts` | trusted price above the range | `testFuzz_Success_getUnderlyingAssetsAmounts_ZeroPriceToken1` |
| `_getPrincipalAmounts` | any range and price ratio, amounts match the liquidity formula | `testFuzz_Success_getPrincipalAmounts` |
| `_getFeeAmounts` | pool tick below the range | `testFuzz_Success_getFeeAmounts_BelowRange` |
| `_getFeeAmounts` | pool tick inside the range; pool tick equal to the lower tick | `testFuzz_Success_getFeeAmounts_InRange` |
| `_getFeeAmounts` | pool tick above the range; pool tick equal to the upper tick | `testFuzz_Success_getFeeAmounts_AboveRange` |
| `_getFeeAmounts` | fee growth wrapped past `type(uint256).max` | `testFuzz_Success_getFeeAmounts_FeeGrowthWrapped` |
| `_getFeeAmounts` | no fee growth, fees already owed | `testFuzz_Success_getFeeAmounts_TokensOwed` |
| `_getUnderlyingAssetsAmounts` | amount zero | `testFuzz_Success_getUnderlyingAssetsAmounts_AmountIsZero` |
| `_getUnderlyingAssetsAmounts` | rate of token 0 overflows | `testFuzz_Revert_getUnderlyingAssetsAmounts_Overflow_PriceToken0` |
| `_getUnderlyingAssetsAmounts` | rate of token 1 overflows | `testFuzz_Revert_getUnderlyingAssetsAmounts_Overflow_PriceToken1` |
| `_getUnderlyingAssetsAmounts` | decimals 0 to 18, no fees | `testFuzz_Success_getUnderlyingAssetsAmounts` |
| `_getUnderlyingAssetsAmounts` | position without liquidity | `testFuzz_Success_getUnderlyingAssetsAmounts_ZeroLiquidity` |
| `_getUnderlyingAssetsAmounts` | price of token 0 zero | `testFuzz_Success_getUnderlyingAssetsAmounts_ZeroPriceToken0` |
| `_getUnderlyingAssetsAmounts` | price of token 1 zero | `testFuzz_Success_getUnderlyingAssetsAmounts_ZeroPriceToken1` |
| `_getUnderlyingAssetsAmounts` | fees of both tokens at or below the cap | `testFuzz_Success_getUnderlyingAssetsAmounts_NoFeesCapped` |
| `_getUnderlyingAssetsAmounts` | fee of token 0 capped | `testFuzz_Success_getUnderlyingAssetsAmounts_FeeToken0Capped` |
| `_getUnderlyingAssetsAmounts` | fee of token 1 capped | `testFuzz_Success_getUnderlyingAssetsAmounts_FeeToken1Capped` |
| `_getUnderlyingAssetsAmounts` | fees of both tokens capped | `testFuzz_Success_getUnderlyingAssetsAmounts_BothFeesCapped` |
| `_getUnderlyingAssetsAmounts` | pool price moved by a swap | `testFuzz_Success_getUnderlyingAssetsAmounts_PoolPriceMovedBySwap` |
| `getValue` | id never minted | `testFuzz_Revert_getValue_UnknownId` |
| `getValue` | amount zero | `testFuzz_Success_getValue_ZeroAmount` |
| `getValue` | position not deposited, decimals 0 to 18 | `testFuzz_Success_getValue_valueInUsd` |
| `getValue` | position deposited, liquidity raised by someone else | `testFuzz_Success_getValue_LiquidityIncreasedAfterDeposit` |
| `getValue` | risk factors of the position | `testFuzz_Success_getValue_RiskFactors` |
| `getRiskFactors` | position not deposited | `testFuzz_Success_getRiskFactors_NotDeposited` |
| `getRiskFactors` | position deposited | `testFuzz_Success_getRiskFactors_Deposited` |
| `getRiskFactors` | position withdrawn, then burned | `testFuzz_Success_getRiskFactors_BurnedAfterWithdrawal` |
| `_calculateValueAndRiskFactors` | either token with the lower risk factors, protocol risk factor applied | `testFuzz_Success_calculateValueAndRiskFactors` |
| `_calculateValueAndRiskFactors` | value of the underlying assets overflows | `testFuzz_Revert_calculateValueAndRiskFactors_ValueOverflows` |

### 5.19 WrappedMetadex03AM

| Function | Regime combination | Test |
|---|---|---|
| `constructor` | deployment stores registry, name, symbol and asset type | `testFuzz_Success_constructor` |
| `initialize` | caller not the owner | `testFuzz_Revert_initialize_NotOwner` |
| `initialize` | module not added to the registry | `testFuzz_Revert_initialize_AssetModuleNotInRegistry` |
| `initialize` | already initialized | `testFuzz_Revert_initialize_AlreadyInitialized` |
| `initialize` | module added, first call | `testFuzz_Success_initialize` |
| `addAsset` | pool not allowed | `testFuzz_Revert_addAsset_PoolNotAllowed` |
| `addAsset` | allowed stable or volatile pool | `testFuzz_Success_addAsset` |
| `mint` | zero amount | `testFuzz_Revert_mint_ZeroAmount` |
| `mint` | pool not added | `testFuzz_Revert_mint_PoolNotAllowed` |
| `mint` | pool tokens cannot be pulled from the caller | `testFuzz_Revert_mint_TransferFails` |
| `mint` | first position of the pool, total wrapped zero | `testFuzz_Success_mint_TotalWrappedIsZero` |
| `mint` | other positions wrapped, fees of the pool pending | `testFuzz_Success_mint_TotalWrappedGreaterThan0` |
| `mint` | total wrapped overflows uint128 | `testFuzz_Revert_mint_TotalWrappedOverflows` |
| `mint` | recipient contract refuses erc721 | `testFuzz_Revert_mint_RecipientRefusesERC721` |
| `mint` | reentered call | `testFuzz_Revert_mint_Reentered` |
| `increaseLiquidity` | zero amount | `testFuzz_Revert_increaseLiquidity_ZeroAmount` |
| `increaseLiquidity` | live position of another owner; position never minted or burned | `testFuzz_Revert_increaseLiquidity_NotOwner` |
| `increaseLiquidity` | pool tokens cannot be pulled from the caller | `testFuzz_Revert_increaseLiquidity_TransferFails` |
| `increaseLiquidity` | live position, fees pending and stored | `testFuzz_Success_increaseLiquidity` |
| `increaseLiquidity` | total wrapped overflows uint128 | `testFuzz_Revert_increaseLiquidity_TotalWrappedOverflows` |
| `increaseLiquidity` | reentered call | `testFuzz_Revert_mint_Reentered` |
| `burn` | position never minted; position already burned | `testFuzz_Revert_burn_NonExistingPosition` |
| `burn` | live position of another owner | `testFuzz_Revert_burn_NotOwner` |
| `burn` | live position, fees owed | `testFuzz_Success_burn` |
| `decreaseLiquidity` | zero amount | `testFuzz_Revert_decreaseLiquidity_ZeroAmount` |
| `decreaseLiquidity` | live position of another owner; position never minted or burned | `testFuzz_Revert_decreaseLiquidity_NotOwner` |
| `decreaseLiquidity` | amount above the wrapped amount | `testFuzz_Revert_decreaseLiquidity_RemainingBalanceTooLow` |
| `decreaseLiquidity` | part of the position, fees owed | `testFuzz_Success_decreaseLiquidity_PartialWithdraw` |
| `decreaseLiquidity` | whole position, position burned, fees owed | `testFuzz_Success_decreaseLiquidity_FullWithdraw` |
| `decreaseLiquidity` | no fees owed for a token | `testFuzz_Success_decreaseLiquidity_NoFeesOwedForToken` |
| `decreaseLiquidity` | reentered call | `testFuzz_Revert_mint_Reentered` |
| `claimFees` | position never minted; position burned | `testFuzz_Revert_claimFees_NonExistingPosition` |
| `claimFees` | live position of another owner | `testFuzz_Revert_claimFees_NotOwner` |
| `claimFees` | live position, fees owed | `testFuzz_Success_claimFees` |
| `claimFees` | two pools sharing a token | `testFuzz_Success_claimFees_TwoPoolsSharedToken` |
| `claimFees` | no fees owed for a token | `testFuzz_Success_claimFees_NoFeesOwedForToken` |
| `claimFees` | reentered call | `testFuzz_Revert_mint_Reentered` |
| `skim` | caller not the owner | `testFuzz_Revert_skim_NotOwner` |
| `skim` | pool not added | `testFuzz_Revert_skim_NonExistingPool` |
| `skim` | total wrapped zero | `testFuzz_Success_skim_ZeroTotalWrapped` |
| `skim` | total wrapped non-zero, surplus of pool tokens; balance equal to total wrapped | `testFuzz_Success_skim_NonZeroTotalWrapped` |
| `skim` | reentered call | `testFuzz_Revert_mint_Reentered` |
| `_claimFees` | fees of the pool claimed for the module | `testFuzz_Success_getCurrentFees_NonZeroWrapped_ExactBalanceOf` |
| `_getCurrentFees` | total wrapped zero | `testFuzz_Success_getCurrentFees_ZeroWrapped` |
| `_getCurrentFees` | module balance equal to total wrapped | `testFuzz_Success_getCurrentFees_NonZeroWrapped_ExactBalanceOf` |
| `_getCurrentFees` | module balance above total wrapped | `testFuzz_Success_getCurrentFees_NonZeroWrapped_ExcessBalanceOf` |
| `_getCurrentFees` | fees pending from swaps | `testFuzz_Success_getCurrentFees_MatchesPendingFees` |
| `_getFeeBalances` | total wrapped zero | `testFuzz_Success_getFeeBalances_ZeroTotalWrapped` |
| `_getFeeBalances` | total wrapped non-zero, position with liquidity | `testFuzz_Success_getFeeBalances_NonZeroTotalWrapped` |
| `_getFeeBalances` | total wrapped non-zero, position without liquidity | `testFuzz_Success_mint_TotalWrappedGreaterThan0`, `testFuzz_Success_skim_NonZeroTotalWrapped` |
| `_getFeeBalances` | token 0 fee times 1e18 overflows | `testFuzz_Revert_getFeeBalances_NonZeroTotalWrapped_OverflowDeltaFee0PerLiquidity_MulDivDown` |
| `_getFeeBalances` | token 1 fee times 1e18 overflows | `testFuzz_Revert_getFeeBalances_NonZeroTotalWrapped_OverflowDeltaFee1PerLiquidity_MulDivDown` |
| `_getFeeBalances` | token 0 fee per liquidity capped, counter wrapped | `testFuzz_Success_getFeeBalances_NonZeroTotalWrapped_CapDeltaFee0PerLiquidity` |
| `_getFeeBalances` | token 1 fee per liquidity capped, counter wrapped | `testFuzz_Success_getFeeBalances_NonZeroTotalWrapped_CapDeltaFee1PerLiquidity` |
| `_getFeeBalances` | token 0 new fee of the position above uint128 | `testFuzz_Revert_getFeeBalances_NonZeroTotalWrapped_OverflowDeltaFee0` |
| `_getFeeBalances` | token 1 new fee of the position above uint128 | `testFuzz_Revert_getFeeBalances_NonZeroTotalWrapped_OverflowDeltaFee1` |
| `_getFeeBalances` | token 0 stored plus new fee above uint128 | `testFuzz_Revert_getFeeBalances_NonZeroTotalWrapped_OverflowFee0` |
| `_getFeeBalances` | token 1 stored plus new fee above uint128 | `testFuzz_Revert_getFeeBalances_NonZeroTotalWrapped_OverflowFee1` |
| `feesOf` | live position | `testFuzz_Success_feesOf` |
| `feesOf` | position never minted or burned | `testFuzz_Success_feesOf_NonExistingPosition` |
| `totalWrapped` | any pool state | `testFuzz_Success_totalWrapped` |
| `isAllowed` | other asset | `testFuzz_Success_isAllowed_False_BadAsset` |
| `isAllowed` | id above the last minted id | `testFuzz_Success_isAllowed_False_BadId` |
| `isAllowed` | id below the last minted id; id equal to the last minted id | `testFuzz_Success_isAllowed_True` |
| `_getUnderlyingAssets` | position with a pool | `testFuzz_Success_getUnderlyingAssets` |
| `_getUnderlyingAssets` | position never minted or burned | `testFuzz_Success_getUnderlyingAssets_NonExistingPosition` |
| `_getUnderlyingAssetsAmounts` | amount zero | `testFuzz_Success_getUnderlyingAssetsAmounts_amountIsZero` |
| `_getUnderlyingAssetsAmounts` | amount non-zero | `testFuzz_Success_getUnderlyingAssetsAmounts_amountGreaterThan0` |
| `_calculateValueAndRiskFactors` | value non-zero, weighted risk factors | `testFuzz_Success_calculateValueAndRiskFactors_NonZeroValueInUsd` |
| `_calculateValueAndRiskFactors` | value zero | `testFuzz_Success_calculateValueAndRiskFactors_ZeroValueInUsd` |
| `_calculateValueAndRiskFactors` | value of the underlying assets overflows | `testFuzz_Revert_calculateValueAndRiskFactors_ValueOverflows` |
| `getRiskFactors` | position value zero | `testFuzz_Success_getRiskFactors_ZeroValueInUsd` |
| `getRiskFactors` | position value non-zero, fees pending | `testFuzz_Success_getRiskFactors_NonZeroValueInUsd` |
| `setBaseURI` | caller not the owner | `testFuzz_Revert_setBaseURI_NonOwner` |
| `setBaseURI` | caller the owner | `testFuzz_Success_setBaseURI` |
| `tokenURI` | base uri set | `testFuzz_Success_tokenURI_NonEmptyBaseURI` |
| `tokenURI` | base uri empty | `testFuzz_Success_tokenURI_EmptyBaseURI` |
| `setRiskParameters` | caller not the registry | `testFuzz_Revert_setRiskParameters_NonRegistry` |
| `setRiskParameters` | risk factor above 10000 | `testFuzz_Revert_setRiskParameters_RiskFactorNotInLimits` |
| `setRiskParameters` | caller the registry, valid risk factor | `testFuzz_Success_setRiskParameters` |
| `processDirectDeposit` | caller not the registry | `testFuzz_Revert_processDirectDeposit_NonRegistry` |
| `processDirectDeposit` | wrapped position deposited | `testFuzz_Success_processDirectDeposit` |
| `processIndirectDeposit` | caller not the registry | `testFuzz_Revert_processIndirectDeposit_NonRegistry` |
| `processIndirectDeposit` | wrapped position deposited as underlying asset | `testFuzz_Success_processIndirectDeposit` |
| `processDirectWithdrawal` | caller not the registry | `testFuzz_Revert_processDirectWithdrawal_NonRegistry` |
| `processDirectWithdrawal` | wrapped position withdrawn | `testFuzz_Success_processDirectWithdrawal` |
| `processIndirectWithdrawal` | caller not the registry | `testFuzz_Revert_processIndirectWithdrawal_NonRegistry` |
| `processIndirectWithdrawal` | wrapped position withdrawn as underlying asset | `testFuzz_Success_processIndirectWithdrawal` |
| `transferFrom` | fees not claimed, they go to the recipient | `testFuzz_Success_transferFrom` |

### 5.20 AbstractStakingAM

| Function | Regime combination | Test |
|---|---|---|
| `addAsset` | asset already added, state untouched | `testFuzz_Success_addAsset_AlreadyAdded` |
| `mint` | surplus from earlier claims in the balance | `testFuzz_Success_mint_BookedSurplusNotCredited` |
| `increaseLiquidity` | surplus from earlier claims in the balance | `testFuzz_Success_increaseLiquidity_BookedSurplusNotCredited` |
| `decreaseLiquidity` | three owners, stakes and rewards in turn | `testFuzz_Success_decreaseLiquidity_ValidAccountingFlow` |
| `decreaseLiquidity` | surplus from earlier claims in the balance | `testFuzz_Success_decreaseLiquidity_BookedSurplusNotCredited` |
| `burn` | reward above zero | `testFuzz_Success_burn_NonZeroReward` |
| `burn` | reward zero | `testFuzz_Success_burn_ZeroReward` |
| `claimReward` | caller not the owner of the position | `testFuzz_Revert_claimReward_NotOwner` |
| `claimReward` | reward above zero | `testFuzz_Success_claimReward_NonZeroReward` |
| `claimReward` | reward zero | `testFuzz_Success_claimReward_ZeroReward` |
| `claimReward` | surplus from earlier claims in the balance | `testFuzz_Success_claimReward_BookedSurplusNotCredited` |
| `claimReward` | reward tokens sent to the module | `testFuzz_Success_claimReward_DonationNotCredited` |
| `claimSurplus` | reward tokens sent to the module, no position | `testFuzz_Success_claimSurplus_Donation` |
| `claimSurplus` | surplus from earlier claims | `testFuzz_Success_claimSurplus_Booked` |
| `claimSurplus` | surplus from earlier claims and reward tokens sent to the module | `testFuzz_Success_claimSurplus_BookedAndDonation` |
| `claimSurplus` | reward tokens sent to the module before a claim | `testFuzz_Success_claimSurplus_DonationThenInteraction` |
| `claimSurplus` | reward tokens sent to the module before each of two claims | `testFuzz_Success_claimSurplus_TwoDonationsAcrossTwoInteractions` |
| `claimableSurplus` | nothing to claim | `testFuzz_Success_claimSurplus_NothingToClaim` |
| `claimableSurplus` | reward tokens sent to the module | `testFuzz_Success_claimSurplus_Donation` |
| `claimableSurplus` | surplus from earlier claims | `testFuzz_Success_claimSurplus_Booked` |
| `claimableSurplus` | surplus from earlier claims and reward tokens sent to the module | `testFuzz_Success_claimSurplus_BookedAndDonation` |
| `totalStaked` | any total | `testFuzz_Success_totalStaked` |
| `_getRewardBalances` | nothing staked | `testFuzz_Success_getRewardBalances_ZeroTotalStaked` |
| `_getRewardBalances` | stake above zero | `testFuzz_Success_getRewardBalances_NonZeroTotalStaked` |
| `_getRewardBalances` | reward per token above uint128, capped | `testFuzz_Success_getRewardBalances_NonZeroTotalStaked_CapDeltaRewardPerToken` |
| `_getRewardBalances` | reward per token does not fit in a uint256 | `testFuzz_Revert_getRewardBalances_NonZeroTotalStaked_OverflowDeltaRewardPerToken_MulDivDown` |
| `_getRewardBalances` | reward of the position does not fit | `testFuzz_Revert_getRewardBalances_NonZeroTotalStaked_OverflowDeltaRewardPosition` |
| `_getRewardBalances` | reward plus earlier reward of the position does not fit | `testFuzz_Revert_getRewardBalances_NonZeroTotalStaked_OverflowLastRewardPosition` |

### 5.21 StakedMetadex03AM

| Function | Regime combination | Test |
|---|---|---|
| `constructor` | stable factory that is not stable | `testFuzz_Revert_constructor_GaugeFactoryNotValid_StableNotStable` |
| `constructor` | volatile factory that is stable | `testFuzz_Revert_constructor_GaugeFactoryNotValid_VolatileIsStable` |
| `constructor` | factory with another leaf voter | `testFuzz_Revert_constructor_GaugeFactoryNotValid_LeafVoterMismatch` |
| `constructor` | emissions handler answers malformed or reverts with data | `testFuzz_Revert_constructor_HandlerNotValid_MalformedAnswer`, `testFuzz_Revert_constructor_HandlerNotValid_RevertsWithData` |
| `constructor` | surplus recipient zero or the module | `testFuzz_Revert_constructor_RecipientNotValid`, `testFuzz_Revert_constructor_RecipientNotValid_AssetModule` |
| `constructor` | chain leaf | `testFuzz_Success_constructor_Leaf` |
| `constructor` | chain root | `testFuzz_Success_constructor_Root` |
| `initialize` | caller not the owner | `testFuzz_Revert_initialize_NotOwner` |
| `initialize` | reward token not allowed | `testFuzz_Revert_initialize_RewardTokenNotAllowed` |
| `initialize` | already initialized | `testFuzz_Revert_initialize_AlreadyInitialized` |
| `initialize` | first call by the owner | `testFuzz_Success_initialize` |
| `addAsset` | gauge not registered | `testFuzz_Revert_addAsset_GaugeNotValid_NotRegistered` |
| `addAsset` | gauge of another pool | `testFuzz_Revert_addAsset_GaugeNotValid_WrongPool` |
| `addAsset` | gauge of a foreign factory | `testFuzz_Revert_addAsset_GaugeNotValid_ForeignGaugeFactory` |
| `addAsset` | pool not allowed | `testFuzz_Revert_addAsset_PoolNotAllowed` |
| `addAsset` | pool already has a gauge set | `testFuzz_Revert_addAsset_AssetAlreadySet` |
| `addAsset` | first gauge of the pool, owner or any caller | `testFuzz_Success_addAsset`, `testFuzz_Success_addAsset_NonOwner` |
| `addAsset` | gauge penalty set | `testFuzz_Success_addAsset_PenaltyActive` |
| `mint` | zero amount | `testFuzz_Revert_mint_ZeroAmount` |
| `mint` | pool tokens cannot be pulled from the caller | `testFuzz_Revert_mint_TransferFails` |
| `mint` | pool without a gauge | `testFuzz_Revert_mint_AssetNotAllowed` |
| `mint` | first stake of the gauge, staker deployed | `testFuzz_Success_mint_TotalStakedForAssetIsZero` |
| `mint` | other positions staked in the gauge, emissions earned | `testFuzz_Success_mint_TotalStakedForAssetGreaterThan0` |
| `mint` | penalty window open on another position | `testFuzz_Success_mint_OtherPenaltyWindowOpen` |
| `mint` | chain suspended, nothing earned | `testFuzz_Success_mint_ChainSuspended_ZeroEarned` |
| `mint` | chain suspended, another position has earned | `testFuzz_Success_mint_ChainSuspended_OtherPositionEarned` |
| `mint` | reward tokens sent to module and already claimed as surplus | `testFuzz_Success_mint_DonationNotCredited` |
| `mint` | reward tokens sent to module and not yet booked | `testFuzz_Success_mint_DonationBooked` |
| `mint` | stake sent to the staker address before its deployment | `testFuzz_Success_stakeAndClaim_NewStaker` |
| `mint` | total staked overflows uint128 | `testFuzz_Revert_mint_TotalStakedOverflow` |
| `mint` | recipient contract refuses erc721 | `testFuzz_Revert_mint_RecipientRefusesERC721` |
| `mint` | reentered call | `testFuzz_Revert_mint_Reentered` |
| `increaseLiquidity` | zero amount | `testFuzz_Revert_increaseLiquidity_ZeroAmount` |
| `increaseLiquidity` | live position of another owner; position never minted or burned | `testFuzz_Revert_increaseLiquidity_NotOwner` |
| `increaseLiquidity` | pool tokens cannot be pulled from the caller | `testFuzz_Revert_increaseLiquidity_TransferFails` |
| `increaseLiquidity` | own penalty window open | `testFuzz_Revert_increaseLiquidity_PenaltyWindowOpen` |
| `increaseLiquidity` | no penalty, chain active; stake sent to the staker by someone else | `testFuzz_Success_increaseLiquidity` |
| `increaseLiquidity` | penalty window passed, other window open | `testFuzz_Success_increaseLiquidity_DustMintOfOtherPosition`, `testFuzz_Success_increaseLiquidity_IncreaseOfOtherPosition` |
| `increaseLiquidity` | chain suspended, emissions earned | `testFuzz_Revert_increaseLiquidity_ChainSuspended_NonZeroEarned` |
| `increaseLiquidity` | chain suspended, nothing earned | `testFuzz_Success_increaseLiquidity_ChainSuspended_ZeroEarned` |
| `increaseLiquidity` | deferred emissions delivered during the claim | `testFuzz_Success_getSurplus_Leaf_Delivered_StakePath`, `testFuzz_Success_getSurplus_Root_Delivered_StakePath` |
| `increaseLiquidity` | chain root, fresh reward at or above the floor | `testFuzz_Success_getSurplus_Root_Delivered_StakePath` |
| `increaseLiquidity` | chain root, reward below the floor | `testFuzz_Success_getSurplus_Root_DeferredBelowFloor` |
| `increaseLiquidity` | reward tokens sent to module and already claimed as surplus | `testFuzz_Success_increaseLiquidity_DonationNotCredited` |
| `increaseLiquidity` | reward tokens sent to module and not yet booked | `testFuzz_Success_increaseLiquidity_DonationBooked` |
| `increaseLiquidity` | total staked overflows uint128 | `testFuzz_Revert_increaseLiquidity_TotalStakedOverflow` |
| `increaseLiquidity` | reentered call | `testFuzz_Revert_mint_Reentered` |
| `increaseLiquidity` | donated reward tokens and delivered deferred emissions in one claim | `testFuzz_Success_increaseLiquidity_DonationAndDeferredRewardsBooked` |
| `decreaseLiquidity` | zero amount | `testFuzz_Revert_decreaseLiquidity_ZeroAmount` |
| `decreaseLiquidity` | live position of another owner; position never minted or burned | `testFuzz_Revert_decreaseLiquidity_NotOwner` |
| `decreaseLiquidity` | amount above the staked amount | `testFuzz_Revert_decreaseLiquidity_RemainingBalanceTooLow` |
| `decreaseLiquidity` | amount above the staked amount, covered by donated stake | `testFuzz_Revert_decreaseLiquidity_RemainingBalanceTooLow_DonatedStake` |
| `decreaseLiquidity` | part of the position, nothing earned; chain suspended, nothing earned | `testFuzz_Success_decreaseLiquidity_ZeroReward_PartialWithdraw` |
| `decreaseLiquidity` | part of the position, emissions earned | `testFuzz_Success_decreaseLiquidity_NonZeroReward_PartialWithdraw` |
| `decreaseLiquidity` | whole position, nothing earned | `testFuzz_Success_decreaseLiquidity_ZeroReward_FullWithdraw` |
| `decreaseLiquidity` | whole position, emissions earned | `testFuzz_Success_decreaseLiquidity_NonZeroReward_FullWithdraw` |
| `decreaseLiquidity` | other position staked in the gauge | `testFuzz_Success_decreaseLiquidity_NonZeroReward_FullWithdraw_RewardsAccounting` |
| `decreaseLiquidity` | own penalty window open | `testFuzz_Success_decreaseLiquidity_PenaltyWindowOpen` |
| `decreaseLiquidity` | penalty window passed | `testFuzz_Success_claimReward_Position_PenaltyActive_PaysStakerNetEarned` |
| `decreaseLiquidity` | minting reverts, only staker of the gauge | `testFuzz_Success_decreaseLiquidity_MintReverts_SoleStaker` |
| `decreaseLiquidity` | chain paused, emissions earned | `testFuzz_Success_decreaseLiquidity_ChainPaused_NonZeroEarned` |
| `decreaseLiquidity` | chain suspended, emissions earned | `testFuzz_Success_decreaseLiquidity_ChainSuspended_NonZeroEarned` |
| `decreaseLiquidity` | chain sunset, emissions earned | `testFuzz_Success_decreaseLiquidity_ChainSunset_NonZeroEarned` |
| `decreaseLiquidity` | chain active again after a deferral | `testFuzz_Success_decreaseLiquidity_ChainResumed` |
| `decreaseLiquidity` | chain root, claimed plus held at or above the floor | `testFuzz_Success_decreaseLiquidity_Root_HeldReleased` |
| `decreaseLiquidity` | chain root, claimed plus held below the floor | `testFuzz_Success_decreaseLiquidity_Root_BelowMinRedeemAmount` |
| `decreaseLiquidity` | reward tokens sent to module and already claimed as surplus | `testFuzz_Success_decreaseLiquidity_DonationNotCredited` |
| `decreaseLiquidity` | reward tokens sent to module and not yet booked | `testFuzz_Success_decreaseLiquidity_DonationBooked` |
| `decreaseLiquidity` | reentered call | `testFuzz_Revert_mint_Reentered` |
| `decreaseLiquidity` | donated reward tokens and delivered deferred emissions in one claim | `testFuzz_Success_decreaseLiquidity_DonationAndDeferredRewardsBooked` |
| `burn` | position never minted or burned | `testFuzz_Revert_burn_ZeroAmount` |
| `burn` | live position of another owner | `testFuzz_Revert_burn_NotOwner` |
| `burn` | own penalty window open | `testFuzz_Success_burn_PenaltyWindowOpen` |
| `burn` | donated stake on the staker | `testFuzz_Success_burn_DonatedStake` |
| `burn` | chain paused, emissions earned | `testFuzz_Success_burn_ChainPaused_NonZeroEarned` |
| `burn` | chain suspended, emissions deferred | `testFuzz_Revert_claimDeferredRewards_ChainSuspended` |
| `burn` | chain sunset, emissions earned | `testFuzz_Success_burn_ChainSunset_NonZeroEarned` |
| `claimReward` | live position of another owner; position never minted or burned | `testFuzz_Revert_claimReward_Position_NotOwner` |
| `claimReward` | own penalty window open | `testFuzz_Revert_claimReward_Position_PenaltyWindowOpen` |
| `claimReward` | penalty window passed, other window open | `testFuzz_Success_claimReward_Position_DustMintOfOtherPosition`, `testFuzz_Success_claimReward_Position_IncreaseOfOtherPosition` |
| `claimReward` | chain active, reward paid to the owner | `testFuzz_Success_claimReward_Position_NonZeroReward` |
| `claimReward` | chain active, nothing earned | `testFuzz_Success_claimReward_Position_ZeroReward` |
| `claimReward` | chain sunset | `testFuzz_Success_claimReward_Position_ChainSunset` |
| `claimReward` | other position staked in the gauge | `testFuzz_Success_claimReward_Position_RewardOfOtherPositionUnchanged` |
| `claimReward` | chain paused, emissions earned | `testFuzz_Revert_claimReward_ChainPaused_NonZeroEarned` |
| `claimReward` | chain suspended, emissions earned | `testFuzz_Revert_claimReward_ChainSuspended_NonZeroEarned` |
| `claimReward` | chain suspended or paused, nothing earned | `testFuzz_Success_claimReward_Position_ChainNotMintable_ZeroEarned` |
| `claimReward` | chain suspended or paused, only deferred emissions | `testFuzz_Revert_claimReward_ChainSuspended_NonZeroEarned`, `testFuzz_Revert_claimReward_ChainPaused_NonZeroEarned` |
| `claimReward` | chain leaf, deferred emissions delivered by the public claim | `testFuzz_Success_claimReward_Position_DeferredRewardsBooked` |
| `claimReward` | chain root, deferred emissions and hold released | `testFuzz_Success_getSurplus_Root_DeferredAndHeldReleased` |
| `claimReward` | reward tokens sent to module and not yet booked | `testFuzz_Success_claimSurplus_Leaf_DonationThenInteraction`, `testFuzz_Success_claimSurplus_Root_DonationThenHeldReleased` |
| `claimReward` | reentered call | `testFuzz_Revert_mint_Reentered` |
| `claimDeferredRewards` | gauge not of the module | `testFuzz_Revert_claimDeferredRewards_GaugeNotValid` |
| `claimDeferredRewards` | position still has an owner | `testFuzz_Revert_claimDeferredRewards_PositionNotBurned` |
| `claimDeferredRewards` | nothing deferred, burned position | `testFuzz_Success_claimDeferredRewards_NoDeferred_Burned` |
| `claimDeferredRewards` | position never minted | `testFuzz_Success_claimDeferredRewards_NoDeferred_NeverMinted` |
| `claimDeferredRewards` | chain paused, emissions deferred | `testFuzz_Revert_claimDeferredRewards_ChainPaused` |
| `claimDeferredRewards` | chain suspended, emissions deferred | `testFuzz_Revert_claimDeferredRewards_ChainSuspended` |
| `claimDeferredRewards` | chain leaf, deferred emissions to the recipient | `testFuzz_Success_claimDeferredRewards_Leaf` |
| `claimDeferredRewards` | burned through emergencyBurn, emissions deferred | `testFuzz_Success_claimDeferredRewards_AfterEmergencyBurn` |
| `claimDeferredRewards` | chain root, amount above the floor; chain root, amount equal to the floor | `testFuzz_Success_claimDeferredRewards_Root_AboveMinRedeemAmount` |
| `claimDeferredRewards` | chain root, amount below the floor | `testFuzz_Success_claimDeferredRewards_Root_BelowMinRedeemAmount` |
| `claimDeferredRewards` | reentered call | `testFuzz_Revert_mint_Reentered` |
| `emergencyBurn` | live position of another owner; position never minted or burned | `testFuzz_Revert_emergencyBurn_NotOwner` |
| `emergencyBurn` | emergency withdraw disabled | `testFuzz_Revert_emergencyBurn_EmergencyWithdrawDisabled` |
| `emergencyBurn` | emissions earned | `testFuzz_Success_emergencyBurn_NonZeroReward` |
| `emergencyBurn` | nothing earned | `testFuzz_Success_emergencyBurn_ZeroReward` |
| `emergencyBurn` | other position staked in the gauge | `testFuzz_Success_emergencyBurn_OtherPositionUntouched` |
| `emergencyBurn` | leaf voter reverts | `testFuzz_Success_emergencyBurn_LeafVoterReverts`, `testFuzz_Success_emergencyBurn_NonZeroReward_LeafVoterReverts` |
| `emergencyBurn` | own penalty window open | `testFuzz_Success_emergencyBurn_PenaltyWindowOpen` |
| `emergencyBurn` | donated stake on the staker | `testFuzz_Success_emergencyBurn_DonatedStake` |
| `emergencyBurn` | reentered call | `testFuzz_Revert_mint_Reentered` |
| `claimSurplus` | caller not the surplus recipient | `testFuzz_Revert_claimSurplus_NotRecipient` |
| `claimSurplus` | nothing to claim | `testFuzz_Success_claimSurplus_NothingToClaim` |
| `claimSurplus` | chain leaf, reward tokens sent to module | `testFuzz_Success_claimSurplus_Leaf_Donation` |
| `claimSurplus` | chain root, reward tokens sent to module | `testFuzz_Success_claimSurplus_Root_Donation` |
| `claimSurplus` | chain root, hold released by a liquidity action | `testFuzz_Success_claimSurplus_Root_ReleasedByLp`, `testFuzz_Success_claimSurplus_Root_SubFloorReleasedByLp`, `testFuzz_Success_claimSurplus_Root_ReleasedByLpOfAnotherGauge` |
| `claimSurplus` | reentered call | `testFuzz_Revert_mint_Reentered` |
| `claimableSurplus` | chain leaf, reward tokens sent to module and an interaction | `testFuzz_Success_claimSurplus_Leaf_DonationThenInteraction` |
| `claimableSurplus` | chain root, reward tokens sent to module and hold released | `testFuzz_Success_claimSurplus_Root_DonationThenHeldReleased` |
| `setSurplusRecipient` | caller not the owner | `testFuzz_Revert_setSurplusRecipient_NotOwner` |
| `setSurplusRecipient` | recipient zero or the module | `testFuzz_Revert_setSurplusRecipient_Zero`, `testFuzz_Revert_setSurplusRecipient_Self` |
| `setSurplusRecipient` | valid recipient | `testFuzz_Success_setSurplusRecipient` |
| `setBaseURI` | caller not the owner | `testFuzz_Revert_setBaseURI_NonOwner` |
| `setBaseURI` | caller the owner | `testFuzz_Success_setBaseURI` |
| `rewardOf` | chain active, emissions earned | `testFuzz_Success_rewardOf` |
| `rewardOf` | chain paused | `testFuzz_Success_rewardOf_ChainPaused` |
| `rewardOf` | chain suspended | `testFuzz_Success_rewardOf_ChainSuspended` |
| `rewardOf` | chain sunset | `testFuzz_Success_rewardOf_ChainSunset` |
| `rewardOf` | chain root, below the floor | `testFuzz_Success_rewardOf_Root_BelowMinRedeemAmount` |
| `rewardOf` | own penalty window open | `testFuzz_Success_rewardOf_PenaltyActive_NetEarnedOfOwnStaker` |
| `rewardOf` | position never minted or burned | `testFuzz_Revert_rewardOf_NonExistingPosition` |
| `getStaker` | position never minted | `testFuzz_Success_getStaker_NotMinted` |
| `getStaker` | minted position | `testFuzz_Success_getStaker_Minted` |
| `_getUnderlyingAssetsAmounts` | zero amount | `testFuzz_Success_getUnderlyingAssetsAmounts_ZeroAmount`, `testFuzz_Success_getUnderlyingAssetsAmounts_ZeroAmount_StakedPosition` |
| `_getUnderlyingAssetsAmounts` | rewards pending, not valued | `testFuzz_Success_getUnderlyingAssetsAmounts_RewardsNotValued` |
| `_getUnderlyingAssetsAmounts` | pool valuation reverts | `testFuzz_Success_getUnderlyingAssetsAmounts_Metadex03Reverts` |
| `_stakeAndClaim` | no staker yet | `testFuzz_Success_stakeAndClaim_NewStaker` |
| `_stakeAndClaim` | no staker yet, penalty window open on another position | `testFuzz_Success_stakeAndClaim_NewStaker_OtherPenaltyWindowOpen` |
| `_stakeAndClaim` | existing staker | `testFuzz_Success_stakeAndClaim` |
| `_stakeAndClaim` | own penalty window open | `testFuzz_Revert_stakeAndClaim_PenaltyWindowOpen`, `testFuzz_Revert_stakeAndClaim_ArbGauge_PenaltyWindowOpen` |
| `_stakeAndClaim` | penalty set, window passed | `testFuzz_Success_stakeAndClaim_PenaltyActive_ClaimBeforeDeposit`, `testFuzz_Success_stakeAndClaim_ArbGauge_PenaltyWindowClosed` |
| `_stakeAndClaim` | penalty set, rewards of the position stay covered | `testFuzz_Success_stakeAndClaim_PenaltyActive_PositionRewardsStayCovered` |
| `_stakeAndClaim` | penalty set per gauge factory | `testFuzz_Success_stakeAndClaim_PenaltyPerGaugeFactory` |
| `_stakeAndClaim` | gauge tape gas limit exceeded | `testFuzz_Revert_stakeAndClaim_GaugeTapeGasLimit` |
| `_withdrawAndClaim` | emissions earned | `testFuzz_Success_withdrawAndClaim` |
| `_withdrawAndClaim` | nothing earned | `testFuzz_Success_withdrawAndClaim_ZeroClaim` |
| `_withdrawAndClaim` | gauge tape gas limit exceeded | `testFuzz_Revert_withdrawAndClaim_GaugeTapeGasLimit` |
| `_claimReward` | own penalty window open | `testFuzz_Revert_claimReward_PenaltyWindowOpen` |
| `_claimReward` | gauge tape gas limit exceeded | `testFuzz_Revert_claimReward_GaugeTapeGasLimit` |
| `_claimReward` | chain not active or sunset, emissions earned | `testFuzz_Revert_claimReward_ChainNotActiveOrSunset` |
| `_claimReward` | chain root, ceiling exceeded | `testFuzz_Revert_claimReward_Root_CeilingExceeded` |
| `_claimReward` | chain leaf | `testFuzz_Success_claimReward_Leaf` |
| `_claimReward` | chain root | `testFuzz_Success_claimReward_Root` |
| `_claimReward` | penalty set, window passed | `testFuzz_Success_claimReward_Leaf_PenaltyActive_OutsideWindow`, `testFuzz_Success_claimReward_Root_PenaltyActive_OutsideWindow` |
| `_claimReward` | penalty window open on another position | `testFuzz_Success_claimReward_Leaf_OtherPenaltyWindowOpen` |
| `_claimReward` | chain root, amount equal to the floor | `testFuzz_Success_claimReward_Root_ExactlyAtFloorIsDelivered` |
| `_claimReward` | chain root, amount below the floor | `testFuzz_Success_claimReward_Root_BelowFloorThenBooked` |
| `_claimReward` | chain root, hold released by a claim on another gauge | `testFuzz_Success_claimReward_Root_HeldReleasedByClaimOnAnotherAsset` |
| `_claimReward` | reward tokens sent to module and already claimed as surplus | `testFuzz_Success_claimReward_Leaf_DonationNotCredited`, `testFuzz_Success_claimReward_Root_DonationNotCredited` |
| `_getCurrentReward` | chain paused | `testFuzz_Success_getCurrentReward_Leaf_ChainPaused` |
| `_getCurrentReward` | chain suspended | `testFuzz_Success_getCurrentReward_Leaf_ChainSuspended` |
| `_getCurrentReward` | chain leaf, active | `testFuzz_Success_getCurrentReward_Leaf` |
| `_getCurrentReward` | chain sunset | `testFuzz_Success_getCurrentReward_Leaf_ChainSunset` |
| `_getCurrentReward` | other position staked in the gauge | `testFuzz_Success_getCurrentReward_Leaf_OtherPositionNotCredited` |
| `_getCurrentReward` | chain root, below the floor | `testFuzz_Success_getCurrentReward_Root_BelowMinRedeemAmount` |
| `_getCurrentReward` | chain root, above the floor | `testFuzz_Success_getCurrentReward_Root_AboveMinRedeemAmount` |
| `_getCurrentReward` | penalty and referral active | `testFuzz_Success_getCurrentReward_Leaf_PenaltyAndReferralActive`, `testFuzz_Success_getCurrentReward_Root_PenaltyAndReferralActive` |
| `_getCurrentReward` | deferred emissions excluded | `testFuzz_Success_getCurrentReward_Leaf_ExcludesDeferredRewards`, `testFuzz_Success_getCurrentReward_Root_ExcludesDeferredRewards` |
| `_getCurrentReward` | deferred emissions netted from fresh emissions | `testFuzz_Success_getCurrentReward_Leaf_NetsDeferredRewardsFromFreshEmissions`, `testFuzz_Success_getCurrentReward_Root_NetsDeferredRewardsFromFreshEmissions` |
| `_getCurrentReward` | suspended deferral, deferred part for the recipient | `testFuzz_Success_getCurrentReward_Leaf_SuspendedDeferredRewardsGoToRecipient`, `testFuzz_Success_getCurrentReward_Root_SuspendedDeferredRewardsGoToRecipient` |
| `_getCurrentReward` | chain root, hold of the module not credited | `testFuzz_Success_getCurrentReward_Root_PendingRedeemsNotCredited`, `testFuzz_Success_getCurrentReward_Root_OtherGaugePendingRedeemsNotCredited` |
| `_getCurrentReward` | chain root, hold completes the floor | `testFuzz_Success_getCurrentReward_Root_PendingCompletesFloor` |
| `_getCurrentReward` | chain root, amount plus hold equal to the floor | `testFuzz_Success_getCurrentReward_Root_PendingReachesFloorExactly` |
| `_getSurplus` | nothing deferred | `testFuzz_Success_getSurplus_Leaf_NoDeferredRewards`, `testFuzz_Success_getSurplus_Root_NoDeferredRewards` |
| `_getSurplus` | emissions still deferred by the gauge | `testFuzz_Success_getSurplus_Leaf_StillDeferred`, `testFuzz_Success_getSurplus_Root_StillDeferred` |
| `_getSurplus` | deferred emissions delivered | `testFuzz_Success_getSurplus_Leaf_Delivered`, `testFuzz_Success_getSurplus_Root_Delivered` |
| `_getSurplus` | chain root, delivered emissions held below the floor | `testFuzz_Success_getSurplus_Root_DeferredBelowFloor`, `testFuzz_Success_getSurplus_Root_DeferredBelowFloor_PriorBalance` |
| `_getSurplus` | chain root, hold released | `testFuzz_Success_getSurplus_Root_HeldReleased`, `testFuzz_Success_getSurplus_Root_HeldReleasedByOtherGauge`, `testFuzz_Success_getSurplus_Root_HeldReleasedByOtherPosition` |
| `_getSurplus` | chain root, released by a liquidity action | `testFuzz_Success_getSurplus_Root_ReleasedByLp`, `testFuzz_Success_getSurplus_Root_ReleasedByLp_DecreaseLiquidity` |
| `_getSurplus` | chain root, hold topped up below the floor | `testFuzz_Success_getSurplus_Root_ToppedUpBelowFloorByLp` |
| `_getSurplus` | chain root, accrual below the floor booked | `testFuzz_Success_getSurplus_Root_SubFloorAccrualBooked` |
| `transferFrom` | emissions not claimed, they go to the recipient | `testFuzz_Success_transferFrom` |

### 5.22 StakedMetadex03CLAM

| Function | Regime combination | Test |
|---|---|---|
| `constructor` | emissions handler answers malformed or reverts with data | `testFuzz_Revert_constructor_HandlerNotValid_MalformedAnswer`, `testFuzz_Revert_constructor_HandlerNotValid_RevertsWithData` |
| `constructor` | reward token not valid | `testFuzz_Revert_constructor_RewardTokenNotValid` |
| `constructor` | surplus recipient zero or the module | `testFuzz_Revert_constructor_RecipientNotValid`, `testFuzz_Revert_constructor_RecipientNotValid_AssetModule` |
| `constructor` | chain leaf | `testFuzz_Success_constructor_Leaf` |
| `constructor` | chain root | `testFuzz_Success_constructor_Root` |
| `initialize` | caller not the owner | `testFuzz_Revert_initialize_NotOwner` |
| `initialize` | reward token not allowed | `testFuzz_Revert_initialize_RewardTokenNotAllowed` |
| `initialize` | already initialized | `testFuzz_Revert_initialize_AlreadyInitialized` |
| `initialize` | first call by the owner | `testFuzz_Success_initialize` |
| `addGauge` | caller not the owner | `testFuzz_Revert_addGauge_NotOwner` |
| `addGauge` | gauge not registered | `testFuzz_Revert_addGauge_GaugeNotValid_NotRegistered` |
| `addGauge` | gauge of a foreign factory | `testFuzz_Revert_addGauge_GaugeNotValid_ForeignGaugeFactory` |
| `addGauge` | gauge not the gauge of its pool | `testFuzz_Revert_addGauge_GaugeNotValid_WrongGauge` |
| `addGauge` | token0 not allowed | `testFuzz_Revert_addGauge_Token0NotAllowed` |
| `addGauge` | token1 not allowed | `testFuzz_Revert_addGauge_Token1NotAllowed` |
| `addGauge` | first gauge of the pool, reward token not a pool token | `testFuzz_Success_addGauge` |
| `addGauge` | reward token is token0 or token1 | `testFuzz_Success_addGauge_RewardTokenInPool` |
| `addGauge` | gauge of the pool replaced | `testFuzz_Success_addGauge_GaugeOfPoolReplaced` |
| `mint` | id above uint96 | `testFuzz_Revert_mint_InvalidId` |
| `mint` | position cannot be pulled from the caller | `testFuzz_Revert_mint_TransferFromFailed` |
| `mint` | zero liquidity | `testFuzz_Revert_mint_ZeroLiquidity` |
| `mint` | pool without a gauge | `testFuzz_Revert_mint_NoGaugeSet` |
| `mint` | gauge tape gas limit exceeded | `testFuzz_Revert_mint_GaugeTapeGasLimit` |
| `mint` | chain leaf; price below the position range; price above the position range | `testFuzz_Success_mint_Leaf` |
| `mint` | chain root | `testFuzz_Success_mint_Root` |
| `mint` | gauge not activated | `testFuzz_Success_mint_Leaf_GaugeNotActivated` |
| `mint` | fees collected, reward token is token0; reward token is token1 | `testFuzz_Success_mint_FeesCollected_RewardTokenInPool` |
| `mint` | surplus on the module | `testFuzz_Success_mint_SurplusSurvivesMint`, `testFuzz_Success_mint_SurplusSurvivesMint_RewardTokenInPool` |
| `mint` | recipient contract refuses erc721 | `testFuzz_Revert_mint_RecipientRefusesERC721` |
| `mint` | reentered call | `testFuzz_Revert_mint_Reentered` |
| `mint` | fees collected, reward token not in the pool | `testFuzz_Success_mint_FeesCollected_RewardTokenNotInPool` |
| `burn` | position never minted; position already burned | `testFuzz_Revert_burn_NonExistingId` |
| `burn` | live position of another owner | `testFuzz_Revert_burn_NonOwner` |
| `burn` | gauge tape gas limit exceeded | `testFuzz_Revert_burn_GaugeTapeGasLimit` |
| `burn` | chain leaf, emissions earned | `testFuzz_Success_burn_Leaf_NonZeroReward` |
| `burn` | chain leaf, nothing earned; price below the position range; price above the position range | `testFuzz_Success_burn_Leaf_ZeroReward` |
| `burn` | chain root, emissions earned | `testFuzz_Success_burn_Root_NonZeroReward` |
| `burn` | chain root, above the floor | `testFuzz_Success_burn_Root_AboveMinRedeemAmount` |
| `burn` | chain root, below the floor | `testFuzz_Success_burn_Root_BelowMinRedeemAmount` |
| `burn` | deferred emissions excluded | `testFuzz_Success_burn_Leaf_ExcludesDeferredRewards`, `testFuzz_Success_burn_Root_ExcludesDeferredRewards` |
| `burn` | chain root, hold released by a later claim | `testFuzz_Success_burn_Root_HeldReleasedByLaterClaim`, `testFuzz_Success_burn_Root_HeldReleasedByClaimOnAnotherGauge` |
| `burn` | chain paused, emissions earned | `testFuzz_Success_burn_Leaf_ChainPaused_NonZeroEarned` |
| `burn` | chain suspended, emissions earned | `testFuzz_Success_burn_Leaf_ChainSuspended_NonZeroEarned` |
| `burn` | chain sunset | `testFuzz_Success_burn_Leaf_ChainSunset_NonZeroEarned` |
| `burn` | chain active again after a deferral | `testFuzz_Success_burn_Leaf_ChainResumed`, `testFuzz_Success_burn_Root_ChainResumed` |
| `burn` | gauge penalty window open | `testFuzz_Success_burn_Leaf_PenaltyActive_InsideWindow` |
| `burn` | gauge of the pool replaced while staked | `testFuzz_Success_burn_Leaf_GaugeOfPoolReplaced` |
| `burn` | reentered call | `testFuzz_Revert_mint_Reentered` |
| `claimReward` | position never minted; position burned | `testFuzz_Revert_claimReward_NonExistingId` |
| `claimReward` | live position of another owner | `testFuzz_Revert_claimReward_NonOwner` |
| `claimReward` | chain suspended, emissions deferred | `testFuzz_Revert_claimReward_ChainSuspended_DeferredRewards` |
| `claimReward` | chain paused, emissions earned | `testFuzz_Revert_claimReward_ChainPaused_NonZeroEarned` |
| `claimReward` | chain suspended, emissions earned | `testFuzz_Revert_claimReward_ChainSuspended_NonZeroEarned` |
| `claimReward` | chain suspended or paused, nothing due | `testFuzz_Success_claimReward_Leaf_ChainNotMintable_ZeroEarned` |
| `claimReward` | gauge tape gas limit exceeded | `testFuzz_Revert_claimReward_GaugeTapeGasLimit` |
| `claimReward` | chain leaf, emissions earned | `testFuzz_Success_claimReward_Leaf_NonZeroReward` |
| `claimReward` | chain leaf, nothing earned | `testFuzz_Success_claimReward_Leaf_ZeroReward` |
| `claimReward` | chain sunset | `testFuzz_Success_claimReward_Leaf_ChainSunset` |
| `claimReward` | chain root, emissions earned | `testFuzz_Success_claimReward_Root_NonZeroReward`, `testFuzz_Success_claimReward_Root_AboveMinRedeemAmount` |
| `claimReward` | chain root, below the floor | `testFuzz_Success_claimReward_Root_BelowMinRedeemAmount` |
| `claimReward` | gauge penalty window open | `testFuzz_Success_claimReward_Leaf_PenaltyActive_InsideWindow`, `testFuzz_Success_claimReward_Root_PenaltyActive_InsideWindow` |
| `claimReward` | gauge penalty window passed | `testFuzz_Success_claimReward_Leaf_PenaltyActive_OutsideWindow`, `testFuzz_Success_claimReward_Root_PenaltyActive_OutsideWindow` |
| `claimReward` | deferred emissions go to the recipient | `testFuzz_Success_claimReward_Leaf_DeferredRewardsGoToRecipient`, `testFuzz_Success_claimReward_Root_DeferredRewardsGoToRecipient` |
| `claimReward` | chain root, deferred emissions below the floor | `testFuzz_Success_claimReward_Root_DeferredRewardsBelowMinRedeemAmount` |
| `claimReward` | deferred emissions and own reward together | `testFuzz_Success_claimReward_Leaf_DeferredRewardsAndOwnReward`, `testFuzz_Success_claimReward_Root_DeferredRewardsAndOwnReward` |
| `claimReward` | emissions still deferred by the gauge | `testFuzz_Success_claimReward_Root_ExcludesDeferredRewards` |
| `claimReward` | reward tokens sent to module | `testFuzz_Success_claimReward_Leaf_DonationNotPaidToOwner`, `testFuzz_Success_claimReward_Root_DonationNotPaidToOwner` |
| `claimReward` | chain root, hold released by a later claim | `testFuzz_Success_claimReward_Root_HeldReleasedByLaterClaim`, `testFuzz_Success_claimReward_Root_HeldReleasedByClaimOnAnotherGauge` |
| `claimReward` | chain root, hold stays held | `testFuzz_Success_claimReward_Root_HeldStaysHeld` |
| `claimReward` | gauge of the pool replaced while staked | `testFuzz_Success_claimReward_Leaf_GaugeOfPoolReplaced` |
| `claimReward` | reentered call | `testFuzz_Revert_mint_Reentered` |
| `emergencyBurn` | position never minted; position already burned | `testFuzz_Revert_emergencyBurn_NonExistingId` |
| `emergencyBurn` | live position of another owner | `testFuzz_Revert_emergencyBurn_NonOwner` |
| `emergencyBurn` | emergency withdraw disabled | `testFuzz_Revert_emergencyBurn_EmergencyWithdrawDisabled` |
| `emergencyBurn` | live position, emergency withdraw enabled; emissions deferred; gauge penalty window open; reward tokens sent to module and not yet booked | `testFuzz_Success_emergencyBurn` |
| `emergencyBurn` | leaf voter reverts | `testFuzz_Success_emergencyBurn_LeafVoterReverts` |
| `emergencyBurn` | price above the range, leaf voter reverts; price below the position range | `testFuzz_Success_emergencyBurn_AboveRange_LeafVoterReverts` |
| `emergencyBurn` | reentered call | `testFuzz_Revert_mint_Reentered` |
| `claimDeferredRewards` | gauge of a foreign or unregistered factory | `testFuzz_Revert_claimDeferredRewards_GaugeNotValid` |
| `claimDeferredRewards` | nothing deferred | `testFuzz_Success_claimDeferredRewards_NothingDeferred` |
| `claimDeferredRewards` | chain suspended, emissions deferred | `testFuzz_Revert_claimDeferredRewards_ChainSuspended` |
| `claimDeferredRewards` | chain leaf | `testFuzz_Success_claimDeferredRewards_Leaf` |
| `claimDeferredRewards` | chain root, above the floor; chain root, amount equal to the floor | `testFuzz_Success_claimDeferredRewards_Root_AboveMinRedeemAmount` |
| `claimDeferredRewards` | chain root, below the floor | `testFuzz_Success_claimDeferredRewards_Root_BelowMinRedeemAmount` |
| `claimDeferredRewards` | reentered call | `testFuzz_Revert_mint_Reentered` |
| `claimDeferredRewards` | gauge recorded against another gauge factory | `testFuzz_Revert_claimDeferredRewards_GaugeNotValid_ForeignGaugeFactory` |
| `claimSurplus` | caller not the surplus recipient | `testFuzz_Revert_claimSurplus_NotRecipient` |
| `claimSurplus` | nothing to claim | `testFuzz_Success_claimSurplus_NothingToClaim` |
| `claimSurplus` | chain leaf, reward tokens sent to module | `testFuzz_Success_claimSurplus_Leaf_Donation` |
| `claimSurplus` | chain root, reward tokens sent to module | `testFuzz_Success_claimSurplus_Root_Donation` |
| `claimSurplus` | chain root, hold released by a liquidity action | `testFuzz_Success_claimSurplus_Root_HeldReleasedByLp` |
| `claimSurplus` | live position with pending reward | `testFuzz_Success_claimSurplus_PositionRewardUntouched` |
| `claimSurplus` | chain root, donation and hold after an interaction | `testFuzz_Success_claimSurplus_Root_DonationAndHeldAfterInteraction` |
| `claimSurplus` | reentered call | `testFuzz_Revert_mint_Reentered` |
| `claimableSurplus` | nothing to claim | `testFuzz_Success_claimSurplus_NothingToClaim` |
| `claimableSurplus` | chain leaf, reward tokens sent to module | `testFuzz_Success_claimSurplus_Leaf_Donation` |
| `claimableSurplus` | chain root, reward tokens sent to module | `testFuzz_Success_claimSurplus_Root_Donation` |
| `claimableSurplus` | chain root, hold released by a liquidity action | `testFuzz_Success_claimSurplus_Root_HeldReleasedByLp` |
| `setSurplusRecipient` | caller not the owner | `testFuzz_Revert_setSurplusRecipient_NotOwner` |
| `setSurplusRecipient` | recipient zero or the module | `testFuzz_Revert_setSurplusRecipient_Zero`, `testFuzz_Revert_setSurplusRecipient_Self` |
| `setSurplusRecipient` | valid recipient | `testFuzz_Success_setSurplusRecipient` |
| `setBaseURI` | caller not the owner | `testFuzz_Revert_setBaseURI_NonOwner` |
| `setBaseURI` | caller the owner | `testFuzz_Success_setBaseURI` |
| `rewardOf` | chain paused | `testFuzz_Success_rewardOf_Leaf_ChainPaused` |
| `rewardOf` | chain suspended | `testFuzz_Success_rewardOf_Leaf_ChainSuspended` |
| `rewardOf` | chain sunset | `testFuzz_Success_rewardOf_Leaf_ChainSunset` |
| `rewardOf` | price in range | `testFuzz_Success_rewardOf_Leaf_InRange` |
| `rewardOf` | price below range | `testFuzz_Success_rewardOf_Leaf_BelowRange` |
| `rewardOf` | price above range | `testFuzz_Success_rewardOf_Leaf_AboveRange` |
| `rewardOf` | chain root, above the floor | `testFuzz_Success_rewardOf_Root_AboveMinRedeemAmount` |
| `rewardOf` | chain root, below the floor | `testFuzz_Success_rewardOf_Root_BelowMinRedeemAmount` |
| `rewardOf` | deferred emissions excluded | `testFuzz_Success_rewardOf_Leaf_ExcludesDeferredRewards`, `testFuzz_Success_rewardOf_Root_ExcludesDeferredRewards` |
| `rewardOf` | chain root, hold completes the floor; chain root, amount plus hold equal to the floor | `testFuzz_Success_rewardOf_Root_PendingCompletesFloor` |
| `rewardOf` | position never minted or burned | `testFuzz_Revert_rewardOf_NonExistingId` |
| `isAllowed` | module asset, live position | `testFuzz_Success_isAllowed_True` |
| `isAllowed` | other asset | `testFuzz_Success_isAllowed_False_BadAsset` |
| `isAllowed` | id never minted; burned id | `testFuzz_Success_isAllowed_False_BadId` |
| `getRiskFactors` | value zero | `testFuzz_Success_getRiskFactors_ZeroValueInUsd` |
| `getRiskFactors` | value above zero | `testFuzz_Success_getRiskFactors_NonZeroValueInUsd` |
| `_stake` | pool without a gauge | `testFuzz_Revert_stake_GaugeNotValid` |
| `_stake` | chain leaf | `testFuzz_Success_stake_Leaf` |
| `_stake` | chain root | `testFuzz_Success_stake_Root` |
| `_withdrawAndClaim` | chain leaf, emissions earned | `testFuzz_Success_withdrawAndClaim_Leaf_NonZeroReward` |
| `_withdrawAndClaim` | chain leaf, nothing earned | `testFuzz_Success_withdrawAndClaim_Leaf_ZeroReward` |
| `_withdrawAndClaim` | chain root, above the floor | `testFuzz_Success_withdrawAndClaim_Root_AboveMinRedeemAmount` |
| `_withdrawAndClaim` | chain root, below the floor | `testFuzz_Success_withdrawAndClaim_Root_BelowMinRedeemAmount` |
| `_withdrawAndClaim` | deferred emissions excluded | `testFuzz_Success_withdrawAndClaim_Leaf_ExcludesDeferredRewards`, `testFuzz_Success_withdrawAndClaim_Root_ExcludesDeferredRewards` |
| `_withdrawAndClaim` | chain suspended | `testFuzz_Success_withdrawAndClaim_Leaf_ChainSuspended`, `testFuzz_Success_withdrawAndClaim_Root_ChainSuspended` |
| `_withdrawAndClaim` | chain root, hold released by a later claim | `testFuzz_Success_withdrawAndClaim_Root_HeldReleasedByLaterClaim`, `testFuzz_Success_withdrawAndClaim_Root_HeldReleasedByClaimOnAnotherGauge` |
| `_claimReward` | nothing deferred, emissions earned | `testFuzz_Success_claimReward_ZeroDeferredRewards_NonZeroReward` |
| `_claimReward` | nothing deferred, nothing earned | `testFuzz_Success_claimReward_ZeroDeferredRewards_ZeroReward` |
| `_claimReward` | emissions deferred, nothing earned | `testFuzz_Success_claimReward_NonZeroDeferredRewards_ZeroReward` |
| `_rewardAmount` | any position | `testFuzz_Success_rewardAmount` |
| `_asSingleton` | single element | `testFuzz_Success_asSingleton` |
| `_getUnderlyingAssetsAmounts` | zero amount | `testFuzz_Success_getUnderlyingAssetsAmounts_WithoutExposure` |
| `_getUnderlyingAssetsAmounts` | staked position | `testFuzz_Success_getUnderlyingAssetsAmounts_WithExposure` |
| `_getUnderlyingAssetsAmounts` | pool valuation reverts | `testFuzz_Success_getUnderlyingAssetsAmounts_Metadex03Reverts` |
| `_getUnderlyingAssetsAmounts` | fee hook at or above the ceiling, reverting or malformed | `testFuzz_Success_getUnderlyingAssetsAmounts_MaxCeilingHook`, `testFuzz_Success_getUnderlyingAssetsAmounts_OverCeilingHook`, `testFuzz_Success_getUnderlyingAssetsAmounts_RevertingHook`, `testFuzz_Success_getUnderlyingAssetsAmounts_MalformedHook` |
| `_getUnderlyingAssetsAmounts` | after a swap, hook returns the maximum fee | `testFuzz_Success_getUnderlyingAssetsAmounts_AfterSwap_MaxCeilingHook` |
| `_getUnderlyingAssetsAmounts` | after a swap, hook returns a fee above the ceiling | `testFuzz_Success_getUnderlyingAssetsAmounts_AfterSwap_OverCeilingHook` |
| `_getUnderlyingAssetsAmounts` | hook reverts, swaps revert | `testFuzz_Success_getUnderlyingAssetsAmounts_RevertingHook_SwapReverts` |
| `_getUnderlyingAssetsAmounts` | hook returns malformed data, swaps revert | `testFuzz_Success_getUnderlyingAssetsAmounts_MalformedHook_SwapReverts` |
| `_getPrincipalAmounts` | position price range as fuzzed | `testFuzz_Success_getPrincipalAmounts` |
| `_getSqrtPriceX96` | price of token1 zero | `testFuzz_Success_getSqrtPriceX96_ZeroPriceToken1` |
| `_getSqrtPriceX96` | ratio within bounds | `testFuzz_Success_getSqrtPriceX96` |
| `_getSqrtPriceX96` | ratio too large for uint160 | `testFuzz_Success_getSqrtPriceX96_Overflow` |
| `_getSqrtPriceX96` | price of token0 overflows the scaled ratio | `testFuzz_Revert_getSqrtPriceX96_PriceToken0Overflows` |
| `_calculateValueAndRiskFactors` | value overflow | `testFuzz_Revert_calculateValueAndRiskFactors_ValueOverflow` |
| `_calculateValueAndRiskFactors` | value zero | `testFuzz_Success_calculateValueAndRiskFactors_ZeroValueInUsd` |
| `_calculateValueAndRiskFactors` | value above zero | `testFuzz_Success_calculateValueAndRiskFactors_NonZeroValueInUsd` |
| `tokenURI` | base uri empty | `testFuzz_Success_uriOfId_EmptyBaseURI` |
| `tokenURI` | base uri set | `testFuzz_Success_uriOfId` |
| `transferFrom` | emissions not claimed, they go to the recipient | `testFuzz_Success_transferFrom` |

### 5.23 Metadex03Staker

| Function | Regime combination | Test |
|---|---|---|
| `constructor` | deployment stores the asset module | `testFuzz_Success_initialize` |
| `initialize` | caller not the asset module | `testFuzz_Revert_initialize_OnlyAssetModule` |
| `initialize` | caller the asset module | `testFuzz_Success_initialize` |
| `deposit` | caller not the asset module | `testFuzz_Revert_deposit_OnlyAssetModule` |
| `deposit` | gauge tape gas limit exceeded | `testFuzz_Revert_deposit_GaugeTapeGasLimit` |
| `deposit` | caller the asset module | `testFuzz_Success_deposit` |
| `emergencyWithdraw` | caller not the asset module | `testFuzz_Revert_emergencyWithdraw_OnlyAssetModule` |
| `emergencyWithdraw` | emergency withdraw disabled | `testFuzz_Revert_emergencyWithdraw_EmergencyWithdrawDisabled` |
| `emergencyWithdraw` | emergency withdraw enabled, stake sent to the asset module | `testFuzz_Success_emergencyWithdraw` |
| `emergencyWithdraw` | amount above the stake of the staker | `testFuzz_Revert_emergencyWithdraw_AmountAboveStake` |

### 5.24 Creditor

| Function | Regime combination | Test |
|---|---|---|
| `flashActionCallback` | caller not the expected account | `testFuzz_Revert_flashActionCallback_Unauthorized` |
| `flashActionCallback` | expected account, cleared afterwards | `testFuzz_Success_flashActionCallback` |
| `_setAccountVersion` | flag set or cleared, whatever it was | `testFuzz_Success_setAccountVersion` |

### 5.25 AssetValuationLib

| Function | Regime combination | Test |
|---|---|---|
| `_calculateCollateralValue` | two assets with a value, any collateral factors | `testFuzz_Success_calculateCollateralFactor` |
| `_calculateLiquidationValue` | two assets with a value, any liquidation factors | `testFuzz_Success_calculateLiquidationValue` |

### 5.26 BitPackingLib

| Function | Regime combination | Test |
|---|---|---|
| `pack, unpack` | one to three oracles, any direction | `testFuzz_Success_unpack` |

### 5.27 FullMath

| Function | Regime combination | Test |
|---|---|---|
| `mulDiv` | denominator zero | `testFuzz_Revert_mulDiv_ZeroDenominator` |
| `mulDiv` | quotient above uint256 | `testFuzz_Revert_mulDiv_Overflow` |
| `mulDiv` | quotient of exactly 2 ** 256 | `testFuzz_Revert_mulDiv_QuotientJustTooHigh` |
| `mulDiv` | product fits in a uint256 | `testFuzz_Success_mulDiv_ProductFits` |
| `mulDiv` | product above uint256, quotient fits | `testFuzz_Success_mulDiv_ProductDoesNotFit` |
| `mulDivRoundingUp` | quotient fits, rounded up it does not | `testFuzz_Revert_mulDivRoundingUp_OverflowAfterRounding` |
| `mulDivRoundingUp` | quotient fits | `testFuzz_Success_mulDivRoundingUp` |

### 5.28 LiquidityAmounts

| Function | Regime combination | Test |
|---|---|---|
| `getAmountsForLiquidity` | price at or below the range | `testFuzz_Success_getAmountsForLiquidity_BelowRange` |
| `getAmountsForLiquidity` | price inside the range | `testFuzz_Success_getAmountsForLiquidity_InRange` |
| `getAmountsForLiquidity` | price at or above the range | `testFuzz_Success_getAmountsForLiquidity_AboveRange` |
| `getAmountsForLiquidity` | upper bound given first | `testFuzz_Success_getAmountsForLiquidity_UnsortedBounds` |
| `getAmount0ForLiquidity`, `getAmount1ForLiquidity` | upper bound given first | `testFuzz_Success_getAmountsForLiquidity_UnsortedBounds` |

### 5.29 PenaltyWindows

| Function | Regime combination | Test |
|---|---|---|
| `isOpen` | no stake in the gauge, the gauge sees a penalty | `testFuzz_Success_isOpen_NoStake` |
| `isOpen` | stake in the gauge, before and after the minimum number of blocks | `testFuzz_Success_isOpen_Stake` |

### 5.30 Proxy

| Function | Regime combination | Test |
|---|---|---|
| `constructor` | any implementation, with or without native token | `testFuzz_Success_deployment` |
| `receive` | native token without calldata | `testFuzz_Success_receive` |
| `fallback` | call that the implementation executes | `testFuzz_Success_fallback` |
| `fallback` | call that the implementation reverts | `testFuzz_Revert_fallback` |

### 5.31 TickMath

| Function | Regime combination | Test |
|---|---|---|
| `getSqrtRatioAtTick` | tick below the minimum or above the maximum | `testFuzz_Revert_getSqrtRatioAtTick_BelowMinimum`, `testFuzz_Revert_getSqrtRatioAtTick_AboveMaximum` |
| `getSqrtRatioAtTick` | tick one step outside its limits | `testFuzz_Revert_getSqrtRatioAtTick_JustOutsideTheLimits` |
| `getSqrtRatioAtTick` | tick within its limits | `testFuzz_Success_getSqrtRatioAtTick` |
| `getTickAtSqrtRatio` | price below the minimum, or at or above the maximum | `testFuzz_Revert_getTickAtSqrtRatio_BelowMinimum`, `testFuzz_Revert_getTickAtSqrtRatio_AtOrAboveMaximum` |
| `getTickAtSqrtRatio` | price within its limits | `testFuzz_Success_getTickAtSqrtRatio` |
| `getTickAtSqrtRatio` | exactly the price of a tick | `testFuzz_Success_getTickAtSqrtRatio_PriceOfATick` |
| `getTickAtSqrtRatio` | just below the price of a tick | `testFuzz_Success_getTickAtSqrtRatio_PriceJustBelowATick` |

### 5.32 Invariants

| Invariant | Invariant test | Proof |
|---|---|---|
| 4.1 Asset limit | `invariant_assetLimit` | [AccountV5](proofs/AccountV5/invariants.md) |
| 4.1 Stored once | `invariant_storedOnce` | [AccountV5](proofs/AccountV5/invariants.md) |
| 4.1 Custody | `invariant_custody` | [AccountV5](proofs/AccountV5/invariants.md) |
| 4.1 One owner | `invariant_oneOwner` | [AccountV5](proofs/AccountV5/invariants.md) |
| 4.1 No position without a creditor | `invariant_noPositionWithoutACreditor` | [AccountV5](proofs/AccountV5/invariants.md) |
| 4.1 Healthy after every action | `invariant_healthyAfterEveryAction` | [AccountV5](proofs/AccountV5/invariants.md) |
| 4.1 Frozen in auction | `invariant_frozenInAuction` | [AccountV5](proofs/AccountV5/invariants.md) |
| 4.1 Cool-down | `invariant_coolDown` | [AccountV5](proofs/AccountV5/invariants.md) |
| 4.1 Managers follow the owner | `invariant_managersFollowTheOwner` | [AccountV5](proofs/AccountV5/invariants.md) |
| 4.1 Guard released | `invariant_guardReleased` | [AccountV5](proofs/AccountV5/invariants.md), [AccountsGuard.lock](proofs/AccountsGuard/lock.md), [AccountsGuard.unLock](proofs/AccountsGuard/unLock.md) |
| 4.1 Paused | `invariant_paused` | [AccountV5](proofs/AccountV5/invariants.md) |
| 4.2 One NFT per account | `invariant_oneNftPerAccount` | [Factory](proofs/Factory/invariants.md) |
| 4.2 Versions | `invariant_versions` | [Factory](proofs/Factory/invariants.md) |
| 4.2 Version of an account | `invariant_versionOfAnAccount` | [Factory](proofs/Factory/invariants.md) |
| 4.2 Blocked for good | `invariant_blockedForGood` | [Factory](proofs/Factory/invariants.md) |
| 4.3 Exposure is what accounts hold | `invariant_exposureIsWhatAccountsHold` | [Registry](proofs/Registry/invariants.md) |
| 4.3 USD exposure adds up | `invariant_usdExposureAddsUp` | [Registry](proofs/Registry/invariants.md) |
| 4.3 Caps | `invariant_caps` | [Registry](proofs/Registry/invariants.md) |
| 4.3 Withdrawals never blocked by caps | `invariant_withdrawalsNeverBlockedByCaps` | [Registry](proofs/Registry/invariants.md) |
| 4.3 Round trip | `invariant_roundTrip` | [Registry](proofs/Registry/invariants.md) |
| 4.3 Factors | `invariant_factors` | [Registry](proofs/Registry/invariants.md) |
| 4.3 Order of values | `invariant_orderOfValues` | [Registry](proofs/Registry/invariants.md) |
| 4.3 Sum of parts | `invariant_sumOfParts` | [Registry](proofs/Registry/invariants.md) |
| 4.3 Append only | `invariant_appendOnly` | [Registry](proofs/Registry/invariants.md) |
| 4.3 Working sequence | `invariant_workingSequence` | [Registry](proofs/Registry/invariants.md) |
| 4.3 Withdrawals reopen | `invariant_withdrawalsReopen` | [Registry](proofs/Registry/invariants.md) |
| 4.3 Sequencer | `invariant_sequencer` | [Registry](proofs/Registry/invariants.md), [AccountV5](proofs/AccountV5/invariants.md) |
| 4.4 Value at the trusted price | `invariant_valueAtTheTrustedPrice`, `invariant_valueOfReservesAtTheTrustedPrice` | [UniswapV3AM](proofs/UniswapV3AM/invariants.md), [DefaultUniswapV4AM](proofs/DefaultUniswapV4AM/invariants.md), [Metadex03CLAM](proofs/Metadex03CLAM/invariants.md), [Metadex03PoolAM](proofs/Metadex03PoolAM/invariants.md) |
| 4.4 Pool price has no effect | `invariant_poolPriceHasNoEffect`, `invariant_reservesHaveNoEffect` | [UniswapV3AM](proofs/UniswapV3AM/invariants.md), [DefaultUniswapV4AM](proofs/DefaultUniswapV4AM/invariants.md), [Metadex03CLAM](proofs/Metadex03CLAM/invariants.md), [Metadex03PoolAM](proofs/Metadex03PoolAM/invariants.md) |
| 4.4 Fee cap | `invariant_feeCap` | [UniswapV3AM](proofs/UniswapV3AM/invariants.md), [DefaultUniswapV4AM](proofs/DefaultUniswapV4AM/invariants.md), [Metadex03CLAM](proofs/Metadex03CLAM/invariants.md) |
| 4.4 Liquidity of the deposit | `invariant_liquidityOfTheDeposit` | [UniswapV3AM](proofs/UniswapV3AM/invariants.md), [Metadex03CLAM](proofs/Metadex03CLAM/invariants.md) |
| 4.4 Lowest factor | `invariant_lowestFactor` | [UniswapV3AM](proofs/UniswapV3AM/invariants.md), [DefaultUniswapV4AM](proofs/DefaultUniswapV4AM/invariants.md), [Metadex03CLAM](proofs/Metadex03CLAM/invariants.md), [Metadex03PoolAM](proofs/Metadex03PoolAM/invariants.md) |
| 4.4 Hooks | `invariant_hooks` | [DefaultUniswapV4AM](proofs/DefaultUniswapV4AM/invariants.md), [UniswapV4HooksRegistry](proofs/UniswapV4HooksRegistry/invariants.md) |
| 4.4 Same answer | `invariant_sameAnswer` | [UniswapV4HooksRegistry](proofs/UniswapV4HooksRegistry/invariants.md) |
| 4.5 Stake adds up | `invariant_stakeAddsUp` | [WrappedMetadex03AM](proofs/WrappedMetadex03AM/invariants.md) |
| 4.5 Fees are covered | `invariant_feesAreCovered` | [WrappedMetadex03AM](proofs/WrappedMetadex03AM/invariants.md) |
| 4.5 View equals claim | `invariant_viewEqualsClaim` | [WrappedMetadex03AM](proofs/WrappedMetadex03AM/invariants.md) |
| 4.5 No fees from before | `invariant_noFeesFromBefore` | [WrappedMetadex03AM](proofs/WrappedMetadex03AM/invariants.md) |
| 4.6 Stake adds up | `invariant_stakeAddsUp` | [StakedMetadex03AM](proofs/StakedMetadex03AM/invariants.md) |
| 4.6 Custody | `invariant_custody` | [StakedMetadex03CLAM](proofs/StakedMetadex03CLAM/invariants.md) |
| 4.6 Reward balance adds up | `invariant_rewardBalanceAddsUp` | [StakedMetadex03AM](proofs/StakedMetadex03AM/invariants.md) |
| 4.6 Nothing owed between calls | `invariant_nothingOwedBetweenCalls` | [StakedMetadex03CLAM](proofs/StakedMetadex03CLAM/invariants.md) |
| 4.6 Surplus is what is not owed | `invariant_surplusIsWhatIsNotOwed` | [StakedMetadex03AM](proofs/StakedMetadex03AM/invariants.md), [StakedMetadex03CLAM](proofs/StakedMetadex03CLAM/invariants.md) |
| 4.6 Own rewards only | `invariant_ownRewardsOnly` | [StakedMetadex03AM](proofs/StakedMetadex03AM/invariants.md), [StakedMetadex03CLAM](proofs/StakedMetadex03CLAM/invariants.md) |
| 4.6 Conservation | `invariant_conservation` | [StakedMetadex03AM](proofs/StakedMetadex03AM/invariants.md), [StakedMetadex03CLAM](proofs/StakedMetadex03CLAM/invariants.md) |
| 4.6 View against claim | `invariant_viewAgainstClaim` | [StakedMetadex03AM](proofs/StakedMetadex03AM/invariants.md), [StakedMetadex03CLAM](proofs/StakedMetadex03CLAM/invariants.md) |
| 4.6 Rewards not valued | `invariant_rewardsNotValued` | [StakedMetadex03AM](proofs/StakedMetadex03AM/invariants.md), [StakedMetadex03CLAM](proofs/StakedMetadex03CLAM/invariants.md) |
| 4.6 No penalty on a claim | `invariant_noPenaltyOnAClaim` | [StakedMetadex03AM](proofs/StakedMetadex03AM/invariants.md) |
| 4.6 Exit stays open | `invariant_exitStaysOpen` | [StakedMetadex03AM](proofs/StakedMetadex03AM/invariants.md), [StakedMetadex03CLAM](proofs/StakedMetadex03CLAM/invariants.md) |
| 4.7 Roles | `invariant_roles` | the claims on callers of every function in [proofs](proofs/README.md), [UniswapV3AM](proofs/UniswapV3AM/invariants.md), [DefaultUniswapV4AM](proofs/DefaultUniswapV4AM/invariants.md), [Metadex03CLAM](proofs/Metadex03CLAM/invariants.md), [Metadex03PoolAM](proofs/Metadex03PoolAM/invariants.md), [UniswapV4HooksRegistry](proofs/UniswapV4HooksRegistry/invariants.md), [WrappedMetadex03AM](proofs/WrappedMetadex03AM/invariants.md), [StakedMetadex03AM](proofs/StakedMetadex03AM/invariants.md), [StakedMetadex03CLAM](proofs/StakedMetadex03CLAM/invariants.md) |
