/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { AccountV5 } from "../../src/accounts/AccountV5.sol";
import { ArcadiaOracle } from "../utils/mocks/oracles/ArcadiaOracle.sol";
import { AssetModule } from "../../src/asset-modules/abstracts/AbstractAM.sol";
import { Base_Test } from "../Base.t.sol";
import { BaseHandler } from "./handlers/BaseHandler.sol";
import { BitPackingLib } from "../../src/libraries/BitPackingLib.sol";
import { DefaultUniswapV4AM } from "../../src/asset-modules/UniswapV4/DefaultUniswapV4AM.sol";
import { DefaultUniswapV4AMExtension } from "../utils/extensions/DefaultUniswapV4AMExtension.sol";
import { DerivedAM } from "../../src/asset-modules/abstracts/AbstractDerivedAM.sol";
import { ERC721 } from "../../lib/solmate/src/tokens/ERC721.sol";
import { FixedPointMathLib } from "../../lib/solmate/src/utils/FixedPointMathLib.sol";
import { FullMath } from "../../src/asset-modules/UniswapV3/libraries/FullMath.sol";
import { Fuzz_Test } from "../fuzz/Fuzz.t.sol";
import { Hooks } from "../../src/asset-modules/UniswapV4/libraries/Hooks.sol";
import { IAllowanceTransfer } from "../../lib/v4-periphery/lib/permit2/src/interfaces/IAllowanceTransfer.sol";
import { ICLPoolExtension } from "../utils/fixtures/slipstream/extensions/interfaces/ICLPoolExtension.sol";
import { IMetadex03V2Pool } from "../utils/fixtures/metadex03/interfaces/IMetadex03V2Pool.sol";
import {
    INonfungiblePositionManagerExtension
} from "../utils/fixtures/slipstream/extensions/interfaces/INonfungiblePositionManagerExtension.sol";
import { Invariant_Test } from "./Invariant.t.sol";
import { LiquidityAmounts } from "../../src/asset-modules/UniswapV3/libraries/LiquidityAmounts.sol";
import { Metadex03CLAMExtension } from "../utils/extensions/Metadex03CLAMExtension.sol";
import { Metadex03CLFixture } from "../utils/fixtures/metadex03/Metadex03CL.f.sol";
import { Metadex03PoolAMExtension } from "../utils/extensions/Metadex03PoolAMExtension.sol";
import { Metadex03PoolHandler } from "./handlers/Metadex03PoolHandler.sol";
import { OracleHandler } from "./handlers/OracleHandler.sol";
import { OracleModule } from "../../src/oracle-modules/abstracts/AbstractOM.sol";
import { Pool, Position, PositionLedger, Protocol } from "./handlers/PositionLedger.sol";
import { PoolKey } from "../../lib/v4-periphery/lib/v4-core/src/types/PoolKey.sol";
import { PositionInfo, PositionInfoLibrary } from "../../lib/v4-periphery/src/libraries/PositionInfoLibrary.sol";
import { PositionOwnerHandler } from "./handlers/PositionOwnerHandler.sol";
import { PositionPoolHandler } from "./handlers/PositionPoolHandler.sol";
import { PrimaryAM } from "../../src/asset-modules/abstracts/AbstractPrimaryAM.sol";
import { ProtocolRiskManagerHandler } from "./handlers/ProtocolRiskManagerHandler.sol";
import { Regime } from "./handlers/Ledger.sol";
import { RegistryErrors } from "../../src/libraries/Errors.sol";
import { StakedMetadex03AMExtension } from "../utils/extensions/StakedMetadex03AMExtension.sol";
import { StakedMetadex03CLAMExtension } from "../utils/extensions/StakedMetadex03CLAMExtension.sol";
import { stdStorage, StdStorage } from "../../lib/forge-std/src/StdStorage.sol";
import { TickMath } from "../../src/asset-modules/UniswapV3/libraries/TickMath.sol";
import { UniswapV3AMExtension } from "../utils/extensions/UniswapV3AMExtension.sol";
import { UniswapV3AMFixture } from "../utils/fixtures/arcadia-accounts/UniswapV3AMFixture.f.sol";
import { UniswapV3Fixture } from "../utils/fixtures/uniswap-v3/UniswapV3Fixture.f.sol";
import { UniswapV4Fixture } from "../utils/fixtures/uniswap-v4/UniswapV4Fixture.f.sol";
import { UniswapV4HooksRegistryExtension } from "../utils/extensions/UniswapV4HooksRegistryExtension.sol";
import { WrappedMetadex03AMExtension } from "../utils/extensions/WrappedMetadex03AMExtension.sol";

/**
 * @notice Invariant tests for the asset modules of positions, with the exposures of the creditors that hold them.
 */
// forge-lint: disable-next-item(unsafe-typecast)
contract DerivedAM_Invariant_Test is
    Invariant_Test,
    UniswapV3AMFixture,
    UniswapV3Fixture,
    UniswapV4Fixture,
    Metadex03CLFixture
{
    using FixedPointMathLib for uint256;
    using PositionInfoLibrary for PositionInfo;
    using stdStorage for StdStorage;

    /* //////////////////////////////////////////////////////////////
                                CONSTANTS
    ////////////////////////////////////////////////////////////// */

    uint160 internal constant HOOKS_PREFIX = 1 << 20;
    uint256 internal constant SQRT_PRICE_ROUNDING = uint256(2 ** 96) / 1e14 + 2;

    /* //////////////////////////////////////////////////////////////
                             TEST CONTRACTS
    ////////////////////////////////////////////////////////////// */

    // forge-lint: disable-start(mixed-case-variable)
    Metadex03CLAMExtension internal metadex03CLAM;
    Metadex03PoolAMExtension internal metadex03PoolAM;
    StakedMetadex03AMExtension internal stakedMetadex03AM;
    StakedMetadex03CLAMExtension internal stakedMetadex03CLAM;
    DefaultUniswapV4AMExtension internal uniswapV4AM;
    DefaultUniswapV4AMExtension internal uniswapV4RemoveHooksAM;
    WrappedMetadex03AMExtension internal wrappedMetadex03AM;
    // forge-lint: disable-end(mixed-case-variable)
    UniswapV4HooksRegistryExtension internal v4HooksRegistry;

    PositionLedger internal positionLedger;
    Metadex03PoolHandler internal poolHandler;
    PositionOwnerHandler internal positionOwnerHandler;
    PositionPoolHandler internal positionPoolHandler;
    ProtocolRiskManagerHandler internal protocolRiskManagerHandler;

    /* //////////////////////////////////////////////////////////////
                                VARIABLES
    ////////////////////////////////////////////////////////////// */

    ArcadiaOracle internal nativeTokenToUsd;
    ArcadiaOracle internal rewardTokenToUsd;
    address internal rewardToken;

    address[] internal assetModules;
    IMetadex03V2Pool[] internal pools;
    Protocol[3] internal concentratedProtocols = [Protocol.UniswapV3, Protocol.UniswapV4, Protocol.Metadex03CL];
    mapping(Protocol protocol => uint256[] indexes) internal poolIndexes;

    /* //////////////////////////////////////////////////////////////
                                  SETUP
    ////////////////////////////////////////////////////////////// */

    function setUp()
        public
        override(Invariant_Test, Base_Test, UniswapV3Fixture, UniswapV4Fixture, Metadex03CLFixture)
    {
        Fuzz_Test.setUp();
        UniswapV3Fixture.setUp();
        vm.startPrank(users.owner);
        UniswapV4Fixture.setUp();
        vm.stopPrank();
        deployMetadex03Periphery();
        deployMetadex03();
        deployMetadex03CL();
        deployMetadex03CLGaugeFactory();
        setProtocolState();

        addTokens();
        deployAssetModules();
        deployPositionLedger();
        addConcentratedLiquidityPools();
        addPrimaryAssets();
        addPools();
        setCreditorState();
        deployHandlers();
        targetHandlers();
        setPositionState();
    }

    function addTokens() internal {
        // The native token and the reward token, next to the tokens of the base.
        deployNativeTokenAM();
        rewardToken = receiptToken;
        nativeTokenToUsd = initMockedOracle("NT / USD", int256(rates.token1ToUsd));
        rewardTokenToUsd = initMockedOracle("REWARD / USD", 1e18);
        uint80[] memory oracles = new uint80[](1);
        vm.startPrank(users.owner);
        oracles[0] = uint80(chainlinkOM.addOracle(address(nativeTokenToUsd), "NT", "USD", 2 days));
        nativeTokenAM.addAsset(address(0), BitPackingLib.pack(BA_TO_QA_SINGLE, oracles));
        oracles[0] = uint80(chainlinkOM.addOracle(address(rewardTokenToUsd), "REWARD", "USD", 2 days));
        erc20AM.addAsset(rewardToken, BitPackingLib.pack(BA_TO_QA_SINGLE, oracles));
        vm.stopPrank();
    }

    function deployAssetModules() internal {
        deployUniswapV3AM(address(nonfungiblePositionManager));

        vm.startPrank(users.owner);
        v4HooksRegistry =
            new UniswapV4HooksRegistryExtension(users.owner, address(registry), address(positionManagerV4));
        registry.addAssetModule(address(v4HooksRegistry));
        v4HooksRegistry.setProtocol();
        uniswapV4RemoveHooksAM =
            new DefaultUniswapV4AMExtension(users.owner, address(v4HooksRegistry), address(positionManagerV4));
        v4HooksRegistry.addAssetModule(address(uniswapV4RemoveHooksAM));

        metadex03CLAM = new Metadex03CLAMExtension(users.owner, address(registry), address(metadex03PositionManager));
        registry.addAssetModule(address(metadex03CLAM));
        metadex03CLAM.setProtocol();
        metadex03PoolAM = new Metadex03PoolAMExtension(
            users.owner, address(registry), address(stablePoolFactory), address(volatilePoolFactory)
        );
        registry.addAssetModule(address(metadex03PoolAM));

        wrappedMetadex03AM = new WrappedMetadex03AMExtension(users.owner, address(registry));
        registry.addAssetModule(address(wrappedMetadex03AM));
        wrappedMetadex03AM.initialize();
        stakedMetadex03AM = new StakedMetadex03AMExtension(
            users.owner,
            address(registry),
            address(metadex03StableGaugeFactory),
            address(metadex03GaugeFactory),
            users.treasury
        );
        registry.addAssetModule(address(stakedMetadex03AM));
        stakedMetadex03AM.initialize();
        stakedMetadex03CLAM = new StakedMetadex03CLAMExtension(
            users.owner, address(registry), address(metadex03CLGaugeFactory), rewardToken, users.treasury
        );
        registry.addAssetModule(address(stakedMetadex03CLAM));
        stakedMetadex03CLAM.initialize();
        vm.stopPrank();

        uniswapV4AM = DefaultUniswapV4AMExtension(v4HooksRegistry.DEFAULT_UNISWAP_V4_AM());
        bytes memory args = abi.encode(users.owner, address(v4HooksRegistry), address(positionManagerV4));
        vm.startPrank(address(v4HooksRegistry));
        deployCodeTo("DefaultUniswapV4AMExtension.sol", args, address(uniswapV4AM));
        vm.stopPrank();

        assetModules = [
            address(uniV3AM),
            address(metadex03CLAM),
            address(uniswapV4AM),
            address(uniswapV4RemoveHooksAM),
            address(metadex03PoolAM),
            address(wrappedMetadex03AM),
            address(stakedMetadex03AM),
            address(stakedMetadex03CLAM)
        ];
    }

    function deployPositionLedger() internal {
        address[] memory owners = new address[](3);
        (owners[0], owners[1], owners[2]) = (users.accountOwner, users.swapper, users.unprivilegedAddress);
        address[] memory creditors = new address[](3);
        (creditors[0], creditors[1], creditors[2]) =
        (address(creditorUsd), address(creditorStable1), address(creditorToken1));
        positionLedger =
            new PositionLedger(accountsGuard, factory, registry, address(sequencerUptimeOracle), owners, creditors);
        ledger = positionLedger;

        addToken(address(mockERC20.stable1), mockOracles.stable1ToUsd, usdToStable1);
        addToken(address(mockERC20.stable2), mockOracles.stable2ToUsd, usdToStable2);
        addToken(address(mockERC20.token1), mockOracles.token1ToUsd, usdToToken1);
        addToken(address(mockERC20.token2), mockOracles.token2ToUsd, usdToToken2);
        addToken(address(0), nativeTokenToUsd, initMockedOracle("USD / NT", 1e18));
        addToken(rewardToken, rewardTokenToUsd, initMockedOracle("USD / REWARD", 1e18));
        for (uint256 i; i < ledger.assetsLength(); ++i) {
            address asset = ledger.assets(i);
            ledger.listAsset(asset == address(0) ? address(nativeTokenAM) : address(erc20AM), asset, 0, 0);
        }
        addToken(address(mockERC20.token4), mockOracles.token4ToUsd, usdToToken4);
    }

    function addConcentratedLiquidityPools() internal {
        // Pools at the trusted price, one per protocol with counters of fees at their maximum.
        (address stable1, address stable2) = (address(mockERC20.stable1), address(mockERC20.stable2));
        (address token1, address token2) = (address(mockERC20.token1), address(mockERC20.token2));
        addUniswapV3Pool(stable1, stable2, 100);
        setFeeGrowthToMaximum(addUniswapV3Pool(token1, token2, 3000));
        addUniswapV3Pool(token1, address(mockERC20.token4), 500);
        addMetadex03CLPool(stable1, stable2, 1);
        setFeeGrowthToMaximum(addMetadex03CLPool(token1, stable2, 100));

        PoolKey memory poolKey = addUniswapV4Pool(token1, stable2, address(0));
        poolManager.setFeeGrowthGlobal(poolKey.toId(), type(uint256).max, type(uint256).max);
        addUniswapV4Pool(stable1, stable2, address(validHook));
        addUniswapV4Pool(address(0), stable2, address(validHook));
        addUniswapV4Pool(token1, token2, address(unvalidHook));
        addUniswapV4Pool(token1, stable1, address(HOOKS_PREFIX | Hooks.BEFORE_REMOVE_LIQUIDITY_FLAG));
        addUniswapV4Pool(token2, stable1, address(HOOKS_PREFIX | Hooks.AFTER_REMOVE_LIQUIDITY_FLAG));
    }

    function addPrimaryAssets() internal {
        Pool memory pool;
        for (uint256 i; i < ledger.assetsLength(); ++i) {
            pool.asset = ledger.assets(i);
            pool.assetModule = ledger.moduleOf(pool.asset);
            pool.protocol = Protocol.PrimaryAsset;
            if (pool.assetModule != address(0)) positionLedger.addPosition(addPool(pool), 0);
        }
    }

    function addPools() internal {
        // Volatile and stable pools, two that are wrapped, and a gauge for each kind of pool.
        pools = [
            createPoolMetadex03(address(mockERC20.token1), address(mockERC20.token2), false),
            createPoolMetadex03(address(mockERC20.stable1), address(mockERC20.stable2), true),
            createPoolMetadex03(address(mockERC20.stable1), address(mockERC20.token1), false),
            createPoolMetadex03(address(mockERC20.token2), address(mockERC20.stable2), true)
        ];
        Pool memory pool;
        for (uint256 i; i < pools.length; ++i) {
            (address token0, address token1) = pools[i].tokens();
            (uint256 amount0, uint256 amount1) = (1e6 * ledger.unitOf(token0), 1e6 * ledger.unitOf(token1));
            addLiquidityMetadex03(pools[i], amount0, amount1, users.liquidityProvider);
            vm.prank(users.owner);
            metadex03PoolAM.addAsset(address(pools[i]));
            pool = getPoolOf(Protocol.Metadex03, address(metadex03PoolAM), address(pools[i]), token0, token1);
            positionLedger.addPosition(addPool(pool), 0);
        }
        for (uint256 i; i < 2; ++i) {
            wrappedMetadex03AM.addAsset(address(pools[i]));
            pool.underlyingAssets = new address[](3);
            pool.underlyingAssets[0] = address(pools[i]);
            (pool.underlyingAssets[1], pool.underlyingAssets[2]) = pools[i].tokens();
            (pool.protocol, pool.pool) = (Protocol.WrappedMetadex03, address(pools[i]));
            pool.assetModule = pool.asset = address(wrappedMetadex03AM);
            addPool(pool);
        }

        address gauge = address(createGaugeMetadex03(address(pools[0])));
        addEmissionsToGauge(gauge, 0);
        stakedMetadex03AM.addAsset(gauge);
        pool = getPoolOf(
            Protocol.StakedMetadex03, address(stakedMetadex03AM), address(pools[0]), address(pools[0]), rewardToken
        );
        pool.asset = address(stakedMetadex03AM);
        addPool(pool);

        pool = positionLedger.getPool(poolIndexes[Protocol.Metadex03CL][0]);
        gauge = address(createGaugeMetadex03CL(ICLPoolExtension(pool.pool)));
        addEmissionsToGauge(gauge, 0);
        vm.prank(users.owner);
        stakedMetadex03CLAM.addGauge(gauge);
        (address underlying0, address underlying1) = (pool.underlyingAssets[0], pool.underlyingAssets[1]);
        pool.underlyingAssets = new address[](3);
        (pool.underlyingAssets[0], pool.underlyingAssets[1], pool.underlyingAssets[2]) =
        (underlying0, underlying1, rewardToken);
        pool.protocol = Protocol.StakedMetadex03CL;
        pool.assetModule = pool.asset = address(stakedMetadex03CLAM);
        addPool(pool);
    }

    function setCreditorState() internal {
        // Every creditor takes every asset.
        for (uint256 i; i < ledger.creditorsLength(); ++i) {
            address creditor = ledger.creditors(i);
            vm.startPrank(users.riskManager);
            for (uint256 j; j < ledger.assetsLength(); ++j) {
                address asset = ledger.assets(j);
                if (ledger.moduleOf(asset) == address(0)) continue;
                registry.setRiskParametersOfPrimaryAsset(creditor, asset, 0, type(uint112).max, 8000, 9000);
            }
            for (uint256 j; j < assetModules.length; ++j) {
                bool isUniswapV4 =
                    assetModules[j] == address(uniswapV4AM) || assetModules[j] == address(uniswapV4RemoveHooksAM);
                if (isUniswapV4) {
                    v4HooksRegistry.setRiskParametersOfDerivedAM(creditor, assetModules[j], type(uint112).max, 10_000);
                } else {
                    registry.setRiskParametersOfDerivedAM(creditor, assetModules[j], type(uint112).max, 10_000);
                }
            }
            vm.stopPrank();
        }
    }

    function deployHandlers() internal override {
        oracleHandler = new OracleHandler(ledger, users.transmitter);
        poolHandler = new Metadex03PoolHandler(pools, address(wrappedMetadex03AM), users.liquidityProvider);
        positionOwnerHandler = new PositionOwnerHandler(
            positionLedger,
            v4HooksRegistry,
            metadex03PositionManager,
            positionManagerV4,
            poolManager,
            IAllowanceTransfer(address(permit2)),
            users.riskManager
        );
        positionPoolHandler = new PositionPoolHandler(positionLedger, v4HooksRegistry, poolManager);
        protocolRiskManagerHandler = new ProtocolRiskManagerHandler(positionLedger, v4HooksRegistry, users.riskManager);
        handlers = [
            BaseHandler(positionOwnerHandler),
            BaseHandler(positionPoolHandler),
            BaseHandler(poolHandler),
            BaseHandler(oracleHandler),
            BaseHandler(protocolRiskManagerHandler)
        ];

        bytes4[] memory selectors = new bytes4[](3);
        selectors[0] = positionPoolHandler.uniswapV3SwapCallback.selector;
        selectors[1] = positionPoolHandler.uniswapV3FlashCallback.selector;
        selectors[2] = positionPoolHandler.unlockCallback.selector;
        excludeSelector(FuzzSelector({ addr: address(positionPoolHandler), selectors: selectors }));
        selectors = new bytes4[](1);
        selectors[0] = positionOwnerHandler.uniswapV3SwapCallback.selector;
        excludeSelector(FuzzSelector({ addr: address(positionOwnerHandler), selectors: selectors }));
    }

    function setPositionState() internal {
        // Two accounts per owner, one without a creditor, each with a position.
        for (uint256 i; i < 6; ++i) {
            address owner = ledger.owners(i % 3);
            address creditor = i == 5 ? address(0) : ledger.creditors(i % 2);
            vm.prank(owner, owner);
            address account_ = factory.createAccount(uint32(i + 1), 0, creditor);
            ledger.addAccount(account_, 5, owner, creditor);
            uint256 successes = positionOwnerHandler.successes(positionOwnerHandler.deposit.selector);
            uint256 seed = i;
            while (positionOwnerHandler.successes(positionOwnerHandler.deposit.selector) == successes) {
                seed = nextSeed(seed);
                positionOwnerHandler.deposit(i, seed, seed);
            }
        }
    }

    function addPool(Pool memory pool) internal returns (uint256 poolIndex) {
        poolIndex = positionLedger.addPool(pool);
        poolIndexes[pool.protocol].push(poolIndex);
    }

    function getPoolOf(Protocol protocol, address assetModule, address asset, address underlying0, address underlying1)
        internal
        pure
        returns (Pool memory pool)
    {
        (pool.protocol, pool.assetModule, pool.asset, pool.pool) = (protocol, assetModule, asset, asset);
        pool.underlyingAssets = new address[](2);
        (pool.underlyingAssets[0], pool.underlyingAssets[1]) = (underlying0, underlying1);
    }

    function addUniswapV3Pool(address token0, address token1, uint24 fee) internal returns (address pool) {
        (token0, token1) = token0 < token1 ? (token0, token1) : (token1, token0);
        pool = address(createPoolUniV3(token0, token1, fee, getTrustedSqrtPriceX96(token0, token1), 300));
        Pool memory pool_ =
            getPoolOf(Protocol.UniswapV3, address(uniV3AM), address(nonfungiblePositionManager), token0, token1);
        pool_.pool = pool;
        addPool(pool_);
    }

    function addMetadex03CLPool(address token0, address token1, int24 tickSpacing) internal returns (address pool) {
        (token0, token1) = token0 < token1 ? (token0, token1) : (token1, token0);
        pool = address(createPoolMetadex03CL(token0, token1, tickSpacing, getTrustedSqrtPriceX96(token0, token1), 300));
        Pool memory pool_ = getPoolOf(
            Protocol.Metadex03CL, address(metadex03CLAM), address(metadex03PositionManager), token0, token1
        );
        pool_.pool = pool;
        addPool(pool_);
    }

    function addUniswapV4Pool(address token0, address token1, address hooks) internal returns (PoolKey memory poolKey) {
        (token0, token1) = token0 < token1 ? (token0, token1) : (token1, token0);
        bool hasRemoveFlag =
            uint160(hooks) & (Hooks.BEFORE_REMOVE_LIQUIDITY_FLAG | Hooks.AFTER_REMOVE_LIQUIDITY_FLAG) > 0;
        if (hooks.code.length == 0 && hooks != address(0)) {
            deployCodeTo("HookMockUnvalid.sol", abi.encode(poolManager), hooks);
        }
        poolKey = initializePoolV4(token0, token1, getTrustedSqrtPriceX96(token0, token1), hooks, 500, 10);
        Pool memory pool = getPoolOf(
            Protocol.UniswapV4,
            address(hasRemoveFlag ? uniswapV4RemoveHooksAM : uniswapV4AM),
            address(positionManagerV4),
            token0,
            token1
        );
        (pool.pool, pool.poolKey) = (address(poolManager), poolKey);
        addPool(pool);
    }

    function setFeeGrowthToMaximum(address pool) internal {
        stdstore.target(pool).sig("feeGrowthGlobal0X128()").checked_write(type(uint256).max);
        stdstore.target(pool).sig("feeGrowthGlobal1X128()").checked_write(type(uint256).max);
    }

    /* //////////////////////////////////////////////////////////////
                                 PROBES
    ////////////////////////////////////////////////////////////// */

    function testFuzz_Success_probe_PricesAroundTheRange(uint256 seed) public {
        // Given: A pool with concentrated liquidity of each protocol.
        for (uint256 i; i < concentratedProtocols.length; ++i) {
            uint256 poolIndex = poolIndexes[concentratedProtocols[i]][0];

            // When: Owners mint positions, and later swaps also move the price of the pool.
            uint256 regimes;
            while (regimes != 2 ** 7 - 1) {
                seed = nextSeed(seed);
                if (regimes % 8 == 7 && seed % 4 == 0) positionPoolHandler.swap(poolIndex, seed);
                else positionOwnerHandler.deposit(seed, poolIndex, seed);

                // Then: Both prices are below, inside and above a range, or on either side of it.
                uint256 index = positionLedger.positionsLength() - 1;
                if (!isPricedIn(index, poolIndex)) continue;
                (uint256 rate0, uint256 rate1) = getRates(index);
                uint256 trusted = getPriceRegime(index, getTrustedSqrtPriceX96(rate0, rate1));
                uint256 current = getPriceRegime(index, getSqrtPriceX96(index));
                regimes |= 1 << trusted | 8 << current;
                if (trusted + current == 2 && trusted != current) regimes |= 64;
            }
        }
        assertInvariants();
    }

    function testFuzz_Success_probe_FeesAroundTheCap(uint256 seed) public {
        // Given: A pool with concentrated liquidity of each protocol.
        for (uint256 i; i < concentratedProtocols.length; ++i) {
            uint256 poolIndex = poolIndexes[concentratedProtocols[i]][i == 1 ? 1 : 0];

            // When: Owners mint positions and the pool earns fees.
            uint256 regimes;
            while (regimes != 2 ** 7 - 1) {
                seed = nextSeed(seed);
                if (seed % 4 == 0) positionOwnerHandler.deposit(seed, poolIndex, seed);
                else positionPoolHandler.growFees(poolIndex, seed, nextSeed(seed));

                // Then: The fees of each token are zero, below and above the cap, or on either side.
                uint256 index = positionLedger.positionsLength() - 1;
                if (!isPricedIn(index, poolIndex)) continue;
                (uint256 fee0, uint256 fee1) = getFeeAmounts(index);
                (uint256 cap0, uint256 cap1) = getFeeCaps(index);
                regimes |= fee0 == 0 ? 1 : fee0 <= cap0 ? 2 : 4;
                regimes |= fee1 == 0 ? 8 : fee1 <= cap1 ? 16 : 32;
                if (fee0 > cap0 != fee1 > cap1) regimes |= 64;
            }
        }
        assertInvariants();
    }

    function testFuzz_Success_probe_FeeGrowthPastTheMaximum(uint256 seed) public {
        // Given: A pool of each protocol with its counters of fees at their maximum.
        uint256[3] memory indexes = [
            poolIndexes[Protocol.UniswapV3][1], poolIndexes[Protocol.UniswapV4][0], poolIndexes[Protocol.Metadex03CL][1]
        ];
        for (uint256 i; i < indexes.length; ++i) {
            // When: A position earns fees.
            uint256 fees;
            uint256 index;
            while (fees == 0) {
                (index,) = givenPosition(indexes[i], seed);
                seed = nextSeed(seed);
                positionPoolHandler.growFees(indexes[i], seed, nextSeed(seed));
                (uint256 fee0, uint256 fee1) = getFeeAmounts(index);
                fees = fee0 + fee1;
            }

            // Then: A counter started again from zero.
            (, Pool memory pool) = positionLedger.getPosition(index);
            uint256 growth0;
            uint256 growth1;
            if (pool.protocol == Protocol.UniswapV4) {
                (growth0, growth1) = stateView.getFeeGrowthGlobals(pool.poolKey.toId());
            } else {
                growth0 = ICLPoolExtension(pool.pool).feeGrowthGlobal0X128();
                growth1 = ICLPoolExtension(pool.pool).feeGrowthGlobal1X128();
            }
            assertTrue(growth0 < type(uint256).max || growth1 < type(uint256).max);
        }
        assertInvariants();
    }

    function testFuzz_Success_probe_LiquidityOfSomeoneElse(uint256 seed) public {
        Protocol[2] memory protocols = [Protocol.UniswapV3, Protocol.Metadex03CL];
        for (uint256 i; i < protocols.length; ++i) {
            // Given: A position with fees in an account with a creditor.
            uint256 poolIndex = poolIndexes[protocols[i]][0];
            uint256 index;
            address account_;

            // When: Someone else adds liquidity to it.
            uint256 owed;
            while (owed == 0) {
                (index, account_) = givenPosition(poolIndex, seed);
                seed = nextSeed(seed);
                positionPoolHandler.growFees(poolIndex, seed, nextSeed(seed));
                positionPoolHandler.increaseLiquidity(index, seed, nextSeed(seed));
                (Position memory position, Pool memory pool) = positionLedger.getPosition(index);
                (,,,,,,,,,, uint128 owed0, uint128 owed1) =
                    INonfungiblePositionManagerExtension(pool.asset).positions(position.id);
                owed = uint256(owed0) + owed1;
            }

            // Then: The creditor has the liquidity of the deposit.
            uint256 liquidity = positionLedger.liquidityOf(index);
            assertLt(liquidity, positionLedger.getLiquidity(index));
            assertInvariants();

            // When: The owner withdraws the position, changes its liquidity and deposits it again.
            withdrawPosition(index, account_, seed);
            while (positionLedger.liquidityOf(index) == 0) {
                seed = nextSeed(seed);
                positionPoolHandler.increaseLiquidity(index, seed, nextSeed(seed));
                positionOwnerHandler.decreaseLiquidity(index, seed);
                uint256 length = positionLedger.positionsLength();
                deposit(account_, poolIndex, seed - seed % length + index);
            }

            // Then: The creditor has all its liquidity.
            assertEq(positionLedger.liquidityOf(index), positionLedger.getLiquidity(index));
        }
        assertInvariants();
    }

    function testFuzz_Success_probe_PositionsThatAreNotAllowed(uint256 seed) public {
        // Given: A pool with a token that is not listed.
        uint256 poolIndex = poolIndexes[Protocol.UniswapV3][2];
        uint256 successes = positionOwnerHandler.successes(positionOwnerHandler.deposit.selector);

        // When: Owners deposit its positions, in accounts with and without a creditor.
        address account_ = givenAccount(seed);
        depositUntilRefused(account_, poolIndex, positionOwnerHandler.EMPTY_REVERT(), seed);
        address accountWithoutCreditor = ledger.accountIn(Regime.NoCreditor, seed);
        depositUntilRefused(accountWithoutCreditor, poolIndex, RegistryErrors.AssetNotAllowed.selector, seed);

        // Then: None goes through.
        assertEq(positionOwnerHandler.successes(positionOwnerHandler.deposit.selector), successes);

        // And: Neither does a position without liquidity, or one with an id above the maximum.
        poolIndex = poolIndexes[Protocol.UniswapV4][0];
        depositUntilRefused(account_, poolIndex, DefaultUniswapV4AM.ZeroLiquidity.selector, seed);
        depositUntilRefused(account_, poolIndex, DefaultUniswapV4AM.InvalidId.selector, nextSeed(~seed));
        assertInvariants();
    }

    function testFuzz_Success_probe_PositionsThatDoNotExist(uint256 seed, uint256 id) public {
        // Given: Positions without an account.
        Protocol[2] memory protocols = [Protocol.UniswapV3, Protocol.Metadex03CL];
        for (uint256 i; i < protocols.length; ++i) {
            uint256 index;
            address account_;
            (index, account_) = givenPosition(poolIndexes[protocols[i]][0], seed);
            withdrawPosition(index, account_, seed);
            (Position memory position, Pool memory pool) = positionLedger.getPosition(index);
            assertTrue(registry.isAllowed(pool.asset, position.id));

            // When: The owner burns the position.
            INonfungiblePositionManagerExtension positionManager_ = INonfungiblePositionManagerExtension(pool.asset);
            INonfungiblePositionManagerExtension.DecreaseLiquidityParams memory params;
            (params.tokenId, params.deadline) = (position.id, type(uint256).max);
            params.liquidity = uint128(positionLedger.getLiquidity(index));
            address owner = ledger.ownerOf(account_);
            vm.startPrank(owner);
            positionManager_.decreaseLiquidity(params);
            positionManager_.collect(
                INonfungiblePositionManagerExtension.CollectParams({
                    tokenId: position.id, recipient: owner, amount0Max: type(uint128).max, amount1Max: type(uint128).max
                })
            );
            positionManager_.burn(position.id);
            vm.stopPrank();

            // Then: It is not allowed, just as an id that was never minted.
            assertFalse(registry.isAllowed(pool.asset, position.id));
            assertFalse(registry.isAllowed(pool.asset, bound(id, position.id, type(uint256).max)));
        }
        id = bound(id, positionManagerV4.nextTokenId(), type(uint256).max);
        assertFalse(registry.isAllowed(address(positionManagerV4), id));
    }

    function testFuzz_Success_probe_HooksWithARemoveFlag(uint256 seed) public {
        // Given: Pools whose hooks have a flag for one or both of the callbacks on a removal.
        address account_ = givenAccount(seed);
        address accountWithoutCreditor = ledger.accountIn(Regime.NoCreditor, seed);
        uint256[] memory indexes = poolIndexes[Protocol.UniswapV4];
        for (uint256 i = 3; i < indexes.length; ++i) {
            // When: Owners deposit positions while the hooks have no asset module.
            depositUntilRefused(account_, indexes[i], positionOwnerHandler.EMPTY_REVERT(), seed);
            invariant_hooks();

            // And: An asset module adds the hooks.
            positionPoolHandler.addHooks(indexes[i]);

            // Then: A creditor takes the positions, an account without one does not.
            (uint256 index,) = givenPosition(indexes[i], seed);
            (Position memory position,) = positionLedger.getPosition(index);
            assertEq(v4HooksRegistry.getAssetModule(position.id), address(uniswapV4RemoveHooksAM));
            depositUntilRefused(
                accountWithoutCreditor, indexes[i], RegistryErrors.AssetNotAllowed.selector, nextSeed(~seed)
            );
        }
        assertInvariants();
    }

    function testFuzz_Success_probe_PriceOfZero(uint256 seed) public {
        // Given: A position of Uniswap V4 in an account with a creditor.
        uint256 poolIndex = poolIndexes[Protocol.UniswapV4][0];
        (uint256 index, address account_) = givenPosition(poolIndex, seed);

        // When: The price of a token falls to zero.
        address oracle = address(mockOracles.token1ToUsd);
        givenRate(oracle, 0, 10 ** (18 - mockOracles.token1ToUsd.decimals()) - 1, seed);
        assertEq(ledger.getRate(address(mockERC20.token1), 0), 0);
        assertInvariants();

        // Then: A deposit of a position of Uniswap V4 is refused, the others are taken.
        depositUntilRefused(account_, poolIndex, positionOwnerHandler.EMPTY_REVERT(), seed);
        givenPosition(poolIndexes[Protocol.UniswapV3][1], seed);
        givenPosition(poolIndexes[Protocol.Metadex03CL][1], seed);
        givenPosition(poolIndexes[Protocol.WrappedMetadex03][0], seed);

        // And: The position can leave.
        withdrawPosition(index, account_, seed);
        assertInvariants();
    }

    function testFuzz_Success_probe_StalePrices(uint256 seed) public {
        // Given: A position in an account with a creditor.
        uint256 poolIndex = poolIndexes[Protocol.UniswapV3][0];
        (uint256 index, address account_) = givenPosition(poolIndex, seed);

        // When: The oracles post no rounds.
        while (ledger.isActive(address(mockERC20.stable1), 0)) {
            seed = nextSeed(seed);
            oracleHandler.passTime(seed);
        }

        // Then: Deposits and withdrawals are refused.
        depositUntilRefused(account_, poolIndex, OracleModule.InactiveOracle.selector, seed);
        bytes4 selector = positionOwnerHandler.withdraw.selector;
        while (positionOwnerHandler.revertsByReason(selector, OracleModule.InactiveOracle.selector) == 0) {
            seed = nextSeed(seed);
            positionOwnerHandler.withdraw(indexOf(account_), seed, seed);
        }
        assertInvariants();

        // When: The oracles post again.
        oracleHandler.postRounds();

        // Then: The position can leave.
        withdrawPosition(index, account_, seed);
        assertInvariants();
    }

    function testFuzz_Success_probe_DerivedAssetUnderADerivedAsset(uint256 seed) public {
        uint256[4] memory indexes = [
            poolIndexes[Protocol.WrappedMetadex03][0],
            poolIndexes[Protocol.WrappedMetadex03][1],
            poolIndexes[Protocol.StakedMetadex03][0],
            poolIndexes[Protocol.StakedMetadex03CL][0]
        ];
        for (uint256 i; i < indexes.length; ++i) {
            uint256 index;
            address account_;
            uint256 underlyingExposure;
            while (underlyingExposure == 0) {
                // When: Owners deposit positions with an asset below them.
                seed = nextSeed(seed);
                (index, account_) = givenPosition(indexes[i], seed);

                // Then: The creditor has an exposure to both.
                address creditor = ledger.creditorOf(account_);
                (uint256 exposure,) = positionLedger.getAssetExposure(creditor, index);
                assertEq(exposure, 1);
                DerivedAM assetModule = DerivedAM(positionLedger.getPool(indexes[i]).assetModule);
                bytes32 assetKey = positionLedger.assetKeyOf(index);
                underlyingExposure = assetModule.lastExposureAssetToUnderlyingAsset(creditor, assetKey, 0)
                    + assetModule.lastExposureAssetToUnderlyingAsset(creditor, assetKey, 1);
            }
            assertInvariants();

            // And: The position can leave.
            withdrawPosition(index, account_, seed);
        }
        assertInvariants();
    }

    function testFuzz_Success_probe_ExposuresSinceTheLastSync(uint256 seed) public {
        // Given: A volatile and a stable pool.
        address account_ = givenAccount(seed);
        address creditor = ledger.creditorOf(account_);
        for (uint256 i; i < 2; ++i) {
            // When: Prices move between deposits and withdrawals of its liquidity.
            uint256 regimes;
            while (regimes != 2 ** 8 - 1) {
                seed = nextSeed(seed);
                if (seed % 2 == 0) deposit(account_, poolIndexes[Protocol.Metadex03][i], seed);
                else positionOwnerHandler.withdraw(indexOf(account_), nextSeed(seed), seed);
                regimes |= getExposureRegimes(creditor, address(pools[i]));
                oracleHandler.movePrice((i == 0 ? 4 : 0) + 2 * (seed / 2 % 2), nextSeed(seed));
                regimes |= getExposureRegimes(creditor, address(pools[i]));
            }
        }

        // Then: The exposures were equal, larger and smaller, in tokens and in USD.
        assertInvariants();
    }

    function testFuzz_Success_probe_WithdrawalAboveALoweredProtocolCap(uint256 seed) public {
        for (uint256 i; i < concentratedProtocols.length; ++i) {
            // Given: A position in an account with a creditor.
            uint256 poolIndex = poolIndexes[concentratedProtocols[i]][0];
            (uint256 index, address account_) = givenPosition(poolIndex, seed);

            // When: The limit of the protocol is set at or below its exposure.
            uint256 lowered = protocolRiskManagerHandler.ghostProtocolCapsBelowExposure();
            while (protocolRiskManagerHandler.ghostProtocolCapsBelowExposure() == lowered) {
                seed = nextSeed(seed);
                protocolRiskManagerHandler.setRiskParametersOfDerivedAM(
                    creditorIndexOf(account_), poolIndex, seed, seed
                );
            }

            // Then: Deposits are refused, the position can leave.
            depositUntilRefused(account_, poolIndex, AssetModule.ExposureNotInLimits.selector, seed);
            uint256 withdrawals = positionOwnerHandler.ghostWithdrawalsAtCap();
            withdrawPosition(index, account_, seed);
            assertGt(positionOwnerHandler.ghostWithdrawalsAtCap(), withdrawals);
        }
        assertInvariants();
    }

    function testFuzz_Success_probe_WithdrawalAboveALoweredCapOfAnUnderlyingAsset(uint256 seed) public {
        // Given: A position in an account with a creditor.
        uint256 poolIndex = poolIndexes[Protocol.WrappedMetadex03][1];
        (uint256 index, address account_) = givenPosition(poolIndex, seed);

        // When: The limits of the primary assets below it are set at or below their exposures.
        for (uint256 i; i < 2; ++i) {
            uint256 lowered = protocolRiskManagerHandler.ghostCapsBelowExposure();
            while (protocolRiskManagerHandler.ghostCapsBelowExposure() == lowered) {
                seed = nextSeed(seed);
                protocolRiskManagerHandler.setRiskParametersOfPrimaryAsset(
                    creditorIndexOf(account_), i, seed, seed, seed
                );
            }
        }

        // Then: Deposits are refused, the position can leave.
        depositUntilRefused(account_, poolIndex, AssetModule.ExposureNotInLimits.selector, seed);
        uint256 withdrawals = positionOwnerHandler.ghostWithdrawalsAtCap();
        withdrawPosition(index, account_, seed);
        assertGt(positionOwnerHandler.ghostWithdrawalsAtCap(), withdrawals);

        // And: The other assets of the account can leave its creditor.
        positionOwnerHandler.closeMarginAccount(indexOf(account_));
        assertEq(ledger.creditorOf(account_), address(0));
        assertInvariants();
    }

    function testFuzz_Success_probe_ExposureOneBelowTheCap(uint256 seed) public {
        // Given: A position with a value that its owner takes out of an account again.
        uint256 poolIndex = poolIndexes[Protocol.UniswapV3][0];
        uint256 index;
        address account_;
        address creditor;
        uint256 usdValue;
        while (usdValue == 0) {
            seed = nextSeed(seed);
            (index, account_) = givenPosition(poolIndex, seed);
            creditor = ledger.creditorOf(account_);
            (, usdValue) = positionLedger.getAssetExposure(creditor, index);
        }
        withdrawPosition(index, account_, seed);

        // When: The limit of the protocol is the exposure with the position, then one above it.
        (uint256 usdExposure,,) = uniV3AM.riskParams(creditor);
        usdExposure += usdValue;
        for (uint256 cap = usdExposure; cap <= usdExposure + 1; ++cap) {
            vm.prank(users.riskManager);
            registry.setRiskParametersOfDerivedAM(creditor, address(uniV3AM), uint112(cap), 10_000);
            uint256 positionSeed = index;
            while (nextSeed(positionSeed) % 4 != 0) positionSeed += positionLedger.positionsLength();
            positionOwnerHandler.deposit(indexOf(account_), poolIndex, positionSeed);

            // Then: Only the second deposit goes through.
            assertInvariants();
            (uint256 exposure,) = positionLedger.getAssetExposure(creditor, index);
            assertEq(exposure, cap - usdExposure);
        }
        (uint256 usdExposure_,,) = uniV3AM.riskParams(creditor);
        assertEq(usdExposure_, usdExposure);
    }

    function testFuzz_Success_probe_ExposureOneBelowTheCapOfAnUnderlyingAsset(uint256 seed) public {
        // Given: A position with some token 0 that its owner takes out of an account again.
        uint256 poolIndex = poolIndexes[Protocol.UniswapV3][0];
        uint256 index;
        address account_;
        address creditor;
        uint256 amount;
        while (amount == 0) {
            seed = nextSeed(seed);
            (index, account_) = givenPosition(poolIndex, seed);
            creditor = ledger.creditorOf(account_);
            (, uint256[] memory amounts) = positionLedger.tryGetUnderlyingAssetsAmounts(creditor, index, 1);
            amount = amounts[0];
        }
        withdrawPosition(index, account_, seed);

        // When: The limit of the token is the exposure with the position, then one above it.
        address token = positionLedger.getPool(poolIndex).underlyingAssets[0];
        (uint256 exposure,) = ledger.getExposure(creditor, token, 0);
        exposure += amount;
        for (uint256 cap = exposure; cap <= exposure + 1; ++cap) {
            vm.prank(users.riskManager);
            registry.setRiskParametersOfPrimaryAsset(creditor, token, 0, uint112(cap), 0, 0);
            uint256 positionSeed = index;
            while (nextSeed(positionSeed) % 4 != 0) positionSeed += positionLedger.positionsLength();
            positionOwnerHandler.deposit(indexOf(account_), poolIndex, positionSeed);

            // Then: Only the second deposit goes through.
            assertInvariants();
            (uint256 exposurePosition,) = positionLedger.getAssetExposure(creditor, index);
            assertEq(exposurePosition, cap - exposure);
        }
        (uint256 exposure_,) = ledger.getExposure(creditor, token, 0);
        assertEq(exposure_, exposure);
    }

    function testFuzz_Success_probe_ExposureOneBelowTheCapOfADepositedToken(uint256 seed) public {
        // Given: The exposure to a token before and after a deposit of it.
        address account_ = givenAccount(seed);
        address creditor = ledger.creditorOf(account_);
        uint256 poolIndex = poolIndexes[Protocol.PrimaryAsset][0];
        address token = positionLedger.getPool(poolIndex).asset;
        (uint256 exposureBefore,) = ledger.getExposure(creditor, token, 0);
        uint256 exposure = exposureBefore;
        while (exposure == exposureBefore) {
            seed = nextSeed(seed);
            uint256 snapshot = vm.snapshotState();
            positionOwnerHandler.deposit(indexOf(account_), poolIndex, seed);
            (exposure,) = ledger.getExposure(creditor, token, 0);
            vm.revertToState(snapshot);
        }

        // When: The limit of the token is the exposure after the deposit, then one above it.
        for (uint256 cap = exposure; cap <= exposure + 1; ++cap) {
            uint256 snapshot = vm.snapshotState();
            vm.prank(users.riskManager);
            registry.setRiskParametersOfPrimaryAsset(creditor, token, 0, uint112(cap), 0, 0);
            positionOwnerHandler.deposit(indexOf(account_), poolIndex, seed);

            // Then: Only the second deposit goes through.
            assertInvariants();
            (uint256 exposure_,) = ledger.getExposure(creditor, token, 0);
            assertEq(exposure_, cap == exposure ? exposureBefore : exposure);
            vm.revertToState(snapshot);
        }
    }

    function testFuzz_Success_probe_NumberOfRecursiveCalls(uint256 seed) public {
        for (uint256 i; i < 2; ++i) {
            // Given: A position with derived or primary assets below it, at a creditor.
            uint256 poolIndex = poolIndexes[i == 0 ? Protocol.WrappedMetadex03 : Protocol.UniswapV3][0];
            (uint256 index, address account_) = givenPosition(poolIndex, seed);

            // When: The creditor allows less calls than the position takes.
            address creditor = ledger.creditorOf(account_);
            uint256 recursiveCalls = positionLedger.recursiveCallsOf(poolIndex);
            uint256 maxRecursiveCalls = type(uint256).max;
            while (maxRecursiveCalls >= recursiveCalls) {
                seed = nextSeed(seed);
                protocolRiskManagerHandler.setRiskParameters(
                    creditorIndexOf(account_), seed, seed, bound(seed, 1, recursiveCalls - 1)
                );
                (,, maxRecursiveCalls) = registry.riskParams(creditor);
            }

            // Then: Deposits are refused, the position can leave.
            depositUntilRefused(account_, poolIndex, RegistryErrors.MaxRecursiveCallsReached.selector, seed);
            withdrawPosition(index, account_, seed);

            // When: The creditor allows as many calls as the position takes.
            vm.prank(users.riskManager);
            registry.setRiskParameters(creditor, 0, 0, uint64(recursiveCalls));

            // Then: A deposit goes through.
            givenPosition(poolIndex, seed);
        }
        assertInvariants();
    }

    function testFuzz_Success_probe_ExposureUpToTheMaximum(uint256 seed) public {
        // Given: A primary asset without a limit.
        address account_ = givenAccount(seed);
        uint256[] memory indexes = poolIndexes[Protocol.PrimaryAsset];

        // When: An owner deposits until it is refused.
        uint256 poolIndex = indexes[seed % 4];
        depositUntilRefused(account_, poolIndex, AssetModule.ExposureNotInLimits.selector, seed);

        // Then: The exposure stays below the maximum.
        Pool memory pool = positionLedger.getPool(poolIndex);
        (uint256 exposure, uint256 maxExposure) = positionLedger.getCap(ledger.creditorOf(account_), poolIndex);
        assertEq(maxExposure, type(uint112).max);
        assertGt(exposure, 0);
        assertLt(exposure, maxExposure);
        assertEq(pool.asset, ledger.assets(seed % 4));
        assertInvariants();
    }

    function testFuzz_Success_probe_RiskFactors(uint256 seed) public {
        // Given: Positions of two protocols at a creditor.
        uint256[2] memory indexes = [poolIndexes[Protocol.UniswapV3][0], poolIndexes[Protocol.UniswapV4][1]];
        givenPosition(indexes[0], seed);
        (, address account_) = givenPosition(indexes[1], seed);
        address creditor = ledger.creditorOf(account_);
        for (uint256 i; i < indexes.length; ++i) {
            Pool memory pool = positionLedger.getPool(indexes[i]);

            // When: The risk manager sets the factors of the protocol and of both tokens.
            uint256 regimes;
            while (regimes != 2 ** 5 - 1) {
                seed = nextSeed(seed);
                uint256 riskFactor = seed % 3 == 0 ? 0 : seed % 3 == 1 ? seed : 10_000;
                protocolRiskManagerHandler.setRiskParametersOfDerivedAM(
                    creditorIndexOf(account_), indexes[i], seed, riskFactor
                );
                protocolRiskManagerHandler.setRiskParametersOfPrimaryAsset(
                    creditorIndexOf(account_), seed % 2, seed, nextSeed(seed), seed
                );
                invariant_lowestFactor();
                invariant_sameAnswer();

                // Then: The factor is zero, between and one, and either token has the lowest.
                (,, uint16 riskFactor_) = DerivedAM(pool.assetModule).riskParams(creditor);
                regimes |= riskFactor_ == 0 ? 1 : riskFactor_ < 10_000 ? 2 : 4;
                uint16[2] memory factors;
                for (uint256 j; j < 2; ++j) {
                    bytes32 assetKey = bytes32(uint256(uint160(pool.underlyingAssets[j])));
                    (,,, factors[j]) = erc20AM.riskParams(creditor, assetKey);
                }
                if (factors[0] != factors[1]) regimes |= factors[0] < factors[1] ? 8 : 16;
            }
        }
        assertInvariants();
    }

    function testFuzz_Success_probe_StableReservesAtAnyPrices(uint256 seed) public {
        // Given: A stable pool with liquidity at a creditor.
        uint256 poolIndex = poolIndexes[Protocol.Metadex03][1];
        uint256 index = positionLedger.indexOf(address(pools[1]), 0);
        (address token0, address token1) = pools[1].tokens();

        // When: The prices of its tokens and its reserves move.
        uint256 regimes;
        while (regimes != 2 ** 6 - 1) {
            (uint256 rate0, uint256 rate1) = (ledger.getRate(token0, 0), ledger.getRate(token1, 0));
            regimes |= rate0 == rate1 ? 1 : rate0 < rate1 ? 2 : 4;
            uint256 value0 = pools[1].reserve0() * rate0 / ledger.unitOf(token0);
            uint256 value1 = pools[1].reserve1() * rate1 / ledger.unitOf(token1);
            regimes |= value0 == value1 ? 8 : value0 < value1 ? 16 : 32;
            seed = nextSeed(seed);
            positionOwnerHandler.deposit(seed, poolIndex, seed);
            oracleHandler.movePrice(2 * (seed % 2), nextSeed(seed));
            poolHandler.swap(1, seed, seed % 2 == 0);
            invariant_valueOfReservesAtTheTrustedPrice();
            invariant_reservesHaveNoEffect();
        }

        // And: The prices are so far apart that the ratio of the reserves rounds to zero.
        for (uint256 i; i < 2; ++i) {
            uint256 unit = 10 ** (18 - mockOracles.stable1ToUsd.decimals());
            (ArcadiaOracle low, ArcadiaOracle high) = i == 0
                ? (mockOracles.stable1ToUsd, mockOracles.stable2ToUsd)
                : (mockOracles.stable2ToUsd, mockOracles.stable1ToUsd);
            givenRate(address(low), unit, 2 * unit, seed);
            givenRate(address(high), 6e18 * unit, ledger.MAX_RATE(), seed);
            while (!isActive(positionLedger.getPool(poolIndex))) oracleHandler.postRounds();

            // Then: The pool has no value.
            (, uint256[] memory amounts) =
                positionLedger.tryGetUnderlyingAssetsAmounts(address(creditorUsd), index, pools[1].totalSupply());
            assertEq(amounts[0] + amounts[1], 0);
            assertInvariants();
        }
    }

    function testFuzz_Success_probe_PositionsMoveToAnotherCreditor(uint256 seed) public {
        // Given: Positions of several protocols at a creditor, the native token below one.
        (, address account_) = givenPosition(poolIndexes[Protocol.UniswapV4][2], seed);
        address creditor = ledger.creditorOf(account_);
        bytes4 selector = positionOwnerHandler.deposit.selector;
        uint256[2] memory indexes = [poolIndexes[Protocol.UniswapV3][0], poolIndexes[Protocol.StakedMetadex03CL][0]];
        for (uint256 i; i < indexes.length; ++i) {
            uint256 successes = positionOwnerHandler.successes(selector);
            while (positionOwnerHandler.successes(selector) == successes) {
                seed = nextSeed(seed);
                positionOwnerHandler.deposit(indexOf(account_), indexes[i], seed);
            }
        }

        // When: Its owner opens a margin account at another creditor.
        selector = positionOwnerHandler.openMarginAccount.selector;
        while (ledger.creditorOf(account_) == creditor) {
            seed = nextSeed(seed);
            uint256 refused = positionOwnerHandler.reverts(selector);
            positionOwnerHandler.openMarginAccount(indexOf(account_), seed);
            if (positionOwnerHandler.reverts(selector) == refused) continue;
            positionOwnerHandler.withdraw(indexOf(account_), seed, seed);
        }
        assertInvariants();

        // And: Leaves that one as well.
        positionOwnerHandler.closeMarginAccount(indexOf(account_));

        // Then: No creditor has the positions.
        assertEq(ledger.creditorOf(account_), address(0));
        assertInvariants();
    }

    /* //////////////////////////////////////////////////////////////
                               INVARIANTS
    ////////////////////////////////////////////////////////////// */

    function invariant_exposureIsWhatAccountsHold() public view {
        for (uint256 i; i < ledger.creditorsLength(); ++i) {
            address creditor = ledger.creditors(i);
            uint256[] memory exposures = getHeldExposures(creditor);
            for (uint256 j; j < exposures.length; ++j) {
                (uint256 exposure,) = positionLedger.getAssetExposure(creditor, j);
                assertEq(exposure, exposures[j]);
            }
        }
    }

    function invariant_usdExposureAddsUp() public view {
        address[] memory modules = new address[](positionLedger.positionsLength());
        for (uint256 i; i < modules.length; ++i) {
            (, Pool memory pool) = positionLedger.getPosition(i);
            modules[i] = pool.assetModule;
        }
        for (uint256 i; i < ledger.creditorsLength(); ++i) {
            address creditor = ledger.creditors(i);
            for (uint256 j; j < assetModules.length; ++j) {
                uint256 usdExposure;
                for (uint256 k; k < modules.length; ++k) {
                    if (modules[k] != assetModules[j]) continue;
                    (, uint256 usdExposureAsset) = positionLedger.getAssetExposure(creditor, k);
                    usdExposure += usdExposureAsset;
                }
                (uint112 usdExposureProtocol,,) = DerivedAM(assetModules[j]).riskParams(creditor);
                assertEq(usdExposureProtocol, usdExposure);
            }
        }
    }

    function invariant_caps() public view {
        assertEq(positionOwnerHandler.ghostDepositsAtCap(), 0);
        assertEq(positionOwnerHandler.ghostDepositsPastMaxCalls(), 0);
    }

    function invariant_withdrawalsNeverBlockedByCaps() public view {
        bytes4[2] memory selectors =
            [positionOwnerHandler.withdraw.selector, positionOwnerHandler.closeMarginAccount.selector];
        bytes4[2] memory reasons =
            [AssetModule.ExposureNotInLimits.selector, RegistryErrors.MaxRecursiveCallsReached.selector];
        for (uint256 i; i < selectors.length; ++i) {
            for (uint256 j; j < reasons.length; ++j) {
                assertEq(positionOwnerHandler.revertsByReason(selectors[i], reasons[j]), 0);
            }
        }
    }

    function invariant_roundTrip() public view {
        for (uint256 i; i < ledger.creditorsLength(); ++i) {
            address creditor = ledger.creditors(i);
            for (uint256 j; j < positionLedger.positionsLength(); ++j) {
                (uint256 exposure, uint256 usdExposure) = positionLedger.getAssetExposure(creditor, j);
                if (exposure > 0) continue;
                assertEq(usdExposure, 0);
                (, Pool memory pool) = positionLedger.getPosition(j);
                bytes32 assetKey = positionLedger.assetKeyOf(j);
                for (uint256 k; k < pool.underlyingAssets.length; ++k) {
                    assertEq(DerivedAM(pool.assetModule).lastExposureAssetToUnderlyingAsset(creditor, assetKey, k), 0);
                }
            }
        }
    }

    function invariant_factors() public view {
        for (uint256 i; i < ledger.creditorsLength(); ++i) {
            for (uint256 j; j < assetModules.length; ++j) {
                (,, uint16 riskFactor) = DerivedAM(assetModules[j]).riskParams(ledger.creditors(i));
                assertLe(riskFactor, 10_000);
            }
        }
    }

    function invariant_valueAtTheTrustedPrice() public view {
        for (uint256 i; i < positionLedger.positionsLength(); ++i) {
            if (!isPriced(i)) continue;
            (uint256 rate0, uint256 rate1) = getRates(i);
            uint160 sqrtPriceX96 = getTrustedSqrtPriceX96(rate0, rate1);
            uint256 usdValue = getUsdValue(i, getSqrtPriceX96(i), rate0, rate1);
            usdValue += (rate0 + rate1).mulDivUp(1, 1e18) + 1 + getRoundingOfSqrtPrice(i, sqrtPriceX96, rate1);
            assertLe(getUsdValue(i, sqrtPriceX96, rate0, rate1), usdValue);
        }
    }

    function invariant_valueOfReservesAtTheTrustedPrice() public view {
        for (uint256 i; i < pools.length; ++i) {
            uint256 index = positionLedger.indexOf(address(pools[i]), 0);
            (, Pool memory pool) = positionLedger.getPosition(index);
            if (!isActive(pool)) continue;
            (bool success, uint256[] memory amounts) =
                positionLedger.tryGetUnderlyingAssetsAmounts(address(creditorUsd), index, pools[i].totalSupply());
            if (!success) continue;
            (uint256 rate0, uint256 rate1) = getRates(index);
            (uint256 reserve0, uint256 reserve1,) = pools[i].getReserves();
            uint256 value = amounts[0] * rate0 + amounts[1] * rate1;
            uint256 rounding = isStable(i) ? getRoundingOfStablePool(i, value, rate0, rate1) : 0;
            assertLe(value, reserve0 * rate0 + reserve1 * rate1 + rounding);
        }
    }

    function invariant_poolPriceHasNoEffect() public view {
        for (uint256 i; i < positionLedger.positionsLength(); ++i) {
            if (!isPriced(i)) continue;
            (uint256 rate0, uint256 rate1) = getRates(i);
            (uint256 principal0, uint256 principal1) = getPrincipalAmounts(i, getTrustedSqrtPriceX96(rate0, rate1));
            (bool success, uint256[] memory amounts) =
                positionLedger.tryGetUnderlyingAssetsAmounts(address(creditorUsd), i, 1);
            if (!success) {
                assertGt(principal0 + principal1, type(uint112).max);
                continue;
            }
            (uint256 cap0, uint256 cap1) = getFeeCaps(i);
            (uint256 fee0, uint256 fee1) = getFeeAmounts(i);
            assertEq(amounts[0], principal0 + (fee0 < cap0 ? fee0 : cap0));
            assertEq(amounts[1], principal1 + (fee1 < cap1 ? fee1 : cap1));
        }
    }

    function invariant_reservesHaveNoEffect() public {
        for (uint256 i; i < pools.length; ++i) {
            uint256 index = positionLedger.indexOf(address(pools[i]), 0);
            (, Pool memory pool) = positionLedger.getPosition(index);
            if (!isActive(pool)) continue;
            uint256 totalSupply = pools[i].totalSupply();
            (uint256 unit0, uint256 unit1) = (1, 1);
            if (isStable(i)) {
                unit0 = 1e18 / ledger.unitOf(pools[i].token0());
                unit1 = 1e18 / ledger.unitOf(pools[i].token1());
            }
            uint256 unit = unit0 > unit1 ? unit0 : unit1;
            (uint256 reserve0, uint256 reserve1,) = pools[i].getReserves();
            (reserve0, reserve1) = (reserve0 * unit0 / unit * unit, reserve1 * unit1 / unit * unit);

            bytes memory data = abi.encodeCall(IMetadex03V2Pool.getReserves, ());
            vm.mockCall(address(pools[i]), data, abi.encode(reserve0 / unit0, reserve1 / unit1, 0));
            (bool success, uint256[] memory amounts) =
                positionLedger.tryGetUnderlyingAssetsAmounts(address(creditorUsd), index, totalSupply);
            vm.mockCall(address(pools[i]), data, abi.encode(reserve1 / unit0, reserve0 / unit1, 0));
            (bool mirroredSuccess, uint256[] memory mirroredAmounts) =
                positionLedger.tryGetUnderlyingAssetsAmounts(address(creditorUsd), index, totalSupply);
            vm.clearMockedCalls();
            assertEq(success, mirroredSuccess);
            if (!success) continue;
            assertEq(amounts[0], mirroredAmounts[0]);
            assertEq(amounts[1], mirroredAmounts[1]);
        }
    }

    function invariant_feeCap() public view {
        for (uint256 i; i < positionLedger.positionsLength(); ++i) {
            if (!isPriced(i)) continue;
            (uint256 rate0, uint256 rate1) = getRates(i);
            (uint256 principal0, uint256 principal1) = getPrincipalAmounts(i, getTrustedSqrtPriceX96(rate0, rate1));
            (bool success, uint256[] memory amounts) =
                positionLedger.tryGetUnderlyingAssetsAmounts(address(creditorUsd), i, 1);
            if (!success) continue;
            (, Pool memory pool) = positionLedger.getPosition(i);
            if (pool.protocol == Protocol.UniswapV4) {
                uint256 usdValue =
                    FullMath.mulDiv(principal0, rate0, 1e18) + FullMath.mulDiv(principal1, rate1, 1e18) + 1;
                assertLe(FullMath.mulDiv(amounts[0] - principal0, rate0, 1e18), usdValue);
                assertLe(FullMath.mulDiv(amounts[1] - principal1, rate1, 1e18), usdValue);
            } else {
                assertLe(amounts[0] - principal0, principal0);
                assertLe(amounts[1] - principal1, principal1);
            }
        }
    }

    function invariant_liquidityOfTheDeposit() public view {
        for (uint256 i; i < positionLedger.positionsLength(); ++i) {
            (Position memory position, Pool memory pool) = positionLedger.getPosition(i);
            if (pool.protocol != Protocol.UniswapV3 && pool.protocol != Protocol.Metadex03CL) continue;
            uint256 liquidity = UniswapV3AMExtension(pool.assetModule).getAssetToLiquidity(position.id);
            assertEq(liquidity, positionLedger.liquidityOf(i));
            assertLe(liquidity, positionLedger.getLiquidity(i));
        }
    }

    function invariant_lowestFactor() public view {
        for (uint256 i; i < positionLedger.positionsLength(); ++i) {
            (Position memory position, Pool memory pool) = positionLedger.getPosition(i);
            bool hasTwoTokens = hasConcentratedLiquidity(pool.protocol) || pool.protocol == Protocol.Metadex03;
            if (!hasTwoTokens || !isListed(pool) || position.id > type(uint96).max) continue;
            for (uint256 j; j < ledger.creditorsLength(); ++j) {
                address creditor = ledger.creditors(j);
                (uint256 collateralFactor, uint256 liquidationFactor) = getLowestFactors(creditor, pool);
                (uint16 collateralFactor_, uint16 liquidationFactor_) =
                    AssetModule(pool.assetModule).getRiskFactors(creditor, pool.asset, position.id);
                assertEq(collateralFactor_, collateralFactor);
                assertEq(liquidationFactor_, liquidationFactor);
                try AssetModule(pool.assetModule).getValue(creditor, pool.asset, position.id, 1) returns (
                    uint256, uint256 collateralFactorOfValue, uint256 liquidationFactorOfValue
                ) {
                    assertEq(collateralFactorOfValue, collateralFactor);
                    assertEq(liquidationFactorOfValue, liquidationFactor);
                } catch { }
            }
        }
    }

    function invariant_hooks() public view {
        uint256[] memory indexes = poolIndexes[Protocol.UniswapV4];
        for (uint256 i; i < positionLedger.positionsLength(); ++i) {
            (Position memory position, Pool memory pool) = positionLedger.getPosition(i);
            if (pool.protocol != Protocol.UniswapV4) continue;
            address hooks = address(pool.poolKey.hooks);
            bool isDefault = pool.assetModule == address(uniswapV4AM);
            bool isAccepted = isDefault || positionLedger.areHooksAdded(hooks);
            assertEq(isDefault, position.poolIndex < indexes[3]);
            assertEq(v4HooksRegistry.getAssetModule(position.id), isAccepted ? pool.assetModule : address(0));

            address otherModule = isDefault ? address(uniswapV4RemoveHooksAM) : address(uniswapV4AM);
            for (uint256 j; j < ledger.creditorsLength(); ++j) {
                (uint112 exposure,) =
                    DerivedAM(otherModule).lastExposuresAsset(ledger.creditors(j), positionLedger.assetKeyOf(i));
                assertEq(exposure, 0);
            }
            if (!isAccepted) assertFalse(registry.isAllowed(pool.asset, position.id));
        }
    }

    function invariant_sameAnswer() public view {
        for (uint256 i; i < positionLedger.positionsLength(); ++i) {
            (Position memory position, Pool memory pool) = positionLedger.getPosition(i);
            if (pool.protocol != Protocol.UniswapV4 || !isPriced(i)) continue;
            if (v4HooksRegistry.getAssetModule(position.id) == address(0)) continue;
            for (uint256 j; j < ledger.creditorsLength(); ++j) {
                address creditor = ledger.creditors(j);
                (uint256 usdValue, uint256 collateralFactor, uint256 liquidationFactor) =
                    AssetModule(pool.assetModule).getValue(creditor, pool.asset, position.id, 1);
                (uint256 usdValue_, uint256 collateralFactor_, uint256 liquidationFactor_) =
                    v4HooksRegistry.getValue(creditor, pool.asset, position.id, 1);
                assertEq(usdValue_, usdValue);
                assertEq(collateralFactor_, collateralFactor);
                assertEq(liquidationFactor_, liquidationFactor);
                (collateralFactor_, liquidationFactor_) =
                    v4HooksRegistry.getRiskFactors(creditor, pool.asset, position.id);
                assertEq(collateralFactor_, collateralFactor);
                assertEq(liquidationFactor_, liquidationFactor);
            }
        }
    }

    /* //////////////////////////////////////////////////////////////
                             HELPER FUNCTIONS
    ////////////////////////////////////////////////////////////// */

    function assertInvariants() internal {
        invariant_exposureIsWhatAccountsHold();
        invariant_usdExposureAddsUp();
        invariant_caps();
        invariant_withdrawalsNeverBlockedByCaps();
        invariant_roundTrip();
        invariant_factors();
        invariant_valueAtTheTrustedPrice();
        invariant_valueOfReservesAtTheTrustedPrice();
        invariant_poolPriceHasNoEffect();
        invariant_reservesHaveNoEffect();
        invariant_feeCap();
        invariant_liquidityOfTheDeposit();
        invariant_lowestFactor();
        invariant_hooks();
        invariant_sameAnswer();
        invariant_revertsOnlyForExpectedReasons();
    }

    function givenAccount(uint256 seed) internal view returns (address account_) {
        // An account with a creditor.
        account_ = ledger.accountIn(Regime.Creditor, seed);
    }

    function givenPosition(uint256 poolIndex, uint256 seed) internal returns (uint256 index, address account_) {
        // A new position of a pool in an account with a creditor.
        account_ = givenAccount(seed);
        uint256 length = positionLedger.positionsLength();
        while (index < length || positionLedger.liquidityOf(index) == 0) {
            seed = nextSeed(seed);
            deposit(account_, poolIndex, seed);
            index = positionLedger.positionsLength() - 1;
        }
    }

    function givenRate(address oracle, uint256 minRate, uint256 maxRate, uint256 seed) internal {
        // An oracle with a rate in a range.
        uint256 index;
        while (ledger.oracles(index) != oracle) ++index;
        while (ledger.rateOf(oracle) < minRate || ledger.rateOf(oracle) > maxRate) {
            seed = nextSeed(seed);
            oracleHandler.movePrice(index, seed);
        }
    }

    function deposit(address account_, uint256 poolIndex, uint256 seed) internal {
        // A deposit of an asset of a pool, after a withdrawal if the account is full.
        (address[] memory assets,,) = AccountV5(account_).generateAssetData();
        if (assets.length == ledger.ASSET_LIMIT()) positionOwnerHandler.withdraw(indexOf(account_), seed, seed);
        positionOwnerHandler.deposit(indexOf(account_), poolIndex, seed);
    }

    function depositUntilRefused(address account_, uint256 poolIndex, bytes4 reason, uint256 seed) internal {
        // Deposits of assets of a pool until one reverts for a reason.
        bytes4 selector = positionOwnerHandler.deposit.selector;
        uint256 refused = positionOwnerHandler.revertsByReason(selector, reason);
        while (positionOwnerHandler.revertsByReason(selector, reason) == refused) {
            seed = nextSeed(seed);
            deposit(account_, poolIndex, seed);
        }
    }

    function withdrawPosition(uint256 index, address account_, uint256 seed) internal {
        // Withdrawals from an account until a position is out of it.
        (Position memory position, Pool memory pool) = positionLedger.getPosition(index);
        while (ERC721(pool.asset).ownerOf(position.id) == account_) {
            seed = nextSeed(seed);
            positionOwnerHandler.withdraw(indexOf(account_), seed, seed);
        }
    }

    function getExposureRegimes(address creditor, address asset) internal view returns (uint256 regimes) {
        // The exposures an asset has now against the last ones, to each token and in USD.
        uint256 index = positionLedger.indexOf(asset, 0);
        (uint256 exposure, uint256 lastUsdExposure) = positionLedger.getAssetExposure(creditor, index);
        (, Pool memory pool) = positionLedger.getPosition(index);
        (bool success, uint256[] memory amounts) =
            positionLedger.tryGetUnderlyingAssetsAmounts(creditor, index, exposure);
        if (!success || exposure == 0) return 0;
        bytes32 assetKey = positionLedger.assetKeyOf(index);
        uint256[2] memory exposures;
        for (uint256 i; i < 2; ++i) {
            exposures[i] = DerivedAM(pool.assetModule).lastExposureAssetToUnderlyingAsset(creditor, assetKey, i);
        }
        if (amounts[0] == exposures[0] && amounts[1] == exposures[1]) regimes |= 1;
        if (amounts[0] > exposures[0]) regimes |= amounts[1] < exposures[1] ? 2 | 4 : 2;
        if (amounts[0] < exposures[0]) regimes |= amounts[1] > exposures[1] ? 8 | 16 : 8;
        (uint256 usdExposure,,) = AssetModule(pool.assetModule).getValue(creditor, asset, 0, exposure);
        regimes |= usdExposure == lastUsdExposure ? 32 : usdExposure < lastUsdExposure ? 64 : 128;
    }

    function getPriceRegime(uint256 index, uint160 sqrtPriceX96) internal view returns (uint256 regime) {
        // If a price is below, inside or above the range of a position.
        (int24 tickLower, int24 tickUpper) = getTicks(index);
        if (sqrtPriceX96 < TickMath.getSqrtRatioAtTick(tickLower)) return 0;
        regime = sqrtPriceX96 < TickMath.getSqrtRatioAtTick(tickUpper) ? 1 : 2;
    }

    function isPricedIn(uint256 index, uint256 poolIndex) internal view returns (bool priced) {
        (Position memory position,) = positionLedger.getPosition(index);
        priced = position.poolIndex == poolIndex && isPriced(index);
    }

    function getFeeCaps(uint256 index) internal view returns (uint256 cap0, uint256 cap1) {
        // The principal at the trusted price, for Uniswap V4 with that of the other token.
        (uint256 rate0, uint256 rate1) = getRates(index);
        (uint256 principal0, uint256 principal1) = getPrincipalAmounts(index, getTrustedSqrtPriceX96(rate0, rate1));
        (cap0, cap1) = (principal0, principal1);
        (, Pool memory pool) = positionLedger.getPosition(index);
        if (pool.protocol != Protocol.UniswapV4) return (cap0, cap1);
        cap0 += FullMath.mulDiv(principal1, rate1, rate0);
        cap1 += FullMath.mulDiv(principal0, rate0, rate1);
    }

    function getHeldExposures(address creditor) internal view returns (uint256[] memory exposures) {
        // The balances of the accounts, and the last exposures to the assets below them.
        exposures = new uint256[](positionLedger.positionsLength());
        for (uint256 i; i < ledger.accountsLength(); ++i) {
            if (ledger.creditorOf(ledger.accounts(i)) != creditor) continue;
            (address[] memory assets, uint256[] memory ids, uint256[] memory amounts) =
                AccountV5(ledger.accounts(i)).generateAssetData();
            for (uint256 j; j < assets.length; ++j) {
                exposures[positionLedger.indexOf(assets[j], ids[j])] += amounts[j];
            }
        }
        for (uint256 i; i < exposures.length; ++i) {
            (, Pool memory pool) = positionLedger.getPosition(i);
            bytes32 assetKey = positionLedger.assetKeyOf(i);
            for (uint256 j; j < pool.underlyingAssets.length; ++j) {
                uint256 exposure = DerivedAM(pool.assetModule).lastExposureAssetToUnderlyingAsset(creditor, assetKey, j);
                if (exposure > 0) exposures[positionLedger.indexOf(pool.underlyingAssets[j], 0)] += exposure;
            }
        }
    }

    function hasConcentratedLiquidity(Protocol protocol) internal pure returns (bool hasIt) {
        hasIt = protocol == Protocol.UniswapV3 || protocol == Protocol.UniswapV4 || protocol == Protocol.Metadex03CL;
    }

    function isListed(Pool memory pool) internal view returns (bool listed) {
        listed = ledger.moduleOf(pool.underlyingAssets[0]) != address(0)
            && ledger.moduleOf(pool.underlyingAssets[1]) != address(0);
    }

    function isActive(Pool memory pool) internal view returns (bool active) {
        active = ledger.isActive(pool.underlyingAssets[0], 0) && ledger.isActive(pool.underlyingAssets[1], 0);
    }

    function isStable(uint256 i) internal view returns (bool stable) {
        stable = pools[i].POOL_TYPE() == "V2_STABLE";
    }

    function isPriced(uint256 index) internal view returns (bool priced) {
        // Positions with liquidity, valid rates, and a trusted price that fits in its type.
        (Position memory position, Pool memory pool) = positionLedger.getPosition(index);
        if (!hasConcentratedLiquidity(pool.protocol) || !isListed(pool) || !isActive(pool)) return false;
        if (position.id > type(uint96).max || getLiquidity(index) == 0) return false;
        (uint256 rate0, uint256 rate1) = getRates(index);
        if (rate0 == 0 || rate1 == 0) return pool.protocol != Protocol.UniswapV4;
        priced = rate0 / rate1 <= type(uint128).max;
    }

    function getRates(uint256 index) internal view returns (uint256 rate0, uint256 rate1) {
        // The trusted value of 1e18 of each token.
        (, Pool memory pool) = positionLedger.getPosition(index);
        (rate0, rate1) = (getRate(pool.underlyingAssets[0]), getRate(pool.underlyingAssets[1]));
    }

    function getRate(address token) internal view returns (uint256 rate) {
        rate = 1e18 * ledger.getRate(token, 0) / ledger.unitOf(token);
    }

    function getTrustedSqrtPriceX96(address token0, address token1) internal view returns (uint160 sqrtPriceX96) {
        sqrtPriceX96 = getTrustedSqrtPriceX96(getRate(token0), getRate(token1));
    }

    function getTrustedSqrtPriceX96(uint256 rate0, uint256 rate1) internal view returns (uint160 sqrtPriceX96) {
        sqrtPriceX96 = uniV3AM.getSqrtPriceX96(rate0, rate1);
    }

    function getLiquidity(uint256 index) internal view returns (uint128 liquidity) {
        // The liquidity of the deposit, or that of the position manager without a deposit.
        liquidity = uint128(positionLedger.liquidityOf(index));
        if (liquidity == 0) liquidity = uint128(positionLedger.getLiquidity(index));
    }

    function getTicks(uint256 index) internal view returns (int24 tickLower, int24 tickUpper) {
        (Position memory position, Pool memory pool) = positionLedger.getPosition(index);
        if (pool.protocol == Protocol.UniswapV4) {
            PositionInfo info = positionManagerV4.positionInfo(position.id);
            return (info.tickLower(), info.tickUpper());
        }
        (,,,,, tickLower, tickUpper,,,,,) = INonfungiblePositionManagerExtension(pool.asset).positions(position.id);
    }

    function getSqrtPriceX96(uint256 index) internal view returns (uint160 sqrtPriceX96) {
        (, Pool memory pool) = positionLedger.getPosition(index);
        if (pool.protocol == Protocol.UniswapV4) (sqrtPriceX96,,,) = stateView.getSlot0(pool.poolKey.toId());
        else (sqrtPriceX96,,,,,) = ICLPoolExtension(pool.pool).slot0();
    }

    function getPrincipalAmounts(uint256 index, uint160 sqrtPriceX96)
        internal
        view
        returns (uint256 amount0, uint256 amount1)
    {
        (int24 tickLower, int24 tickUpper) = getTicks(index);
        (amount0, amount1) = LiquidityAmounts.getAmountsForLiquidity(
            sqrtPriceX96,
            TickMath.getSqrtRatioAtTick(tickLower),
            TickMath.getSqrtRatioAtTick(tickUpper),
            getLiquidity(index)
        );
    }

    function getUsdValue(uint256 index, uint160 sqrtPriceX96, uint256 rate0, uint256 rate1)
        internal
        view
        returns (uint256 usdValue)
    {
        (uint256 amount0, uint256 amount1) = getPrincipalAmounts(index, sqrtPriceX96);
        usdValue = FullMath.mulDiv(amount0, rate0, 1e18) + FullMath.mulDiv(amount1, rate1, 1e18);
    }

    function getFeeAmounts(uint256 index) internal view returns (uint256 fee0, uint256 fee1) {
        (Position memory position, Pool memory pool) = positionLedger.getPosition(index);
        if (pool.protocol == Protocol.UniswapV3) (fee0, fee1) = getFeeAmountsV3(position.id);
        else if (pool.protocol == Protocol.UniswapV4) (fee0, fee1) = getFeeAmountsV4(position.id);
        else (fee0, fee1) = getFeeAmountsMetadex03CL(position.id);
    }

    function getLowestFactors(address creditor, Pool memory pool)
        internal
        view
        returns (uint256 collateralFactor, uint256 liquidationFactor)
    {
        (collateralFactor, liquidationFactor) = (type(uint16).max, type(uint16).max);
        for (uint256 i; i < 2; ++i) {
            address asset = pool.underlyingAssets[i];
            (,, uint16 collateralFactor_, uint16 liquidationFactor_) =
                PrimaryAM(ledger.moduleOf(asset)).riskParams(creditor, bytes32(uint256(uint160(asset))));
            if (collateralFactor_ < collateralFactor) collateralFactor = collateralFactor_;
            if (liquidationFactor_ < liquidationFactor) liquidationFactor = liquidationFactor_;
        }
        (,, uint16 riskFactor) = DerivedAM(pool.assetModule).riskParams(creditor);
        collateralFactor = collateralFactor * riskFactor / 10_000;
        liquidationFactor = liquidationFactor * riskFactor / 10_000;
    }

    function getRoundingOfSqrtPrice(uint256 index, uint160 sqrtPriceX96, uint256 rate1)
        internal
        view
        returns (uint256 usdValue)
    {
        // The most the rounded root of the trusted price adds to the value of a position.
        (int24 tickLower,) = getTicks(index);
        uint256 lowest = TickMath.getSqrtRatioAtTick(tickLower);
        if (sqrtPriceX96 > lowest) lowest = sqrtPriceX96;
        uint256 rounding = uint256(getLiquidity(index)).mulDivUp(SQRT_PRICE_ROUNDING * SQRT_PRICE_ROUNDING, lowest);
        usdValue = (rounding / 2 ** 96 + 1).mulDivUp(rate1, 1e18);
    }

    function getRoundingOfStablePool(uint256 i, uint256 value, uint256 rate0, uint256 rate1)
        internal
        view
        returns (uint256 rounding)
    {
        // The most the rounded prices and the rounded ratio add to the value of a stable pool.
        uint256 price0 = rate0 * ledger.unitOf(pools[i].token0()) / 1e18;
        uint256 price1 = rate1 * ledger.unitOf(pools[i].token1()) / 1e18;
        (uint256 lowest, uint256 highest) = price0 < price1 ? (price0, price1) : (price1, price0);
        if (lowest == 0) return value;
        uint256 ratio = lowest * 1e18 / (3 * highest);
        ratio = ratio > 2 ? ratio - 1 : 1;
        rounding = value.mulDivUp(1, lowest) + value.mulDivUp(25, 72 * ratio * ratio);
    }
}
