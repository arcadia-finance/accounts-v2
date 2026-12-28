/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { AssetModule } from "../../../../src/asset-modules/abstracts/AbstractAM.sol";
import { ConcentratedLiquidityAM_Symbolic_Test } from "./ConcentratedLiquidityAM.symbolic.t.sol";
import {
    INonfungiblePositionManager
} from "../../../../src/asset-modules/UniswapV3/interfaces/INonfungiblePositionManager.sol";
import { IUniswapV3Pool } from "../../../../src/asset-modules/UniswapV3/interfaces/IUniswapV3Pool.sol";
import { PoolAddress } from "../../../../src/asset-modules/UniswapV3/libraries/PoolAddress.sol";
import { UniswapV3AMExtension } from "../../../utils/extensions/UniswapV3AMExtension.sol";
import { UniswapV3AMHarness } from "./UniswapV3AMHarness.sol";
import { UniswapV3PoolMock } from "./UniswapV3PoolMock.sol";

/**
 * @notice Symbolic tests for the contract "UniswapV3AM".
 */
contract UniswapV3AM_Symbolic_Test is ConcentratedLiquidityAM_Symbolic_Test {
    /* //////////////////////////////////////////////////////////////
                                CONSTANTS
    ////////////////////////////////////////////////////////////// */

    uint24 internal constant FEE = 500;

    /* //////////////////////////////////////////////////////////////
                                  SETUP
    ////////////////////////////////////////////////////////////// */

    function setUp() public override {
        super.setUp();
        pool = IUniswapV3Pool(PoolAddress.computeAddress(FACTORY, TOKEN0, TOKEN1, FEE));
        vm.etch(address(pool), address(new UniswapV3PoolMock()).code);
        vm.setArbitraryStorage(address(pool));
        assetModule = AssetModule(address(new UniswapV3AMExtension(address(this), registry, POSITION_MANAGER)));
        assetModuleWithAnswers = new UniswapV3AMHarness(address(this), registry, POSITION_MANAGER, underlyingAssets);
    }

    /* //////////////////////////////////////////////////////////////
                              HELPER FUNCTIONS
    ////////////////////////////////////////////////////////////// */

    function setPool(Position memory position) internal override {
        // Stages a position in the pool, with any stored liquidity.
        (position.token0, position.token1, position.words[2]) = (TOKEN0, TOKEN1, FEE);
        vm.store(address(assetModule), liquiditySlot(position.assetId), bytes32(position.words[10]));
    }

    function getPoolState(int24 tickLower, int24 tickUpper)
        internal
        view
        override
        returns (int24 tick, uint256[2] memory outsideLower, uint256[2] memory outsideUpper)
    {
        (, tick,,,,,) = pool.slot0();
        (,, outsideLower[0], outsideLower[1],,,,) = pool.ticks(tickLower);
        (,, outsideUpper[0], outsideUpper[1],,,,) = pool.ticks(tickUpper);
    }

    /* //////////////////////////////////////////////////////////////
                                  TESTS
    ////////////////////////////////////////////////////////////// */

    function prove_constructor_SetsTheOwnerTheRegistryThePositionManagerAndItsFactory(
        address owner,
        address registry_,
        address factory,
        bytes32 reason,
        bool reverts
    ) public {
        // Given: Any answer of the position manager for its factory.
        bytes memory call_ = abi.encodeCall(INonfungiblePositionManager.factory, ());
        if (reverts) vm.mockCallRevert(POSITION_MANAGER, call_, abi.encode(reason));
        else vm.mockCall(POSITION_MANAGER, call_, abi.encode(factory));

        // When: Deploying the asset module.
        try new UniswapV3AMExtension(owner, registry_, POSITION_MANAGER) returns (UniswapV3AMExtension assetModule_) {
            // Then: It deploys only with an answer, as an asset module of ERC721 assets.
            assertFalse(reverts);
            assertEq(assetModule_.owner(), owner);
            assertEq(assetModule_.REGISTRY(), registry_);
            assertEq(assetModule_.ASSET_TYPE(), 2);
            assertEq(assetModule_.getNonFungiblePositionManager(), POSITION_MANAGER);
            assertEq(assetModule_.getUniswapV3Factory(), factory);
        } catch {
            assertTrue(reverts);
        }
    }
}
