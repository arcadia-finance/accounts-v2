/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { BaseHandler } from "./handlers/BaseHandler.sol";
import { BaseInvariant_Test } from "./BaseInvariant.t.sol";
import { ERC20Mock } from "../utils/mocks/tokens/ERC20Mock.sol";
import { Fuzz_Test } from "../fuzz/Fuzz.t.sol";
import { IMetadex03V2Pool } from "../utils/fixtures/metadex03/interfaces/IMetadex03V2Pool.sol";
import { Metadex03Fixture } from "../utils/fixtures/metadex03/Metadex03Fixture.f.sol";
import { Metadex03PoolAM } from "../../src/asset-modules/Metadex03/Metadex03PoolAM.sol";
import { Metadex03PoolHandler } from "./handlers/Metadex03PoolHandler.sol";
import { WrappedAerodromeAM } from "../../src/asset-modules/Aerodrome-Finance/WrappedAerodromeAM.sol";
import { WrappedMetadex03AMExtension } from "../utils/extensions/WrappedMetadex03AMExtension.sol";
import { WrappedMetadex03Handler } from "./handlers/WrappedMetadex03Handler.sol";

/**
 * @notice Invariant tests for contract "WrappedMetadex03AM".
 */
contract WrappedMetadex03AM_Invariant_Test is BaseInvariant_Test, Metadex03Fixture {
    /* //////////////////////////////////////////////////////////////
                             TEST CONTRACTS
    ////////////////////////////////////////////////////////////// */

    Metadex03PoolHandler internal poolHandler;
    WrappedMetadex03AMExtension internal wrappedMetadex03AM;
    WrappedMetadex03Handler internal wrappedHandler;

    ERC20Mock[] internal tokens;
    IMetadex03V2Pool[] internal pools;

    /* //////////////////////////////////////////////////////////////
                                  SETUP
    ////////////////////////////////////////////////////////////// */

    function setUp() public override(Fuzz_Test) {
        Fuzz_Test.setUp();
        deployMetadex03Periphery();
        deployMetadex03();

        vm.startPrank(users.owner);
        Metadex03PoolAM metadex03PoolAM = new Metadex03PoolAM(
            users.owner, address(registry), address(stablePoolFactory), address(volatilePoolFactory)
        );
        registry.addAssetModule(address(metadex03PoolAM));
        wrappedMetadex03AM = new WrappedMetadex03AMExtension(users.owner, address(registry));
        registry.addAssetModule(address(wrappedMetadex03AM));
        wrappedMetadex03AM.initialize();
        vm.stopPrank();

        tokens = [mockERC20.token1, mockERC20.token2, mockERC20.stable1, mockERC20.stable2];
        pools = [
            createPoolMetadex03(address(mockERC20.token1), address(mockERC20.token2), false),
            createPoolMetadex03(address(mockERC20.token1), address(mockERC20.stable1), false),
            createPoolMetadex03(address(mockERC20.stable1), address(mockERC20.stable2), true),
            createPoolMetadex03(address(mockERC20.token2), address(mockERC20.stable2), false)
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
            if (i < 3) wrappedMetadex03AM.addAsset(address(pools[i]));
        }
        wrappedMetadex03AM.setPoolState(
            address(pools[1]),
            WrappedAerodromeAM.PoolState({
                fee0PerLiquidity: type(uint128).max, fee1PerLiquidity: type(uint128).max, totalWrapped: 0
            })
        );

        address[] memory positionOwners = new address[](3);
        (positionOwners[0], positionOwners[1], positionOwners[2]) =
        (users.accountOwner, users.swapper, users.unprivilegedAddress);
        poolHandler = new Metadex03PoolHandler(pools, address(wrappedMetadex03AM), users.liquidityProvider);
        wrappedHandler = new WrappedMetadex03Handler(pools, wrappedMetadex03AM, users.owner, positionOwners);
        handlers = [BaseHandler(wrappedHandler), BaseHandler(poolHandler)];
        targetHandlers();
    }

    /* //////////////////////////////////////////////////////////////
                                 PROBES
    ////////////////////////////////////////////////////////////// */

    function testFuzz_Success_probe_FeesOfPoolsThatShareAToken(uint256 seed) public {
        // Given: Several positions in two pools with the same token.
        while (positionsIn(pools[0]) < 2 || positionsIn(pools[1]) < 2) {
            seed = nextSeed(seed);
            wrappedHandler.mint(seed % 2, seed >> 1, seed);
        }

        // When: Both pools earn fees in both tokens.
        for (uint256 i; i < 2; ++i) {
            (uint256 fee0, uint256 fee1) = pools[i].pendingFees(address(wrappedMetadex03AM));
            while (fee0 == 0 || fee1 == 0) {
                seed = nextSeed(seed);
                poolHandler.swap(i, seed, seed % 2 == 0);
                (fee0, fee1) = pools[i].pendingFees(address(wrappedMetadex03AM));
            }
        }
        assertInvariants();

        // And: A position keeps the fees it earned while its liquidity increases.
        bool hasFees;
        while (!hasFees) {
            seed = nextSeed(seed);
            wrappedHandler.increaseLiquidity(seed, seed, seed);
            for (uint256 id = 1; id <= wrappedHandler.positionsLength(); ++id) {
                (,, uint128 fee0, uint128 fee1,,) = wrappedMetadex03AM.positionState(id);
                if (fee0 > 0 || fee1 > 0) hasFees = true;
            }
        }
        assertInvariants();

        // And: The owners claim their fees and take their liquidity out.
        while (wrappedHandler.successes(wrappedHandler.claimFees.selector) == 0) {
            seed = nextSeed(seed);
            wrappedHandler.claimFees(seed, seed);
        }
        while (wrappedHandler.successes(wrappedHandler.decreaseLiquidity.selector) == 0) {
            seed = nextSeed(seed);
            wrappedHandler.decreaseLiquidity(seed, seed, seed);
        }
        while (positionsIn(pools[0]) > 0 || positionsIn(pools[1]) > 0) {
            seed = nextSeed(seed);
            wrappedHandler.burn(seed, seed);
        }

        // Then: Nothing is wrapped, and every claim paid what the view gave.
        assertEq(wrappedMetadex03AM.totalWrapped(address(pools[0])), 0);
        assertEq(wrappedMetadex03AM.totalWrapped(address(pools[1])), 0);
        assertGt(wrappedHandler.ghostClaims(), 0);
        assertInvariants();
    }

    function testFuzz_Success_probe_CountersPastTheMaximum(uint256 seed) public {
        // Given: A position in a pool whose counters are at their maximum.
        while (positionsIn(pools[1]) == 0) {
            seed = nextSeed(seed);
            wrappedHandler.mint(1, seed, seed);
        }

        // When: The pool earns fees and the position claims them.
        (uint128 fee0PerLiquidity, uint128 fee1PerLiquidity,) = wrappedMetadex03AM.poolState(address(pools[1]));
        while (fee0PerLiquidity == type(uint128).max || fee1PerLiquidity == type(uint128).max) {
            seed = nextSeed(seed);
            poolHandler.swap(1, seed, seed % 2 == 0);
            assertInvariants();
            wrappedHandler.claimFees(seed, seed);
            (fee0PerLiquidity, fee1PerLiquidity,) = wrappedMetadex03AM.poolState(address(pools[1]));
        }

        // Then: The counters started again from zero.
        assertLt(fee0PerLiquidity, type(uint128).max);
        assertLt(fee1PerLiquidity, type(uint128).max);
        assertInvariants();
    }

    function testFuzz_Success_probe_FeesPerLiquidityPastTheMaximum(uint256 seed) public {
        // Given: Two positions of one wei of liquidity, next to donated liquidity.
        while (positionsIn(pools[0]) < 2) {
            seed = nextSeed(seed);
            wrappedHandler.mint(0, seed, 1);
        }
        while (poolHandler.successes(poolHandler.donateLiquidity.selector) == 0) {
            seed = nextSeed(seed);
            poolHandler.donateLiquidity(0, seed);
        }

        // When: A position claims fees that do not fit a counter per unit of liquidity.
        while (wrappedHandler.ghostClaimsPastTheCounters() == 0) {
            seed = nextSeed(seed);
            poolHandler.swap(0, seed, seed % 2 == 0);
            wrappedHandler.claimFees(seed, seed);
        }

        // Then: It is paid at most its share.
        assertInvariants();
    }

    function testFuzz_Success_probe_DonatedLiquidity(uint256 seed) public {
        // Given: A position next to liquidity that someone sent to the asset module.
        while (positionsIn(pools[0]) == 0) {
            seed = nextSeed(seed);
            wrappedHandler.mint(0, seed, seed);
        }
        while (pools[0].balanceOf(address(wrappedMetadex03AM)) == wrappedMetadex03AM.totalWrapped(address(pools[0]))) {
            seed = nextSeed(seed);
            poolHandler.donateLiquidity(0, seed);
        }

        // When: The pool earns fees and the position claims them.
        while (wrappedHandler.ghostClaimsWithDonatedLiquidity() == 0) {
            seed = nextSeed(seed);
            poolHandler.swap(0, seed, seed % 2 == 0);
            poolHandler.donateToken(0, seed, seed % 2 == 0);
            assertInvariants();
            wrappedHandler.claimFees(seed, seed);
        }
        assertInvariants();

        // And: The owner of the asset module takes the donation.
        while (wrappedHandler.successes(wrappedHandler.skim.selector) == 0) {
            seed = nextSeed(seed);
            wrappedHandler.skim(0, seed);
        }

        // Then: The asset module holds the wrapped liquidity only.
        assertEq(pools[0].balanceOf(address(wrappedMetadex03AM)), wrappedMetadex03AM.totalWrapped(address(pools[0])));
        assertInvariants();
    }

    function testFuzz_Success_probe_PoolAddedLater(uint256 seed) public {
        // Given: A pool that is not added to the asset module.
        bytes4 selector = wrappedHandler.mint.selector;
        while (wrappedHandler.revertsByReason(selector, WrappedAerodromeAM.PoolNotAllowed.selector) == 0) {
            seed = nextSeed(seed);
            wrappedHandler.mint(3, seed, seed);
        }

        // When: Someone adds the pool, and an owner wraps its liquidity.
        while (positionsIn(pools[3]) == 0) {
            seed = nextSeed(seed);
            wrappedHandler.addAsset(3, seed);
            wrappedHandler.mint(3, seed, seed);
        }

        // Then: The liquidity is wrapped.
        assertGt(wrappedMetadex03AM.totalWrapped(address(pools[3])), 0);
        assertInvariants();
    }

    /* //////////////////////////////////////////////////////////////
                               INVARIANTS
    ////////////////////////////////////////////////////////////// */

    function invariant_stakeAddsUp() public view {
        uint256[] memory amountsWrapped = new uint256[](pools.length);
        for (uint256 id = 1; id <= wrappedHandler.positionsLength(); ++id) {
            (,,,, uint128 amountWrapped, address pool) = wrappedMetadex03AM.positionState(id);
            if (amountWrapped == 0) {
                assertEq(pool, address(0));
                continue;
            }
            for (uint256 i; i < pools.length; ++i) {
                if (address(pools[i]) == pool) amountsWrapped[i] += amountWrapped;
            }
        }
        for (uint256 i; i < pools.length; ++i) {
            assertEq(wrappedMetadex03AM.totalWrapped(address(pools[i])), amountsWrapped[i]);
            assertGe(pools[i].balanceOf(address(wrappedMetadex03AM)), amountsWrapped[i]);
        }
    }

    function invariant_feesAreCovered() public view {
        for (uint256 i; i < tokens.length; ++i) {
            address token = address(tokens[i]);
            uint256 available = tokens[i].balanceOf(address(wrappedMetadex03AM));
            for (uint256 j; j < pools.length; ++j) {
                (uint256 fee0, uint256 fee1) = pools[j].pendingFees(address(wrappedMetadex03AM));
                if (pools[j].token0() == token) available += fee0;
                if (pools[j].token1() == token) available += fee1;
            }
            uint256 owed;
            for (uint256 id = 1; id <= wrappedHandler.positionsLength(); ++id) {
                (,,,,, address pool) = wrappedMetadex03AM.positionState(id);
                (uint256 fee0, uint256 fee1) = wrappedMetadex03AM.feesOf(id);
                if (wrappedMetadex03AM.token0(pool) == token) owed += fee0;
                if (wrappedMetadex03AM.token1(pool) == token) owed += fee1;
            }
            assertGe(available, owed);
        }
    }

    function invariant_viewEqualsClaim() public view {
        assertEq(wrappedHandler.ghostClaimsUnequalToView(), 0);
    }

    function invariant_noFeesFromBefore() public view {
        assertEq(wrappedHandler.ghostFeesFromBefore(), 0);
    }

    /* //////////////////////////////////////////////////////////////
                             HELPER FUNCTIONS
    ////////////////////////////////////////////////////////////// */

    function assertInvariants() internal view {
        invariant_stakeAddsUp();
        invariant_feesAreCovered();
        invariant_viewEqualsClaim();
        invariant_noFeesFromBefore();
        invariant_revertsOnlyForExpectedReasons();
    }

    function positionsIn(IMetadex03V2Pool pool_) internal view returns (uint256 positions) {
        for (uint256 id = 1; id <= wrappedHandler.positionsLength(); ++id) {
            (,,,,, address pool) = wrappedMetadex03AM.positionState(id);
            if (pool == address(pool_)) positions++;
        }
    }
}
