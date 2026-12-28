/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { AssetValueAndRiskFactors } from "../../src/libraries/AssetValuationLib.sol";
import { ERC20Mock } from "../utils/mocks/tokens/ERC20Mock.sol";
import { Fuzz_Test } from "../fuzz/Fuzz.t.sol";
import { IMetadex03V2Gauge } from "../utils/fixtures/metadex03/interfaces/IMetadex03V2Gauge.sol";
import { IMetadex03V2GaugeFactory } from "../utils/fixtures/metadex03/interfaces/IMetadex03V2GaugeFactory.sol";
import { IMetadex03V2Pool } from "../utils/fixtures/metadex03/interfaces/IMetadex03V2Pool.sol";
import { Metadex03PoolAM } from "../../src/asset-modules/Metadex03/Metadex03PoolAM.sol";
import { StakedMetadex03AM } from "../../src/asset-modules/Metadex03/StakedMetadex03AM.sol";
import { StakedMetadex03AMExtension } from "../utils/extensions/StakedMetadex03AMExtension.sol";
import { StakedMetadex03Handler } from "./handlers/StakedMetadex03Handler.sol";
import { StakedPositions_Invariant_Test } from "./StakedPositionsInvariant.t.sol";
import { StakingAM } from "../../src/asset-modules/abstracts/AbstractStakingAM.sol";

/**
 * @notice Common logic needed by the invariant tests for contract "StakedMetadex03AM" on the root and a leaf chain.
 */
abstract contract StakedMetadex03AM_Invariant_Test is StakedPositions_Invariant_Test {
    /* //////////////////////////////////////////////////////////////
                             TEST CONTRACTS
    ////////////////////////////////////////////////////////////// */

    StakedMetadex03AMExtension internal stakedMetadex03AM;
    StakedMetadex03Handler internal stakedHandler;

    IMetadex03V2Pool[] internal pools;

    /* //////////////////////////////////////////////////////////////
                                  SETUP
    ////////////////////////////////////////////////////////////// */

    function setUpOnChain(bool isRoot) internal {
        Fuzz_Test.setUp();
        deployMetadex03Periphery(isRoot);
        deployMetadex03();
        rewardToken = ERC20Mock(isRoot ? rootToken : receiptToken);
        addAssetToArcadia(address(rewardToken), int256(rates.token1ToUsd));

        vm.startPrank(users.owner);
        Metadex03PoolAM metadex03PoolAM = new Metadex03PoolAM(
            users.owner, address(registry), address(stablePoolFactory), address(volatilePoolFactory)
        );
        registry.addAssetModule(address(metadex03PoolAM));
        stakedMetadex03AM = new StakedMetadex03AMExtension(
            users.owner,
            address(registry),
            address(metadex03StableGaugeFactory),
            address(metadex03GaugeFactory),
            users.treasury
        );
        registry.addAssetModule(address(stakedMetadex03AM));
        stakedMetadex03AM.initialize();
        vm.stopPrank();

        pools = [
            createPoolMetadex03(address(mockERC20.token1), address(mockERC20.token2), false),
            createPoolMetadex03(address(mockERC20.stable1), address(mockERC20.stable2), true),
            createPoolMetadex03(address(mockERC20.token1), address(mockERC20.stable1), false)
        ];
        for (uint256 i; i < pools.length; ++i) {
            addLiquidityMetadex03(
                pools[i],
                1e6 * 10 ** ERC20Mock(pools[i].token0()).decimals(),
                1e6 * 10 ** ERC20Mock(pools[i].token1()).decimals(),
                users.liquidityProvider
            );
            vm.prank(users.owner);
            metadex03PoolAM.addAsset(address(pools[i]));
            gauges.push(address(createGaugeMetadex03(address(pools[i]))));
            addEmissionsToGauge(gauges[i], 0);
            if (i < 2) stakedMetadex03AM.addAsset(gauges[i]);
        }
        metadex03GaugeFactory.setEmergencyWithdrawEnabled(false);
        metadex03StableGaugeFactory.setEmergencyWithdrawEnabled(false);

        IMetadex03V2GaugeFactory[] memory gaugeFactories = new IMetadex03V2GaugeFactory[](2);
        (gaugeFactories[0], gaugeFactories[1]) = (metadex03GaugeFactory, metadex03StableGaugeFactory);
        deployGaugeHandler(gaugeFactories);
        stakedHandler = new StakedMetadex03Handler(
            pools,
            gauges,
            address(stakedMetadex03AM),
            gaugeHandler,
            users.owner,
            users.liquidityProvider,
            getPositionOwners(),
            getRecipients()
        );
        setStakedState(stakedHandler);
    }

    /* //////////////////////////////////////////////////////////////
                                 PROBES
    ////////////////////////////////////////////////////////////// */

    function testFuzz_Success_probe_StoredRewards(uint256 seed) public {
        // Given: Positions that earn emissions.
        seed = givenEarnings(seed, 1);

        // When: An owner adds liquidity, which stores the rewards of the position.
        while (storedRewards() == 0) {
            seed = nextSeed(seed);
            gaugeHandler.passBlocks(seed);
            stakedHandler.increaseLiquidity(seed, seed, seed);
        }
        assertInvariants();

        // And: Owners take out a part of their liquidity, and burn all positions.
        while (stakedHandler.successes(stakedHandler.decreaseLiquidity.selector) == 0) {
            seed = nextSeed(seed);
            stakedHandler.decreaseLiquidity(seed, seed, seed);
        }
        assertInvariants();
        burnAll(seed);

        // Then: No stake is left, and no reward is stored.
        assertEq(stakedMetadex03AM.totalStaked(address(pools[0])), 0);
        assertEq(storedRewards(), 0);
        assertInvariants();
    }

    function testFuzz_Success_probe_PenaltyWindow(uint256 seed) public {
        // Given: Positions that earn emissions while the window of a penalty is open.
        seed = givenEarnings(seed, 1);
        bytes4 selector = stakedHandler.claimReward.selector;
        while (stakedHandler.revertsByReason(selector, StakedMetadex03AM.PenaltyWindowOpen.selector) == 0) {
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
        assertInvariants();

        // And: The window passes.
        uint256 claims = stakedHandler.ghostClaims();
        while (gaugeHandler.minStakeBlocksOf(gauges[0]) == 0 || stakedHandler.ghostClaims() == claims) {
            seed = nextSeed(seed);
            gaugeHandler.setPenalty(0, seed, nextSeed(seed));
            stakedHandler.mint(0, seed, nextSeed(seed));
            claims = stakedHandler.ghostClaims();
            gaugeHandler.passBlocks(seed);
            stakedHandler.claimReward(seed, seed);
        }

        // Then: The owner claims with the penalty still set.
        assertGt(stakedHandler.ghostClaims(), claims);
        assertInvariants();
    }

    function testFuzz_Success_probe_StakeOfOthers(uint256 seed) public {
        // Given: Positions that earn emissions, with stake that someone sent to their staker.
        seed = givenEarnings(seed, 1);
        while (stakedHandler.successes(stakedHandler.depositFor.selector) == 0) {
            seed = nextSeed(seed);
            stakedHandler.depositFor(seed, 0, seed);
        }
        gaugeHandler.passBlocks(seed);
        assertInvariants();

        // When: Every owner burns.
        burnAll(seed);

        // Then: The owners have what they earned.
        assertInvariants();
    }

    function testFuzz_Success_probe_GaugeAddedLater(uint256 seed) public {
        // Given: A pool whose gauge is not added to the asset module.
        bytes4 selector = stakedHandler.mint.selector;
        while (stakedHandler.revertsByReason(selector, StakingAM.AssetNotAllowed.selector) == 0) {
            seed = nextSeed(seed);
            stakedHandler.mint(2, seed, seed);
        }

        // When: Someone adds the gauge, and an owner stakes liquidity of the pool.
        stakedHandler.addAsset(2, seed);
        while (stakedMetadex03AM.totalStaked(address(pools[2])) == 0) {
            seed = nextSeed(seed);
            stakedHandler.mint(2, seed, seed);
        }

        // Then: The liquidity is staked in the gauge of the pool.
        assertEq(stakedMetadex03AM.assetToGauge(address(pools[2])), gauges[2]);
        assertInvariants();
    }

    /* //////////////////////////////////////////////////////////////
                               INVARIANTS
    ////////////////////////////////////////////////////////////// */

    function invariant_stakeAddsUp() public view {
        uint256[] memory amountsStaked = new uint256[](pools.length);
        for (uint256 id = 1; id <= stakedHandler.positionsLength(); ++id) {
            (address pool, uint128 amountStaked,,) = stakedMetadex03AM.positionState(id);
            if (amountStaked == 0) {
                assertEq(pool, address(0));
                continue;
            }
            for (uint256 i; i < pools.length; ++i) {
                if (address(pools[i]) != pool) continue;
                amountsStaked[i] += amountStaked;
                assertGe(IMetadex03V2Gauge(gauges[i]).balanceOf(stakedMetadex03AM.getStaker(id)), amountStaked);
            }
        }
        for (uint256 i; i < pools.length; ++i) {
            assertEq(stakedMetadex03AM.totalStaked(address(pools[i])), amountsStaked[i]);
        }
    }

    function invariant_rewardBalanceAddsUp() public view {
        uint256 lastRewardBalance = stakedMetadex03AM.getLastRewardBalance();
        assertGe(rewardToken.balanceOf(address(stakedMetadex03AM)), lastRewardBalance);
        assertEq(lastRewardBalance, stakedMetadex03AM.bookedSurplus() + storedRewards());
    }

    function invariant_rewardsNotValued() public view {
        for (uint256 id = 1; id <= stakedHandler.positionsLength(); ++id) {
            bytes32 assetKey = stakedMetadex03AM.getKeyFromAsset(address(stakedMetadex03AM), id);
            (uint256[] memory amounts, AssetValueAndRiskFactors[] memory ratesToUsd) =
                stakedMetadex03AM.getUnderlyingAssetsAmounts(address(creditorUsd), assetKey, 1, new bytes32[](0));
            (, uint128 amountStaked,,) = stakedMetadex03AM.positionState(id);
            assertEq(amounts[0], amountStaked);
            assertEq(amounts[1], 0);
            assertEq(ratesToUsd.length, 0);
        }
    }

    function invariant_noPenaltyOnAClaim() public view {
        assertEq(stakedHandler.ghostClaimsInPenaltyWindow(), 0);
    }

    /* //////////////////////////////////////////////////////////////
                             HELPER FUNCTIONS
    ////////////////////////////////////////////////////////////// */

    function assertInvariants() internal view override {
        super.assertInvariants();
        invariant_stakeAddsUp();
        invariant_rewardBalanceAddsUp();
        invariant_rewardsNotValued();
        invariant_noPenaltyOnAClaim();
    }

    function claimDeferredRewards(uint256 seed) internal override {
        stakedHandler.claimDeferredRewards(seed, 0);
    }

    function deferredEmissions() internal view override returns (uint256 deferred) {
        for (uint256 id = 1; id <= stakedHandler.positionsLength(); ++id) {
            deferred += IMetadex03V2Gauge(gauges[0]).deferredEmissions(stakedMetadex03AM.getStaker(id));
        }
    }
}

/**
 * @notice Invariant tests for contract "StakedMetadex03AM" on a leaf chain.
 */
contract StakedMetadex03AM_Leaf_Invariant_Test is StakedMetadex03AM_Invariant_Test {
    function setUp() public override(Fuzz_Test) {
        setUpOnChain(false);
    }
}

/**
 * @notice Invariant tests for contract "StakedMetadex03AM" on the root chain.
 */
contract StakedMetadex03AM_Root_Invariant_Test is StakedMetadex03AM_Invariant_Test {
    function setUp() public override(Fuzz_Test) {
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
