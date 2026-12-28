/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { AssetModule } from "../../../../src/asset-modules/abstracts/AbstractAM.sol";
import { CLPoolMock } from "./CLPoolMock.sol";
import { ConcentratedLiquidityAM_Symbolic_Test } from "../UniswapV3AM/ConcentratedLiquidityAM.symbolic.t.sol";
import { ICLFactory } from "../../../../src/asset-modules/Slipstream/interfaces/ICLFactory.sol";
import { ICLPool } from "../../../../src/asset-modules/Slipstream/interfaces/ICLPool.sol";
import {
    INonfungiblePositionManager
} from "../../../../src/asset-modules/UniswapV3/interfaces/INonfungiblePositionManager.sol";
import { IUniswapV3Pool } from "../../../../src/asset-modules/UniswapV3/interfaces/IUniswapV3Pool.sol";
import { Metadex03CLAMExtension } from "../../../utils/extensions/Metadex03CLAMExtension.sol";
import { Metadex03CLAMHarness } from "./Metadex03CLAMHarness.sol";
import { PoolAddress } from "../../../../src/asset-modules/Slipstream/libraries/PoolAddress.sol";

/**
 * @notice Symbolic tests for the contract "Metadex03CLAM".
 */
contract Metadex03CLAM_Symbolic_Test is ConcentratedLiquidityAM_Symbolic_Test {
    /* //////////////////////////////////////////////////////////////
                                CONSTANTS
    ////////////////////////////////////////////////////////////// */

    int24 internal constant TICK_SPACING = 100;

    /* //////////////////////////////////////////////////////////////
                                  SETUP
    ////////////////////////////////////////////////////////////// */

    function setUp() public override {
        super.setUp();
        vm.mockCall(FACTORY, abi.encodeCall(ICLFactory.poolImplementation, ()), abi.encode(address(0x7003)));
        pool = IUniswapV3Pool(PoolAddress.computeAddress(FACTORY, TOKEN0, TOKEN1, TICK_SPACING));
        vm.etch(address(pool), address(new CLPoolMock()).code);
        vm.setArbitraryStorage(address(pool));
        assetModule = AssetModule(address(new Metadex03CLAMExtension(address(this), registry, POSITION_MANAGER)));
        assetModuleWithAnswers = new Metadex03CLAMHarness(address(this), registry, POSITION_MANAGER, underlyingAssets);
    }

    /* //////////////////////////////////////////////////////////////
                              HELPER FUNCTIONS
    ////////////////////////////////////////////////////////////// */

    function getPositionAnswer(Position memory position) internal pure override returns (bytes memory answer) {
        answer = super.getPositionAnswer(position);
        uint256 tickSpacing = uint256(int256(int24(uint24(position.words[2]))));
        assembly ("memory-safe") {
            mstore(add(answer, 160), tickSpacing)
        }
    }

    function setPool(Position memory position) internal override {
        // Stages a position in the pool, with any stored liquidity.
        (position.token0, position.token1, position.words[2]) = (TOKEN0, TOKEN1, uint24(TICK_SPACING));
        vm.store(address(assetModule), liquiditySlot(position.assetId), bytes32(position.words[10]));
    }

    function getPoolState(int24 tickLower, int24 tickUpper)
        internal
        view
        override
        returns (int24 tick, uint256[2] memory outsideLower, uint256[2] memory outsideUpper)
    {
        ICLPool clPool = ICLPool(address(pool));
        (, tick,,,,) = clPool.slot0();
        (,,, outsideLower[0], outsideLower[1],,,,,) = clPool.ticks(tickLower);
        (,,, outsideUpper[0], outsideUpper[1],,,,,) = clPool.ticks(tickUpper);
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
        try new Metadex03CLAMExtension(owner, registry_, POSITION_MANAGER) returns (
            Metadex03CLAMExtension assetModule_
        ) {
            // Then: It deploys only with an answer, as an asset module of ERC721 assets.
            assertFalse(reverts);
            assertEq(assetModule_.owner(), owner);
            assertEq(assetModule_.REGISTRY(), registry_);
            assertEq(assetModule_.ASSET_TYPE(), 2);
            assertEq(assetModule_.getNonfungiblePositionManager(), POSITION_MANAGER);
            assertEq(assetModule_.getCLFactory(), factory);
        } catch {
            assertTrue(reverts);
        }
    }
}
