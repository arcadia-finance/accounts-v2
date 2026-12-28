/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { Test } from "../../../../lib/forge-std/src/Test.sol";

import { ERC20 } from "../../../../lib/solmate/src/tokens/ERC20.sol";
import { ERC20Mock } from "../../mocks/tokens/ERC20Mock.sol";
import { FactoryRegistryMock } from "../../mocks/Aerodrome/FactoryRegistryMock.sol";
import { Gauge } from "../../mocks/Aerodrome/AeroGaugeMock.sol";
import { Pool } from "../../mocks/Aerodrome/AeroPoolMock.sol";
import { PoolFactory } from "../../mocks/Aerodrome/AeroPoolFactoryMock.sol";
import { VoterMock } from "../../mocks/Aerodrome/VoterMock.sol";

contract AerodromeFixture is Test {
    /*//////////////////////////////////////////////////////////////////////////
                                   CONSTANTS
    //////////////////////////////////////////////////////////////////////////*/

    address internal constant AERO = 0x940181a94A35A4569E4529A3CDfB74e38FD98631;
    uint256 internal constant MINIMUM_K = 10 ** 10;
    uint256 internal constant MINIMUM_LIQUIDITY = 10 ** 3;

    /*//////////////////////////////////////////////////////////////////////////
                                   CONTRACTS
    //////////////////////////////////////////////////////////////////////////*/

    FactoryRegistryMock internal factoryRegistry;
    PoolFactory internal aeroPoolFactory;
    VoterMock internal voter;

    /*//////////////////////////////////////////////////////////////////////////
                                  SET-UP FUNCTION
    //////////////////////////////////////////////////////////////////////////*/

    function deployAerodromePeriphery() internal {
        // Deploy Aerodrome Mocks.
        factoryRegistry = new FactoryRegistryMock();
        voter = new VoterMock(address(factoryRegistry));

        // Create Aero.
        ERC20Mock rewardToken = new ERC20Mock("Aerodrome", "AERO", 18);
        vm.etch(AERO, address(rewardToken).code);
    }

    function deployAerodrome() internal {
        Pool implementation = new Pool();
        aeroPoolFactory = new PoolFactory(address(implementation));
    }

    /*//////////////////////////////////////////////////////////////////////////
                                HELPER FUNCTIONS
    //////////////////////////////////////////////////////////////////////////*/

    function createPoolAerodrome(address token0, address token1, bool stable) internal returns (Pool pool) {
        // forge-lint: disable-next-item(reentrancy-no-eth)
        pool = Pool(aeroPoolFactory.createPool(token0, token1, stable));
    }

    function addLiquidityAerodrome(Pool pool, uint256 amount0, uint256 amount1, address liquidityProvider)
        internal
        returns (uint256 liquidity)
    {
        (address token0, address token1) = pool.tokens();
        deal(token0, address(pool), ERC20(token0).balanceOf(address(pool)) + amount0);
        deal(token1, address(pool), ERC20(token1).balanceOf(address(pool)) + amount1);
        liquidity = pool.mint(liquidityProvider);
    }

    function createGaugeAerodrome(Pool pool, address rewardToken) internal returns (Gauge gauge) {
        gauge = new Gauge(msg.sender, address(pool), msg.sender, rewardToken, address(voter), false);

        voter.setGauge(address(pool), address(gauge));
        voter.setAlive(address(gauge), true);
    }

    function addEmissionsToGauge(Gauge gauge, uint256 emissions) internal {
        deal(AERO, address(voter), emissions);
        vm.startPrank(address(voter));
        ERC20(AERO).approve(address(gauge), emissions);
        gauge.notifyRewardAmount(emissions);
        vm.stopPrank();
    }
}
