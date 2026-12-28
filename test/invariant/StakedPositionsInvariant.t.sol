/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { BaseHandler } from "./handlers/BaseHandler.sol";
import { BaseInvariant_Test } from "./BaseInvariant.t.sol";
import { ERC20Mock } from "../utils/mocks/tokens/ERC20Mock.sol";
import { ILeafVoter } from "../utils/fixtures/metadex03/interfaces/ILeafVoter.sol";
import { IMetadex03V2GaugeFactory } from "../utils/fixtures/metadex03/interfaces/IMetadex03V2GaugeFactory.sol";
import { Metadex03Fixture } from "../utils/fixtures/metadex03/Metadex03Fixture.f.sol";
import { Metadex03GaugeHandler } from "./handlers/Metadex03GaugeHandler.sol";
import { StakedMetadex03AM } from "../../src/asset-modules/Metadex03/StakedMetadex03AM.sol";
import { StakedPositionsHandler } from "./handlers/StakedPositionsHandler.sol";
import { StakingAM } from "../../src/asset-modules/abstracts/AbstractStakingAM.sol";

/**
 * @notice Common logic needed by the invariant tests of the asset modules that stake positions in Metadex03 gauges.
 */
abstract contract StakedPositions_Invariant_Test is BaseInvariant_Test, Metadex03Fixture {
    /* //////////////////////////////////////////////////////////////
                          TEST CONTRACTS
    ////////////////////////////////////////////////////////////// */

    ERC20Mock internal rewardToken;
    Metadex03GaugeHandler internal gaugeHandler;
    StakedMetadex03AM internal assetModule;
    StakedPositionsHandler internal positionsHandler;

    address[] internal gauges;

    /* //////////////////////////////////////////////////////////////
                              SETUP
    ////////////////////////////////////////////////////////////// */

    function deployGaugeHandler(IMetadex03V2GaugeFactory[] memory gaugeFactories) internal {
        gaugeHandler = new Metadex03GaugeHandler(
            gauges,
            gaugeFactories,
            leafVoter,
            messageOrchestrator,
            metadex03ConfigAdmin,
            address(this),
            makeAddr("referral")
        );
    }

    function getPositionOwners() internal view returns (address[] memory positionOwners) {
        positionOwners = new address[](3);
        (positionOwners[0], positionOwners[1], positionOwners[2]) =
        (users.accountOwner, users.swapper, users.unprivilegedAddress);
    }

    function getRecipients() internal view returns (address[] memory recipients) {
        recipients = new address[](2);
        (recipients[0], recipients[1]) = (users.treasury, users.tokenCreator);
    }

    function setStakedState(StakedPositionsHandler positionsHandler_) internal {
        // Two positions in every gauge of the asset module, which emit rewards.
        positionsHandler = positionsHandler_;
        assetModule = positionsHandler_.ASSET_MODULE();
        handlers = [BaseHandler(positionsHandler_), BaseHandler(gaugeHandler)];
        targetHandlers();

        deal(address(rewardToken), users.liquidityProvider, MAX_BASE_RATE, true);
        uint256 seed;
        for (uint256 i; i < gauges.length - 1; ++i) {
            while (positionsHandler.positionsLength() < 2 * i + 2) {
                seed = nextSeed(seed);
                positionsHandler.mint(i, seed, nextSeed(seed));
            }
        }
        gaugeHandler.setEmissions(MAX_BASE_RATE / 1 weeks);
    }

    /* //////////////////////////////////////////////////////////////
                              PROBES
    ////////////////////////////////////////////////////////////// */

    function testFuzz_Success_probe_RewardsFromStakeToBurn(uint256 seed) public {
        // Given: Several positions that earn emissions.
        seed = givenEarnings(seed, 2);
        assertInvariants();

        // When: Owners claim, and burn all positions.
        while (positionsHandler.ghostClaimsWithRewards() == 0) {
            seed = nextSeed(seed);
            gaugeHandler.passBlocks(seed);
            positionsHandler.claimReward(seed, seed);
        }
        assertInvariants();
        burnAll(seed);

        // Then: No reward is owed.
        assertEq(storedRewards(), 0);
        assertInvariants();
    }

    function testFuzz_Success_probe_DeferredEmissions(uint256 seed) public {
        // Given: Positions that earn emissions on a chain that stops minting.
        seed = givenEarnings(seed, 1);
        while (positionsHandler.isMintable()) {
            seed = nextSeed(seed);
            gaugeHandler.setChainStatus(seed);
        }

        // When: An owner claims.
        bytes4 selector = positionsHandler.claimReward.selector;
        while (positionsHandler.revertsByReason(selector, ILeafVoter.ChainNotActiveOrSunset.selector) == 0) {
            seed = nextSeed(seed);
            positionsHandler.claimReward(seed, seed);
        }

        // Then: The claim is refused, and every owner can still burn.
        burnAll(seed);
        assertGt(positionsHandler.ghostExitsWithoutMinting(), 0);
        assertGt(deferredEmissions(), 0);
        assertInvariants();

        // When: The chain mints again and someone claims the deferred emissions.
        while (!positionsHandler.isMintable()) {
            seed = nextSeed(seed);
            gaugeHandler.setChainStatus(seed);
        }
        while (deferredEmissions() > 0) {
            seed = nextSeed(seed);
            claimDeferredRewards(seed);
        }

        // Then: The asset module owes nothing.
        assertInvariants();
    }

    function testFuzz_Success_probe_EmergencyBurnWithoutVoter(uint256 seed) public {
        // Given: Positions that earn emissions.
        seed = givenEarnings(seed, 1);

        // When: Emergency withdrawals are disabled.
        bytes4 selector = positionsHandler.emergencyBurn.selector;
        while (
            positionsHandler.reverts(selector)
                == positionsHandler.revertsByReason(selector, StakingAM.NotOwner.selector)
        ) {
            seed = nextSeed(seed);
            positionsHandler.emergencyBurn(seed, seed);
        }

        // Then: Emergency burns are refused.
        assertEq(positionsHandler.ghostEmergencyExits(), 0);

        // When: They are enabled, and every call to the voter reverts.
        gaugeHandler.setEmergencyWithdrawEnabled(0, true);
        gaugeHandler.setEmergencyWithdrawEnabled(1, true);
        while (positionsHandler.ghostEmergencyExitsWithoutVoter() == 0) {
            seed = nextSeed(seed);
            positionsHandler.mint(0, seed, nextSeed(seed));
            positionsHandler.emergencyBurn(seed, seed);
        }

        // Then: The owner has its position back.
        assertInvariants();
    }

    function testFuzz_Success_probe_SurplusForAnotherRecipient(uint256 seed) public {
        // Given: Positions that earn emissions, and reward tokens sent to the asset module.
        seed = givenEarnings(seed, 1);
        while (assetModule.claimableSurplus() == 0) {
            seed = nextSeed(seed);
            positionsHandler.donateReward(seed);
        }
        assertInvariants();

        // When: The owner of the asset module changes the recipient, and the recipient claims.
        while (assetModule.surplusRecipient() == users.treasury) {
            seed = nextSeed(seed);
            positionsHandler.setSurplusRecipient(seed, nextSeed(seed));
        }
        while (rewardToken.balanceOf(assetModule.surplusRecipient()) == 0) {
            seed = nextSeed(seed);
            positionsHandler.claimSurplus(seed);
        }

        // Then: The recipient has the donation, the owners have what they earned.
        burnAll(seed);
        assertInvariants();
    }

    /* //////////////////////////////////////////////////////////////
                            INVARIANTS
    ////////////////////////////////////////////////////////////// */

    function invariant_ownRewardsOnly() public view {
        for (uint256 i; i < positionsHandler.positionsLength(); ++i) {
            uint256 id = positionsHandler.positionAt(i);
            assertLe(
                positionsHandler.ghostRewardsPaidTo(id) + positionsHandler.storedRewardOf(id),
                positionsHandler.ghostOwnRewardsOf(id)
            );
        }
    }

    function invariant_conservation() public view virtual {
        assertEq(rewardToken.totalSupply(), getRewardBalances());
    }

    function invariant_surplusIsWhatIsNotOwed() public view {
        uint256 balance = rewardToken.balanceOf(address(assetModule));
        assertEq(assetModule.claimableSurplus(), balance - storedRewards());
        assertEq(positionsHandler.ghostSurplusUnequalToView(), 0);
    }

    function invariant_viewAgainstClaim() public view {
        assertEq(positionsHandler.ghostClaimsUnequalToView(), 0);
    }

    function invariant_exitStaysOpen() public view {
        assertEq(positionsHandler.ghostRefusedExits(), 0);
    }

    /* //////////////////////////////////////////////////////////////
                             HELPER FUNCTIONS
    ////////////////////////////////////////////////////////////// */

    function assertInvariants() internal view virtual {
        invariant_ownRewardsOnly();
        invariant_conservation();
        invariant_surplusIsWhatIsNotOwed();
        invariant_viewAgainstClaim();
        invariant_exitStaysOpen();
        invariant_revertsOnlyForExpectedReasons();
    }

    function claimDeferredRewards(uint256 seed) internal virtual;

    function deferredEmissions() internal view virtual returns (uint256 deferred);

    function givenEarnings(uint256 seed, uint256 positions) internal returns (uint256 seed_) {
        // Live positions with emissions to claim on a chain that mints them.
        seed_ = seed;
        uint256 earning;
        while (earning < positions) {
            seed_ = nextSeed(seed_);
            positionsHandler.mint(0, seed_, nextSeed(seed_));
            gaugeHandler.setEmissions(seed_);
            gaugeHandler.passBlocks(seed_);
            earning = 0;
            for (uint256 i; i < positionsHandler.positionsLength(); ++i) {
                uint256 id = positionsHandler.positionAt(i);
                if (positionsHandler.isLive(id) && assetModule.rewardOf(id) > 0) earning++;
            }
        }
    }

    function claimUpToTheMinimum(uint256 seed) internal returns (uint256 heldEmissions) {
        // The only stake in a gauge, that claims a hold and then exactly the minimum.
        gaugeHandler.setEmissions(1);
        uint256 index;
        uint256 due;
        while (due == 0) {
            burnAll(seed);
            seed = nextSeed(seed);
            positionsHandler.mint(0, seed, nextSeed(seed));
            gaugeHandler.setEmissions(1);
            index = positionsHandler.positionsLength() - 1;
            (due,) = positionsHandler.getEarned(positionsHandler.positionAt(index));
        }

        while (due != MIN_REDEEM_AMOUNT || heldEmissions == 0) {
            (uint256 earned, uint256 deferred) = positionsHandler.getEarned(positionsHandler.positionAt(index));
            heldEmissions = positionsHandler.getHeldEmissions();
            due = heldEmissions + earned - deferred;
            if (due >= MIN_REDEEM_AMOUNT || (due > 0 && heldEmissions == 0)) {
                positionsHandler.holdTheBlock();
                positionsHandler.claimReward(seedOf(index), seedOf(index));
                assertInvariants();
            } else {
                seed = nextSeed(seed);
                gaugeHandler.setEmissions(bound(seed, 1, (MIN_REDEEM_AMOUNT - due) / 4 + 1));
            }
        }
    }

    function seedOf(uint256 index) internal view returns (uint256 seed) {
        // A seed that makes a handler draw the position at an index and its owner.
        seed = index;
        while (nextSeed(seed) % 4 == 0) seed += positionsHandler.positionsLength();
    }

    function burnAll(uint256 seed) internal {
        // Every owner burns, in any status of the chain.
        while (liveLength() > 0) {
            seed = nextSeed(seed);
            positionsHandler.burn(seed, seed);
        }
    }

    function liveLength() internal view returns (uint256 length) {
        for (uint256 i; i < positionsHandler.positionsLength(); ++i) {
            if (positionsHandler.isLive(positionsHandler.positionAt(i))) length++;
        }
    }

    function storedRewards() internal view returns (uint256 rewards) {
        for (uint256 i; i < positionsHandler.positionsLength(); ++i) {
            rewards += positionsHandler.storedRewardOf(positionsHandler.positionAt(i));
        }
    }

    function getRewardBalances() internal view virtual returns (uint256 balances) {
        balances = rewardToken.balanceOf(address(assetModule)) + rewardToken.balanceOf(users.liquidityProvider)
            + rewardToken.balanceOf(gaugeHandler.REFERRAL());
        for (uint256 i; i < positionsHandler.positionOwnersLength(); ++i) {
            balances += rewardToken.balanceOf(positionsHandler.positionOwners(i));
        }
        for (uint256 i; i < positionsHandler.recipientsLength(); ++i) {
            balances += rewardToken.balanceOf(positionsHandler.recipients(i));
        }
    }
}
