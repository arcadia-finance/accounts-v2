/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { ArcadiaOracle } from "../utils/mocks/oracles/ArcadiaOracle.sol";
import { BitPackingLib } from "../../src/libraries/BitPackingLib.sol";
import { ERC20Mock } from "../utils/mocks/tokens/ERC20Mock.sol";
import { ERC721 } from "../../lib/solmate/src/tokens/ERC721.sol";
import { Fuzz_Test } from "../fuzz/Fuzz.t.sol";
import { ICLPoolExtension } from "../utils/fixtures/slipstream/extensions/interfaces/ICLPoolExtension.sol";
import { IMetadex03CLGauge } from "../../src/asset-modules/Metadex03/interfaces/IMetadex03CLGauge.sol";
import { IMetadex03V2GaugeFactory } from "../utils/fixtures/metadex03/interfaces/IMetadex03V2GaugeFactory.sol";
import { Metadex03CLFixture } from "../utils/fixtures/metadex03/Metadex03CL.f.sol";
import { StakedMetadex03CLAMExtension } from "../utils/extensions/StakedMetadex03CLAMExtension.sol";
import { StakedMetadex03CLHandler } from "./handlers/StakedMetadex03CLHandler.sol";
import { StakedPositions_Invariant_Test } from "./StakedPositionsInvariant.t.sol";
import { StakedSlipstreamAM } from "../../src/asset-modules/Slipstream/StakedSlipstreamAM.sol";
import { TickMath } from "../../src/asset-modules/UniswapV3/libraries/TickMath.sol";

/**
 * @notice Common logic needed by the invariant tests for contract "StakedMetadex03CLAM" on the root and a leaf chain.
 */
abstract contract StakedMetadex03CLAM_Invariant_Test is StakedPositions_Invariant_Test, Metadex03CLFixture {
    /* //////////////////////////////////////////////////////////////
                                CONSTANTS
    ////////////////////////////////////////////////////////////// */

    uint32 internal constant PRICE_LIFETIME = type(uint32).max / 2;

    /* //////////////////////////////////////////////////////////////
                             TEST CONTRACTS
    ////////////////////////////////////////////////////////////// */

    // forge-lint: disable-next-line(mixed-case-variable)
    StakedMetadex03CLAMExtension internal stakedMetadex03CLAM;
    StakedMetadex03CLHandler internal stakedHandler;

    address[] internal pools;

    /* //////////////////////////////////////////////////////////////
                                  SETUP
    ////////////////////////////////////////////////////////////// */

    function setUp() public virtual override(Fuzz_Test, Metadex03CLFixture) {
        Fuzz_Test.setUp();
        Metadex03CLFixture.setUp();
        vm.warp(PRICE_LIFETIME);
    }

    function setUpOnChain(bool isRoot) internal {
        if (isRoot) {
            deployMetadex03CLOnRoot();
        } else {
            deployMetadex03Periphery(false);
            deployMetadex03CL();
        }
        deployMetadex03CLGaugeFactory();
        rewardToken = ERC20Mock(isRoot ? rootToken : receiptToken);
        addToken(rewardToken);

        vm.startPrank(users.owner);
        stakedMetadex03CLAM = new StakedMetadex03CLAMExtension(
            users.owner, address(registry), address(metadex03CLGaugeFactory), address(rewardToken), users.treasury
        );
        registry.addAssetModule(address(stakedMetadex03CLAM));
        stakedMetadex03CLAM.initialize();
        vm.stopPrank();

        addPool(newToken(false), newToken(true), 1);
        addPool(address(rewardToken), newToken(true), 10);
        addPool(newToken(false), address(rewardToken), 50);
        addPool(newToken(false), newToken(true), 200);
        metadex03CLGaugeFactory.setEmergencyWithdrawEnabled(false);

        IMetadex03V2GaugeFactory[] memory gaugeFactories = new IMetadex03V2GaugeFactory[](1);
        gaugeFactories[0] = IMetadex03V2GaugeFactory(address(metadex03CLGaugeFactory));
        deployGaugeHandler(gaugeFactories);
        stakedHandler = new StakedMetadex03CLHandler(
            pools,
            gauges,
            address(stakedMetadex03CLAM),
            metadex03PositionManager,
            gaugeHandler,
            users.owner,
            users.liquidityProvider,
            getPositionOwners(),
            getRecipients()
        );
        setStakedState(stakedHandler);

        bytes4[] memory selectors = new bytes4[](1);
        selectors[0] = stakedHandler.uniswapV3SwapCallback.selector;
        excludeSelector(FuzzSelector({ addr: address(stakedHandler), selectors: selectors }));
    }

    function addToken(ERC20Mock token) internal {
        // A token of which the price does not get stale, positions are valued at any time.
        ArcadiaOracle oracle = initMockedOracle("TOKEN / USD", 1e18);
        uint80[] memory oracles = new uint80[](1);
        vm.startPrank(users.owner);
        oracles[0] = uint80(chainlinkOM.addOracle(address(oracle), "TOKEN", "USD", PRICE_LIFETIME));
        erc20AM.addAsset(address(token), BitPackingLib.pack(BA_TO_QA_SINGLE, oracles));
        vm.stopPrank();
    }

    function newToken(bool isAboveRewardToken) internal returns (address token) {
        // A token that sorts below or above the reward token.
        do {
            token = address(new ERC20Mock("Token", "TOKEN", 18));
        } while (token > address(rewardToken) != isAboveRewardToken);
        addToken(ERC20Mock(token));
    }

    function addPool(address token0, address token1, int24 tickSpacing) internal {
        // A pool with a gauge that can emit rewards, the last one is not added to the asset module.
        ICLPoolExtension pool = createPoolMetadex03CL(token0, token1, tickSpacing, TickMath.getSqrtRatioAtTick(0), 300);
        address gauge = address(createGaugeMetadex03CL(pool));
        addEmissionsToGauge(gauge, 0);
        pools.push(address(pool));
        gauges.push(gauge);
        if (pools.length == 4) return;
        vm.prank(users.owner);
        stakedMetadex03CLAM.addGauge(gauge);
    }

    /* //////////////////////////////////////////////////////////////
                                 PROBES
    ////////////////////////////////////////////////////////////// */

    function testFuzz_Success_probe_PoolPriceAroundTheRange(uint256 seed) public {
        // Given: Positions with the pool price inside and outside their range.
        bool[3] memory isReached;
        while (!isReached[0] || !isReached[1] || !isReached[2]) {
            seed = nextSeed(seed);
            stakedHandler.mint(0, seed, nextSeed(seed));
            stakedHandler.swap(0, seed);
            (, int24 tick,,,,) = ICLPoolExtension(pools[0]).slot0();
            for (uint256 i; i < stakedHandler.positionsLength(); ++i) {
                (int24 tickLower, int24 tickUpper, uint128 liquidity, address gauge) =
                    stakedMetadex03CLAM.positionState(stakedHandler.positionAt(i));
                if (liquidity == 0 || gauge != gauges[0]) continue;
                isReached[tick < tickLower ? 0 : tick < tickUpper ? 1 : 2] = true;
            }
        }
        gaugeHandler.passBlocks(seed);
        assertInvariants();

        // When: Every owner burns.
        burnAll(seed);

        // Then: The owners have their positions back.
        assertInvariants();
    }

    function testFuzz_Success_probe_PenaltyWindow(uint256 seed) public {
        // Given: Positions that earn emissions while the window of a penalty is open.
        seed = givenEarnings(seed, 1);
        while (stakedHandler.ghostClaimsInPenaltyWindow() == 0) {
            seed = nextSeed(seed);
            gaugeHandler.setPenalty(0, seed, nextSeed(seed));
            stakedHandler.mint(0, seed, nextSeed(seed));
            stakedHandler.claimReward(seed, seed);
        }
        assertInvariants();

        // When: An owner burns in the window.
        while (stakedHandler.ghostExitsInPenaltyWindow() == 0) {
            seed = nextSeed(seed);
            gaugeHandler.setPenalty(0, seed, nextSeed(seed));
            stakedHandler.mint(0, seed, nextSeed(seed));
            stakedHandler.burn(seed, seed);
        }

        // Then: The owner has what the gauge left of its emissions.
        assertInvariants();
    }

    function testFuzz_Success_probe_ClaimInTheBlockOfAnEmergencyBurn(uint256 seed) public {
        // Given: Positions of several owners that earn emissions in one gauge.
        gaugeHandler.setEmergencyWithdrawEnabled(0, true);
        uint256 id;
        uint256 index;
        uint256 paid;
        uint256 reward;
        while (paid >= reward) {
            seed = givenEarnings(seed, 3);

            // When: One owner leaves in an emergency, and the others claim in the same block.
            stakedHandler.emergencyBurn(seed, seed);
            index = stakedHandler.positionsLength();
            while (paid >= reward && index > 0) {
                id = stakedHandler.positionAt(--index);
                if (!stakedHandler.isLive(id)) continue;
                (reward, paid) = (stakedMetadex03CLAM.rewardOf(id), stakedHandler.ghostRewardsPaidTo(id));
                stakedHandler.holdTheBlock();
                stakedHandler.claimReward(seedOf(index), seedOf(index));
                paid = stakedHandler.ghostRewardsPaidTo(id) - paid;
            }

            // Then: A claim pays what the gauge settled before that block.
            assertInvariants();
        }

        // And: Later claims pay the rest.
        paid = stakedHandler.ghostRewardsPaidTo(id);
        while (stakedHandler.ghostRewardsPaidTo(id) == paid) {
            seed = nextSeed(seed);
            gaugeHandler.setEmissions(seed);
            gaugeHandler.passBlocks(seed);
            stakedHandler.claimReward(seedOf(index), seedOf(index));
        }
        assertInvariants();
    }

    function testFuzz_Success_probe_RewardTokenInThePool(uint256 seed) public {
        // Given: Positions in pools with the reward token as token 0 and as token 1.
        for (uint256 i = 1; i <= 2; ++i) {
            uint256 exits = stakedHandler.ghostExits();
            uint256 claims = stakedHandler.ghostClaimsWithRewards();
            while (stakedHandler.ghostExits() == exits || stakedHandler.ghostClaimsWithRewards() == claims) {
                // When: Their owners stake again what they burned, claim and burn, with swaps in between.
                seed = nextSeed(seed);
                stakedHandler.mint(i, seed, nextSeed(seed));
                stakedHandler.swap(i, seed);
                gaugeHandler.passBlocks(seed);
                stakedHandler.claimReward(seed, seed);
                stakedHandler.burn(nextSeed(seed), seed);
            }

            // Then: The reward tokens of the pool are not taken for rewards.
            assertInvariants();
        }
    }

    function testFuzz_Success_probe_IdThatCanNotBeStaked(uint256 seed) public {
        // Given: Ids above the maximum, no liquidity, and pools without an added gauge.
        bytes4 selector = stakedHandler.mint.selector;
        while (
            stakedHandler.revertsByReason(selector, StakedSlipstreamAM.InvalidId.selector) == 0
                || stakedHandler.revertsByReason(selector, StakedSlipstreamAM.ZeroLiquidity.selector) == 0
                || stakedHandler.revertsByReason(selector, StakedSlipstreamAM.GaugeNotValid.selector) == 0
        ) {
            // When: Their owners stake them.
            seed = nextSeed(seed);
            stakedHandler.mint(seed, nextSeed(seed), seed);
        }

        // Then: The calls are refused, the asset module holds no position it did not mint.
        assertInvariants();
    }

    function testFuzz_Success_probe_LiquidityOfOthers(uint256 seed) public {
        // Given: Positions of several owners in one gauge.
        seed = givenEarnings(seed, 2);

        // When: Someone else adds liquidity to a staked position.
        while (stakedHandler.reverts(stakedHandler.increaseLiquidity.selector) == 0) {
            seed = nextSeed(seed);
            stakedHandler.increaseLiquidity(seed, seed);
        }

        // Then: The position keeps the liquidity it was staked with.
        assertInvariants();
    }

    function testFuzz_Success_probe_ReplacedGauge(uint256 seed) public {
        // Given: Positions that earn emissions in a gauge.
        seed = givenEarnings(seed, 2);

        // When: The asset module gets another gauge for their pool.
        stakedMetadex03CLAM.setPoolToGauge(pools[0], gauges[3]);

        // Then: Their owners claim from the gauge they staked in, and burn.
        assertInvariants();
        while (stakedHandler.ghostClaimsWithRewards() == 0) {
            seed = nextSeed(seed);
            stakedHandler.claimReward(seed, seed);
        }
        burnAll(seed);
        assertInvariants();
    }

    function testFuzz_Success_probe_GaugeAddedLater(uint256 seed) public {
        // Given: A pool whose gauge is not added to the asset module.
        // When: The asset module adds it, and an owner stakes a position of the pool.
        while (stakedMetadex03CLAM.poolToGauge(pools[3]) == address(0)) {
            seed = nextSeed(seed);
            stakedHandler.addGauge(3, seed);
        }
        address gauge;
        while (gauge != gauges[3]) {
            seed = nextSeed(seed);
            stakedHandler.mint(3, seed, nextSeed(seed));
            (,,, gauge) =
                stakedMetadex03CLAM.positionState(stakedHandler.positionAt(stakedHandler.positionsLength() - 1));
        }

        // Then: The position is staked in the gauge of the pool.
        assertInvariants();
    }

    /* //////////////////////////////////////////////////////////////
                               INVARIANTS
    ////////////////////////////////////////////////////////////// */

    function invariant_custody() public view {
        for (uint256 i; i < stakedHandler.positionsLength(); ++i) {
            uint256 id = stakedHandler.positionAt(i);
            (int24 tickLower, int24 tickUpper, uint128 liquidity, address gauge) = stakedMetadex03CLAM.positionState(id);
            address holder = metadex03PositionManager.ownerOf(id);
            if (liquidity == 0) {
                assertEq(gauge, address(0));
                assertTrue(holder != address(stakedMetadex03CLAM));
                for (uint256 j; j < gauges.length; ++j) {
                    assertTrue(holder != gauges[j]);
                }
                continue;
            }
            assertEq(holder, gauge);
            (, bytes memory result) = gauge.staticcall(
                abi.encodeWithSignature("stakedContains(address,uint256)", address(stakedMetadex03CLAM), id)
            );
            assertTrue(abi.decode(result, (bool)));
            (,,,,, int24 tickLower_, int24 tickUpper_, uint128 liquidity_,,,,) = metadex03PositionManager.positions(id);
            assertEq(liquidity, liquidity_);
            assertEq(tickLower, tickLower_);
            assertEq(tickUpper, tickUpper_);
        }
        assertEq(ERC721(address(metadex03PositionManager)).balanceOf(address(stakedMetadex03CLAM)), 0);
    }

    function invariant_nothingOwedBetweenCalls() public view {
        assertEq(stakedMetadex03CLAM.claimableSurplus(), rewardToken.balanceOf(address(stakedMetadex03CLAM)));
        assertEq(stakedHandler.ghostRewardBalanceChanges(), 0);
    }

    function invariant_rewardsNotValued() public view {
        for (uint256 i; i < stakedHandler.positionsLength(); ++i) {
            uint256 id = stakedHandler.positionAt(i);
            if (!stakedHandler.isLive(id)) continue;
            bytes32 assetKey = bytes32(abi.encodePacked(uint96(id), address(stakedMetadex03CLAM)));
            (uint256[] memory amounts,) = stakedMetadex03CLAM.getUnderlyingAssetsAmounts(
                address(creditorUsd), assetKey, 1, stakedMetadex03CLAM.getUnderlyingAssets(assetKey)
            );
            assertEq(amounts[2], 0);
        }
    }

    /* //////////////////////////////////////////////////////////////
                             HELPER FUNCTIONS
    ////////////////////////////////////////////////////////////// */

    function assertInvariants() internal view override {
        super.assertInvariants();
        invariant_custody();
        invariant_nothingOwedBetweenCalls();
        invariant_rewardsNotValued();
    }

    function claimDeferredRewards(uint256 seed) internal override {
        stakedHandler.claimDeferredRewards(seed);
    }

    function deferredEmissions() internal view override returns (uint256 deferred) {
        for (uint256 i; i < gauges.length; ++i) {
            deferred += IMetadex03CLGauge(gauges[i]).deferredEmissions(address(stakedMetadex03CLAM));
        }
    }

    function getRewardBalances() internal view override returns (uint256 balances) {
        balances = super.getRewardBalances() + rewardToken.balanceOf(address(stakedHandler))
            + rewardToken.balanceOf(address(metadex03PositionManager));
        for (uint256 i; i < pools.length; ++i) {
            balances += rewardToken.balanceOf(pools[i]) + rewardToken.balanceOf(gauges[i]);
        }
    }
}

/**
 * @notice Invariant tests for contract "StakedMetadex03CLAM" on a leaf chain.
 */
contract StakedMetadex03CLAM_Leaf_Invariant_Test is StakedMetadex03CLAM_Invariant_Test {
    function setUp() public override {
        super.setUp();
        setUpOnChain(false);
    }
}

/**
 * @notice Invariant tests for contract "StakedMetadex03CLAM" on the root chain.
 */
contract StakedMetadex03CLAM_Root_Invariant_Test is StakedMetadex03CLAM_Invariant_Test {
    function setUp() public override {
        super.setUp();
        setUpOnChain(true);
    }

    function testFuzz_Success_probe_HoldOfTheRootHandler(uint256 seed) public {
        // Given: Positions that earn emissions.
        // When: A claim brings what the root handler holds to exactly the minimum it redeems.
        uint256 heldEmissions = claimUpToTheMinimum(seed);

        // Then: The root handler holds nothing, and what it held is surplus.
        assertEq(positionsHandler.getHeldEmissions(), 0);
        assertGe(assetModule.claimableSurplus(), heldEmissions);
    }
}
