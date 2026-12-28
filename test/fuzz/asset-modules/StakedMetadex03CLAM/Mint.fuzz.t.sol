/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { BadERC721TokenReceiver } from "../../../utils/mocks/BadERC721TokenReceiver.sol";
import { ERC20 } from "../../../../lib/solmate/src/tokens/ERC20.sol";
import { ERC20Mock } from "../../../utils/mocks/tokens/ERC20Mock.sol";
import { FixedPoint128 } from "../../../../src/asset-modules/UniswapV3/libraries/FixedPoint128.sol";
import { FullMath } from "../../../../src/asset-modules/UniswapV3/libraries/FullMath.sol";
import {
    INonfungiblePositionManagerExtension
} from "../../../utils/fixtures/slipstream/extensions/interfaces/INonfungiblePositionManagerExtension.sol";
import { ReenteringERC721TokenReceiver } from "../../../utils/mocks/ReenteringERC721TokenReceiver.sol";
import { StakedMetadex03CLAM_Fuzz_Test } from "./_StakedMetadex03CLAM.fuzz.t.sol";
import { StakedSlipstreamAM } from "../../../../src/asset-modules/Slipstream/StakedSlipstreamAM.sol";
import { TickMath } from "../../../../src/asset-modules/UniswapV3/libraries/TickMath.sol";

/**
 * @notice Fuzz tests for the function "mint" of contract "StakedMetadex03CLAM".
 */
// forge-lint: disable-next-item(unsafe-typecast)
contract Mint_StakedMetadex03CLAM_Fuzz_Test is StakedMetadex03CLAM_Fuzz_Test {
    /* ///////////////////////////////////////////////////////////////
                              SETUP
    /////////////////////////////////////////////////////////////// */

    function setUp() public virtual override {
        StakedMetadex03CLAM_Fuzz_Test.setUp();

        deployStakedMetadex03CLAM();
    }

    /* ///////////////////////////////////////////////////////////////
                              TESTS
    /////////////////////////////////////////////////////////////// */

    function testFuzz_Revert_mint_Reentered(
        StakedSlipstreamAM.PositionState memory position,
        int24 tick,
        uint256 positionId,
        address gauge_,
        uint256 index
    ) public {
        // Given: A gauge on a pool.
        tick = int24(bound(tick, TickMath.MIN_TICK, TickMath.MAX_TICK - 1));
        deployAndAddGauge(tick);

        // And: A valid position of a contract.
        ReenteringERC721TokenReceiver owner_ = new ReenteringERC721TokenReceiver();
        position = givenValidPosition(position);
        uint256 assetId = addLiquidityAs(position, address(owner_));

        // And: The contract calls a guarded function when it receives the staked position.
        bytes[] memory calls = new bytes[](6);
        calls[0] = abi.encodeWithSignature("mint(uint256)", positionId);
        calls[1] = abi.encodeCall(stakedMetadex03CLAM.burn, (positionId));
        calls[2] = abi.encodeWithSignature("claimReward(uint256)", positionId);
        calls[3] = abi.encodeCall(stakedMetadex03CLAM.emergencyBurn, (positionId));
        calls[4] = abi.encodeCall(stakedMetadex03CLAM.claimDeferredRewards, (gauge_));
        calls[5] = abi.encodeCall(stakedMetadex03CLAM.claimSurplus, ());
        owner_.setData(calls[bound(index, 0, calls.length - 1)]);

        // When: The contract mints the position.
        // Then: It reverts.
        vm.startPrank(address(owner_));
        metadex03PositionManager.approve(address(stakedMetadex03CLAM), assetId);
        vm.expectRevert("REENTRANCY");
        stakedMetadex03CLAM.mint(assetId);
        vm.stopPrank();
    }

    function testFuzz_Revert_mint_InvalidId(uint256 assetId, address sender) public {
        // Given: The asset id does not fit the uint96 the asset key packs it into.
        assetId = bound(assetId, uint256(type(uint96).max) + 1, type(uint256).max);

        // When: The sender mints the position.
        // Then: It reverts.
        vm.prank(sender);
        vm.expectRevert(StakedSlipstreamAM.InvalidId.selector);
        stakedMetadex03CLAM.mint(assetId);
    }

    function testFuzz_Revert_mint_TransferFromFailed(uint96 assetId, address sender) public {
        // Given: The asset id is not minted by the Position Manager.

        // When: The sender mints the position.
        // Then: It reverts.
        vm.prank(sender);
        vm.expectRevert("ERC721: operator query for nonexistent token");
        stakedMetadex03CLAM.mint(assetId);
    }

    function testFuzz_Revert_mint_ZeroLiquidity(StakedSlipstreamAM.PositionState memory position, int24 tick) public {
        // Given: A gauge on a pool.
        tick = int24(bound(tick, TickMath.MIN_TICK, TickMath.MAX_TICK - 1));
        deployAndAddGauge(tick);

        // And: A valid position of the liquidity provider.
        position = givenValidPosition(position);
        uint256 assetId = addLiquidity(position);

        // And: All liquidity is removed from the position.
        (,,,,,,, uint128 liquidity,,,,) = metadex03PositionManager.positions(assetId);
        vm.prank(users.liquidityProvider);
        metadex03PositionManager.decreaseLiquidity(
            INonfungiblePositionManagerExtension.DecreaseLiquidityParams({
                tokenId: assetId, liquidity: liquidity, amount0Min: 0, amount1Min: 0, deadline: type(uint256).max
            })
        );

        // And: The Asset Module is approved to transfer the position.
        vm.prank(users.liquidityProvider);
        metadex03PositionManager.approve(address(stakedMetadex03CLAM), assetId);

        // When: The liquidity provider mints the position.
        // Then: It reverts.
        vm.prank(users.liquidityProvider);
        vm.expectRevert(StakedSlipstreamAM.ZeroLiquidity.selector);
        stakedMetadex03CLAM.mint(assetId);
    }

    function testFuzz_Revert_mint_NoGaugeSet(StakedSlipstreamAM.PositionState memory position, int24 tick) public {
        // Given: A gauge on a pool.
        tick = int24(bound(tick, TickMath.MIN_TICK, TickMath.MAX_TICK - 1));
        deployAndAddGauge(tick);

        // And: A valid position of the liquidity provider.
        position = givenValidPosition(position);
        uint256 assetId = addLiquidity(position);

        // And: The pool has no gauge in the Asset Module.
        stakedMetadex03CLAM.setPoolToGauge(address(pool), address(0));

        // And: The Asset Module is approved to transfer the position.
        vm.prank(users.liquidityProvider);
        metadex03PositionManager.approve(address(stakedMetadex03CLAM), assetId);

        // When: The liquidity provider mints the position.
        // Then: It reverts.
        vm.prank(users.liquidityProvider);
        vm.expectRevert(StakedSlipstreamAM.GaugeNotValid.selector);
        stakedMetadex03CLAM.mint(assetId);
    }

    function testFuzz_Revert_mint_GaugeTapeGasLimit(
        StakedSlipstreamAM.PositionState memory position,
        uint256 emissions,
        int24 tick,
        address gaugeTape
    ) public {
        // Given: A staked position with earned emissions.
        emissions = bound(emissions, 2, MAX_BASE_RATE);
        position = _givenPositionStakedTwice(position);
        _initStakedPositionWithEarned(position, emissions, tick);

        // And: A second position of the liquidity provider, approved to the Asset Module.
        uint256 assetId = addLiquidity(position);
        vm.prank(users.liquidityProvider);
        metadex03PositionManager.approve(address(stakedMetadex03CLAM), assetId);

        // And: A gauge tape whose gas limit exceeds the gas left in the call.
        vm.assume(gaugeTape != address(0));
        metadex03CLGaugeFactory.setClGaugeTape(gaugeTape, type(uint32).max);

        // When: The liquidity provider mints the position.
        // Then: It reverts.
        vm.prank(users.liquidityProvider);
        vm.expectRevert(bytes("GL"));
        stakedMetadex03CLAM.mint{ gas: 10_000_000 }(assetId);
    }

    function testFuzz_Revert_mint_RecipientRefusesERC721(StakedSlipstreamAM.PositionState memory position, int24 tick)
        public
    {
        // Given: A gauge on a pool.
        tick = int24(bound(tick, TickMath.MIN_TICK, TickMath.MAX_TICK - 1));
        deployAndAddGauge(tick);

        // And: A valid position of a contract that refuses ERC721 tokens.
        address owner_ = address(new BadERC721TokenReceiver());
        position = givenValidPosition(position);
        uint256 assetId = addLiquidityAs(position, owner_);

        // When: The contract mints the position.
        // Then: It reverts.
        vm.startPrank(owner_);
        metadex03PositionManager.approve(address(stakedMetadex03CLAM), assetId);
        vm.expectRevert("UNSAFE_RECIPIENT");
        stakedMetadex03CLAM.mint(assetId);
        vm.stopPrank();
    }

    function testFuzz_Success_mint_Leaf(StakedSlipstreamAM.PositionState memory position, int24 tick) public {
        // Given: A gauge on a pool.
        tick = int24(bound(tick, TickMath.MIN_TICK, TickMath.MAX_TICK - 1));
        deployAndAddGauge(tick);

        // And: A valid position of the liquidity provider.
        position = givenValidPosition(position);
        uint256 assetId = addLiquidity(position);

        // And: The Asset Module is approved to transfer the position.
        vm.prank(users.liquidityProvider);
        metadex03PositionManager.approve(address(stakedMetadex03CLAM), assetId);

        // When: The liquidity provider mints the position.
        // Then: No pool token is transferred, the position has no fees.
        vm.expectCall(address(token0), abi.encodeWithSelector(ERC20.transfer.selector), 0);
        vm.expectCall(address(token1), abi.encodeWithSelector(ERC20.transfer.selector), 0);
        vm.prank(users.liquidityProvider);
        stakedMetadex03CLAM.mint(assetId);

        // And: The position is minted to the liquidity provider.
        assertEq(stakedMetadex03CLAM.ownerOf(assetId), users.liquidityProvider);

        // And: The position state is stored.
        (int24 tickLower, int24 tickUpper, uint128 liquidity, address gauge_) =
            stakedMetadex03CLAM.positionState(assetId);
        assertEq(tickLower, position.tickLower);
        assertEq(tickUpper, position.tickUpper);
        assertEq(liquidity, getActualLiquidity(position));
        assertEq(gauge_, address(gauge));

        // And: Both pool tokens and the ReceiptToken are the underlying assets.
        bytes32 assetKey = bytes32(abi.encodePacked(uint96(assetId), address(stakedMetadex03CLAM)));
        bytes32[] memory underlyingAssetKeys = stakedMetadex03CLAM.getUnderlyingAssets(assetKey);
        assertEq(underlyingAssetKeys[0], bytes32(abi.encodePacked(uint96(0), address(token0))));
        assertEq(underlyingAssetKeys[1], bytes32(abi.encodePacked(uint96(0), address(token1))));
        assertEq(underlyingAssetKeys[2], bytes32(abi.encodePacked(uint96(0), receiptToken)));
    }

    function testFuzz_Success_mint_Root(StakedSlipstreamAM.PositionState memory position, int24 tick) public {
        // Given: The protocol is staged on the root chain.
        _stageRoot();

        // And: A valid position of the liquidity provider, with the pool in range.
        position = givenValidPosition(position, 1);
        tick = int24(bound(tick, position.tickLower, position.tickUpper - 1));
        deployAndAddGauge(tick);
        uint256 assetId = addLiquidity(position);

        // And: The Asset Module is approved to transfer the position.
        vm.prank(users.liquidityProvider);
        metadex03PositionManager.approve(address(stakedMetadex03CLAM), assetId);

        // When: The liquidity provider mints the position.
        vm.prank(users.liquidityProvider);
        stakedMetadex03CLAM.mint(assetId);

        // Then: The position is minted to the liquidity provider and staked in the gauge.
        assertEq(stakedMetadex03CLAM.ownerOf(assetId), users.liquidityProvider);
        assertEq(metadex03PositionManager.ownerOf(assetId), address(gauge));

        // And: The reward is tracked as the Token of the redeem path, not the ReceiptToken.
        bytes32 assetKey = bytes32(abi.encodePacked(uint96(assetId), address(stakedMetadex03CLAM)));
        bytes32[] memory underlyingAssetKeys = stakedMetadex03CLAM.getUnderlyingAssets(assetKey);
        assertEq(underlyingAssetKeys[2], bytes32(abi.encodePacked(uint96(0), rootToken)));
    }

    function testFuzz_Success_mint_Leaf_GaugeNotActivated(
        StakedSlipstreamAM.PositionState memory position,
        uint256 emissions,
        int24 tick
    ) public {
        // Given: A gauge on a pool, registered in the LeafVoter but never activated.
        tick = int24(bound(tick, TickMath.MIN_TICK, TickMath.MAX_TICK - 1));
        deployAndAddGauge(tick, false);

        // And: A valid position of the liquidity provider.
        position = givenValidPosition(position);
        uint256 assetId = addLiquidity(position);

        // And: The Asset Module is approved to transfer the position.
        vm.prank(users.liquidityProvider);
        metadex03PositionManager.approve(address(stakedMetadex03CLAM), assetId);

        // When: The liquidity provider mints the position.
        vm.prank(users.liquidityProvider);
        stakedMetadex03CLAM.mint(assetId);

        // Then: The position is minted to the liquidity provider and staked in the gauge.
        assertEq(stakedMetadex03CLAM.ownerOf(assetId), users.liquidityProvider);
        assertEq(metadex03PositionManager.ownerOf(assetId), address(gauge));

        // And: The gauge accrues emissions over a block.
        emissions = bound(emissions, 0, MAX_BASE_RATE);
        addEmissionsToGauge(address(gauge), emissions);
        vm.warp(vm.getBlockTimestamp() + 1);

        // Then: The position earns nothing while the gauge is not activated.
        assertEq(stakedMetadex03CLAM.rewardOf(assetId), 0);
    }

    function testFuzz_Success_mint_FeesCollected_RewardTokenNotInPool(
        StakedSlipstreamAM.PositionState memory position,
        uint256 feeGrowthGlobal0X128,
        uint256 feeGrowthGlobal1X128,
        uint128 donation,
        int24 tick,
        bytes32 salt
    ) public {
        // Given: Two pool tokens, each at an address on either side of the Reward Token.
        {
            ERC20Mock tokenA = new ERC20Mock{ salt: salt }("Token A", "TOKENA", 18);
            ERC20Mock tokenB = new ERC20Mock{ salt: salt }("Token B", "TOKENB", 18);
            (token0, token1) = address(tokenA) < address(tokenB) ? (tokenA, tokenB) : (tokenB, tokenA);
        }
        addAssetToArcadia(address(token0), 1e18);
        addAssetToArcadia(address(token1), 1e18);

        // And: A gauge of a pool of those tokens.
        position = givenValidPosition(position, 1);
        tick = int24(bound(tick, position.tickLower, position.tickUpper - 1));
        pool = createPoolMetadex03CL(address(token0), address(token1), 1, TickMath.getSqrtRatioAtTick(tick), 300);
        gauge = createGaugeMetadex03CL(pool);
        vm.prank(users.owner);
        stakedMetadex03CLAM.addGauge(address(gauge));

        // And: Reward tokens are resting in the Asset Module.
        donation = uint128(bound(donation, 1, type(uint128).max));
        deal(rewardToken, address(stakedMetadex03CLAM), donation);

        // And: A user holds a Liquidity Position of that pool.
        uint256 assetId = addLiquidityAs(position, users.accountOwner);
        uint256 balance0 = token0.balanceOf(users.accountOwner);
        uint256 balance1 = token1.balanceOf(users.accountOwner);

        // And: The position earned fees in both tokens, which fit its uint128 tokens owed.
        uint256 liquidity = getActualLiquidity(position);
        {
            uint256 minFeeGrowth = FixedPoint128.Q128 / liquidity + 1;
            uint256 maxFeeGrowth = FullMath.mulDiv(type(uint128).max, FixedPoint128.Q128, liquidity);
            feeGrowthGlobal0X128 = bound(feeGrowthGlobal0X128, minFeeGrowth, maxFeeGrowth);
            feeGrowthGlobal1X128 = bound(feeGrowthGlobal1X128, minFeeGrowth, maxFeeGrowth);
        }
        setFeeGrowth(feeGrowthGlobal0X128, feeGrowthGlobal1X128);

        // When: That user mints.
        vm.startPrank(users.accountOwner);
        metadex03PositionManager.approve(address(stakedMetadex03CLAM), assetId);
        stakedMetadex03CLAM.mint(assetId);
        vm.stopPrank();

        // Then: The minter received exactly the fees of the position in both tokens.
        uint256 fees0 = FullMath.mulDiv(feeGrowthGlobal0X128, liquidity, FixedPoint128.Q128);
        uint256 fees1 = FullMath.mulDiv(feeGrowthGlobal1X128, liquidity, FixedPoint128.Q128);
        assertEq(token0.balanceOf(users.accountOwner), balance0 + fees0);
        assertEq(token1.balanceOf(users.accountOwner), balance1 + fees1);

        // And: The resting reward tokens stay claimable for the recipient.
        assertEq(stakedMetadex03CLAM.claimableSurplus(), donation);
    }

    function testFuzz_Success_mint_FeesCollected_RewardTokenInPool(
        StakedSlipstreamAM.PositionState memory position,
        uint256 feeGrowthGlobal0X128,
        uint256 feeGrowthGlobal1X128,
        uint128 donation,
        int24 tick,
        bytes32 salt
    ) public {
        // Given: A gauge of a pool of the Reward Token and a token at an address on either side of it.
        ERC20Mock other = new ERC20Mock{ salt: salt }("Token A", "TOKENA", 18);
        position = givenValidPosition(position, 1);
        tick = int24(bound(tick, position.tickLower, position.tickUpper - 1));
        deployAndAddGaugeWithRewardToken(tick, other);

        // And: Reward tokens are resting in the Asset Module.
        donation = uint128(bound(donation, 1, type(uint128).max));
        deal(rewardToken, address(stakedMetadex03CLAM), donation);

        // And: A user holds a Liquidity Position of that pool.
        uint256 assetId = addLiquidityAs(position, users.accountOwner);
        uint256 balance0 = token0.balanceOf(users.accountOwner);
        uint256 balance1 = token1.balanceOf(users.accountOwner);

        // And: The position earned fees in both tokens, which fit its uint128 tokens owed.
        uint256 liquidity = getActualLiquidity(position);
        uint256 minFeeGrowth = FixedPoint128.Q128 / liquidity + 1;
        uint256 maxFeeGrowth = FullMath.mulDiv(type(uint128).max, FixedPoint128.Q128, liquidity);
        feeGrowthGlobal0X128 = bound(feeGrowthGlobal0X128, minFeeGrowth, maxFeeGrowth);
        feeGrowthGlobal1X128 = bound(feeGrowthGlobal1X128, minFeeGrowth, maxFeeGrowth);
        setFeeGrowth(feeGrowthGlobal0X128, feeGrowthGlobal1X128);

        // When: That user mints.
        vm.startPrank(users.accountOwner);
        metadex03PositionManager.approve(address(stakedMetadex03CLAM), assetId);
        stakedMetadex03CLAM.mint(assetId);
        vm.stopPrank();

        // Then: The minter received exactly the fees of the position in both tokens.
        uint256 fees0 = FullMath.mulDiv(feeGrowthGlobal0X128, liquidity, FixedPoint128.Q128);
        uint256 fees1 = FullMath.mulDiv(feeGrowthGlobal1X128, liquidity, FixedPoint128.Q128);
        assertEq(token0.balanceOf(users.accountOwner), balance0 + fees0);
        assertEq(token1.balanceOf(users.accountOwner), balance1 + fees1);

        // And: The resting reward tokens stay claimable for the recipient.
        assertEq(stakedMetadex03CLAM.claimableSurplus(), donation);
        assertEq(other.balanceOf(address(stakedMetadex03CLAM)), 0);
    }

    function testFuzz_Success_mint_SurplusSurvivesMint(
        StakedSlipstreamAM.PositionState memory position,
        StakedSlipstreamAM.PositionState memory positionOther,
        uint128 donation,
        int24 tick,
        address recipient
    ) public {
        // Given: A recipient is set.
        _givenSurplusRecipient(recipient);

        // Given: A staked position and reward tokens resting in the Asset Module.
        position = _givenPositionStakedTwice(position);
        // forge-lint: disable-next-item(unsafe-typecast)
        tick = int24(bound(tick, position.tickLower, position.tickUpper - 1));
        deployAndAddGauge(tick);
        _stakePosition(position);
        donation = uint128(bound(donation, 1, type(uint128).max));
        deal(rewardToken, address(stakedMetadex03CLAM), donation);

        // And: Another user holds a Liquidity Position of the same pool, approved to the Asset Module.
        positionOther = _givenPositionStakedTwice(positionOther);
        positionOther.tickLower = position.tickLower;
        positionOther.tickUpper = position.tickUpper;
        uint256 assetId = addLiquidityAs(positionOther, users.accountOwner);

        // When: That user mints.
        vm.startPrank(users.accountOwner);
        metadex03PositionManager.approve(address(stakedMetadex03CLAM), assetId);
        stakedMetadex03CLAM.mint(assetId);
        vm.stopPrank();

        // Then: The minter received none of it, it stays claimable for the recipient.
        assertEq(ERC20(rewardToken).balanceOf(users.accountOwner), 0);
        assertEq(stakedMetadex03CLAM.claimableSurplus(), donation);
    }

    function testFuzz_Success_mint_SurplusSurvivesMint_RewardTokenInPool(
        StakedSlipstreamAM.PositionState memory position,
        uint128 donation,
        int24 tick,
        address recipient
    ) public {
        // Given: A recipient is set.
        _givenSurplusRecipient(recipient);

        // Given: A gauge of a pool of which one token is the Reward Token.
        // forge-lint: disable-next-item(unsafe-typecast)
        tick = int24(bound(tick, TickMath.MIN_TICK + 1, TickMath.MAX_TICK - 1));
        deployAndAddGaugeWithRewardToken(tick);

        // And: Reward tokens are resting in the Asset Module.
        donation = uint128(bound(donation, 1, type(uint128).max));
        deal(rewardToken, address(stakedMetadex03CLAM), donation);

        // And: A user holds a Liquidity Position of that pool, approved to the Asset Module.
        position = givenValidPosition(position);
        uint256 assetId = addLiquidityAs(position, users.accountOwner);
        uint256 balanceBefore = ERC20(rewardToken).balanceOf(users.accountOwner);

        // When: That user mints.
        vm.startPrank(users.accountOwner);
        metadex03PositionManager.approve(address(stakedMetadex03CLAM), assetId);
        stakedMetadex03CLAM.mint(assetId);
        vm.stopPrank();

        // Then: The minter received none of it, it stays claimable for the recipient.
        assertEq(ERC20(rewardToken).balanceOf(users.accountOwner), balanceBefore);
        assertEq(stakedMetadex03CLAM.claimableSurplus(), donation);
    }
}
