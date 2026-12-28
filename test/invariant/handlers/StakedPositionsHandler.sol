/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { BaseHandler } from "./BaseHandler.sol";
import { ERC20 } from "../../../lib/solmate/src/tokens/ERC20.sol";
import { IEmissionsHandler } from "../../../src/asset-modules/Metadex03/interfaces/IEmissionsHandler.sol";
import { ILeafVoter } from "../../utils/fixtures/metadex03/interfaces/ILeafVoter.sol";
import { Metadex03GaugeHandler } from "./Metadex03GaugeHandler.sol";
import { StakedMetadex03AM } from "../../../src/asset-modules/Metadex03/StakedMetadex03AM.sol";
import { StakingAM } from "../../../src/asset-modules/abstracts/AbstractStakingAM.sol";

/**
 * @notice Common logic needed by the handlers of the asset modules that stake positions in Metadex03 gauges.
 */
abstract contract StakedPositionsHandler is BaseHandler {
    /* //////////////////////////////////////////////////////////////
                                VARIABLES
    ////////////////////////////////////////////////////////////// */

    StakedMetadex03AM public immutable ASSET_MODULE;
    address internal immutable DONOR;
    Metadex03GaugeHandler internal immutable GAUGE_HANDLER;
    ILeafVoter internal immutable LEAF_VOTER;
    address internal immutable OWNER;
    ERC20 internal immutable REWARD_TOKEN;

    address[] public positionOwners;
    address[] public recipients;

    // The claims of owners, those that paid rewards, and the calls that settled another amount than the view gave.
    uint256 public ghostClaims;
    uint256 public ghostClaimsWithRewards;
    uint256 public ghostClaimsUnequalToView;
    // The claims and increases that went through while a penalty window was open.
    uint256 public ghostClaimsInPenaltyWindow;
    // The positions burned, those with an open penalty window or without minting, and those that were refused.
    uint256 public ghostExits;
    uint256 public ghostExitsInPenaltyWindow;
    uint256 public ghostExitsWithoutMinting;
    uint256 public ghostRefusedExits;
    // The emergency burns, and those while every call to the voter reverted.
    uint256 public ghostEmergencyExits;
    uint256 public ghostEmergencyExitsWithoutVoter;
    // The payments to the surplus recipient that differ from the surplus the view gave.
    uint256 public ghostSurplusUnequalToView;

    // The emissions the stake of a position earned up to its last claim, after penalty and referral.
    mapping(uint256 positionId => uint256 rewards) public ghostOwnRewardsOf;
    // The rewards the owners of a position received.
    mapping(uint256 positionId => uint256 rewards) public ghostRewardsPaidTo;

    /* //////////////////////////////////////////////////////////////
                               CONSTRUCTOR
    ////////////////////////////////////////////////////////////// */

    constructor(
        address assetModule,
        Metadex03GaugeHandler gaugeHandler,
        address owner,
        address donor,
        address[] memory positionOwners_,
        address[] memory recipients_
    ) {
        ASSET_MODULE = StakedMetadex03AM(assetModule);
        DONOR = donor;
        GAUGE_HANDLER = gaugeHandler;
        LEAF_VOTER = ILeafVoter(StakedMetadex03AM(assetModule).LEAF_VOTER());
        OWNER = owner;
        REWARD_TOKEN = StakedMetadex03AM(assetModule).REWARD_TOKEN();
        positionOwners = positionOwners_;
        recipients = recipients_;
    }

    /* //////////////////////////////////////////////////////////////
                            ACTIONS OF OWNERS
    ////////////////////////////////////////////////////////////// */

    function mint(uint256 poolSeed, uint256 ownerSeed, uint256 liquiditySeed) external virtual;

    function burn(uint256 positionSeed, uint256 callerSeed) external countCall(this.burn.selector) advanceBlock {
        (uint256 positionId, address caller, bytes4 expected) = _drawPosition(positionSeed, callerSeed);
        if (!isLive(positionId)) expected = _burnRevert();
        _exit(this.burn.selector, positionId, caller, abi.encodeCall(StakingAM.burn, (positionId)), expected);
    }

    function claimReward(uint256 positionSeed, uint256 callerSeed)
        external
        countCall(this.claimReward.selector)
        advanceBlock
    {
        (uint256 positionId, address caller, bytes4 expected) = _drawPosition(positionSeed, callerSeed);
        if (expected == bytes4(0)) expected = _claimRevert(positionId);

        bool isPenaltyOpen = _isPenaltyOpen(positionId);
        bytes memory data = abi.encodeCall(StakingAM.claimReward, (positionId));
        (bool success, uint256 paid, bytes memory result) =
            _settle(this.claimReward.selector, positionId, caller, data, expected);
        if (!success) return;

        if (isPenaltyOpen) ghostClaimsInPenaltyWindow++;
        ghostClaims++;
        if (paid > 0) ghostClaimsWithRewards++;
        if (abi.decode(result, (uint256)) != paid) ghostClaimsUnequalToView++;
    }

    function emergencyBurn(uint256 positionSeed, uint256 callerSeed)
        external
        countCall(this.emergencyBurn.selector)
        advanceBlock
    {
        (uint256 positionId, address caller, bytes4 expected) = _drawPosition(positionSeed, callerSeed);
        if (expected == bytes4(0)) expected = _emergencyRevert(positionId);

        bool isVoterDown = callerSeed % 2 == 0;
        uint256 storedReward = storedRewardOf(positionId);
        uint256 paid = REWARD_TOKEN.balanceOf(caller);
        if (isVoterDown) vm.mockCallRevert(address(LEAF_VOTER), bytes(""), "");
        bytes memory data = abi.encodeCall(StakedMetadex03AM.emergencyBurn, (positionId));
        (bool success,) = _call(this.emergencyBurn.selector, caller, address(ASSET_MODULE), data, expected);
        vm.clearMockedCalls();
        if (!success) {
            if (expected == bytes4(0)) ghostRefusedExits++;
            return;
        }
        ghostEmergencyExits++;
        if (isVoterDown) ghostEmergencyExitsWithoutVoter++;
        paid = REWARD_TOKEN.balanceOf(caller) - paid;
        ghostRewardsPaidTo[positionId] += paid;
        if (paid != storedReward) ghostClaimsUnequalToView++;
    }

    function transfer(uint256 positionSeed, uint256 toSeed) external countCall(this.transfer.selector) advanceBlock {
        uint256 positionId = _livePositionAt(positionSeed);
        if (!isLive(positionId)) return;
        address owner = ASSET_MODULE.ownerOf(positionId);
        bytes memory data =
            abi.encodeWithSignature("transferFrom(address,address,uint256)", owner, _ownerAt(toSeed), positionId);
        _call(this.transfer.selector, owner, address(ASSET_MODULE), data, bytes4(0));
    }

    /* //////////////////////////////////////////////////////////////
                            ACTIONS OF OTHERS
    ////////////////////////////////////////////////////////////// */

    function claimSurplus(uint256 callerSeed) external countCall(this.claimSurplus.selector) advanceBlock {
        address recipient = ASSET_MODULE.surplusRecipient();
        address caller = _isIllegal(callerSeed) ? _ownerAt(callerSeed) : recipient;
        uint256 surplus = ASSET_MODULE.claimableSurplus();
        uint256 balance = REWARD_TOKEN.balanceOf(caller);
        bytes4 expected = caller == recipient ? bytes4(0) : StakingAM.NotRecipient.selector;
        bytes memory data = abi.encodeCall(StakingAM.claimSurplus, ());
        (bool success,) = _call(this.claimSurplus.selector, caller, address(ASSET_MODULE), data, expected);
        if (success && REWARD_TOKEN.balanceOf(caller) - balance != surplus) ghostSurplusUnequalToView++;
    }

    function setSurplusRecipient(uint256 recipientSeed, uint256 callerSeed)
        external
        countCall(this.setSurplusRecipient.selector)
        advanceBlock
    {
        address caller = _isIllegal(callerSeed) ? _ownerAt(callerSeed) : OWNER;
        address recipient = recipients[recipientSeed % recipients.length];
        if (_isIllegal(recipientSeed)) recipient = recipientSeed % 2 == 0 ? address(0) : address(ASSET_MODULE);
        bytes4 expected;
        if (caller != OWNER) expected = _errorOf("UNAUTHORIZED");
        else if (_isIllegal(recipientSeed)) expected = StakingAM.RecipientNotValid.selector;
        bytes memory data = abi.encodeCall(StakingAM.setSurplusRecipient, (recipient));
        _call(this.setSurplusRecipient.selector, caller, address(ASSET_MODULE), data, expected);
    }

    function donateReward(uint256 amount) external countCall(this.donateReward.selector) advanceBlock {
        amount = bound(amount, 0, REWARD_TOKEN.balanceOf(DONOR));
        bytes memory data = abi.encodeCall(ERC20.transfer, (address(ASSET_MODULE), amount));
        _call(this.donateReward.selector, DONOR, address(REWARD_TOKEN), data, bytes4(0));
    }

    /* //////////////////////////////////////////////////////////////
                             HELPER FUNCTIONS
    ////////////////////////////////////////////////////////////// */

    function positionsLength() public view virtual returns (uint256 length);

    function positionAt(uint256 index) public view virtual returns (uint256 positionId);

    function isLive(uint256 positionId) public view virtual returns (bool live);

    function storedRewardOf(uint256 positionId) public view virtual returns (uint256 reward);

    function getEarned(uint256 positionId) public view virtual returns (uint256 earned, uint256 deferred);

    function _isPenaltyOpen(uint256 positionId) internal view virtual returns (bool isOpen);

    function _burnRevert() internal pure virtual returns (bytes4 expected);

    function _emergencyRevert(uint256 positionId) internal view virtual returns (bytes4 expected);

    function positionOwnersLength() external view returns (uint256 length) {
        length = positionOwners.length;
    }

    function recipientsLength() external view returns (uint256 length) {
        length = recipients.length;
    }

    function isMintable() public view returns (bool mintable) {
        ILeafVoter.ChainStatus status = LEAF_VOTER.chainStatus();
        mintable = status == ILeafVoter.ChainStatus.Active || status == ILeafVoter.ChainStatus.Sunset;
    }

    function getHeldEmissions() public view returns (uint256 heldEmissions) {
        // What the root handler holds for the asset module, a leaf chain has no such handler.
        if (!ASSET_MODULE.IS_ROOT()) return 0;
        heldEmissions = IEmissionsHandler(ASSET_MODULE.EMISSIONS_HANDLER()).pendingRedeems(address(ASSET_MODULE));
    }

    function _ownerAt(uint256 seed) internal view returns (address owner) {
        owner = positionOwners[seed % positionOwners.length];
    }

    function _livePositionAt(uint256 seed) internal view returns (uint256 positionId) {
        uint256 length = positionsLength();
        for (uint256 i; i < length; ++i) {
            positionId = positionAt((seed % length + i) % length);
            if (isLive(positionId)) return positionId;
        }
    }

    function _drawPosition(uint256 positionSeed, uint256 callerSeed)
        internal
        view
        returns (uint256 positionId, address caller, bytes4 expected)
    {
        // A live position and its owner, or any id up to the number of positions with any caller.
        positionId = _isIllegal(positionSeed) ? positionSeed % (positionsLength() + 2) : _livePositionAt(positionSeed);
        caller = _ownerAt(callerSeed);
        address owner = isLive(positionId) ? ASSET_MODULE.ownerOf(positionId) : address(0);
        if (owner != address(0) && !_isIllegal(callerSeed)) caller = owner;
        if (caller != owner) expected = StakingAM.NotOwner.selector;
    }

    function _claimRevert(uint256 positionId) internal virtual returns (bytes4 expected) {
        (, uint256 earned,) = _earningsOf(positionId);
        if (!isMintable() && earned > 0) expected = ILeafVoter.ChainNotActiveOrSunset.selector;
    }

    function _earningsOf(uint256 positionId)
        internal
        virtual
        returns (uint256 reward, uint256 earned, uint256 deferred)
    {
        // The reward the asset module shows for a position, with what the gauge owes for it.
        if (isLive(positionId)) reward = ASSET_MODULE.rewardOf(positionId);
        (earned, deferred) = getEarned(positionId);
    }

    function _exit(bytes4 selector, uint256 positionId, address caller, bytes memory data, bytes4 expected) internal {
        bool isPenaltyOpen = _isPenaltyOpen(positionId);
        (bool success,,) = _settle(selector, positionId, caller, data, expected);
        if (success) {
            ghostExits++;
            if (isPenaltyOpen) ghostExitsInPenaltyWindow++;
            if (!isMintable()) ghostExitsWithoutMinting++;
        } else if (expected == bytes4(0)) {
            ghostRefusedExits++;
        }
    }

    function _settle(bytes4 selector, uint256 positionId, address caller, bytes memory data, bytes4 expected)
        internal
        virtual
        returns (bool success, uint256 paid, bytes memory result)
    {
        // A call that claims from the gauge, with what the position earned and what its owner received.
        (uint256 reward, uint256 earned, uint256 deferred) = _earningsOf(positionId);
        paid = REWARD_TOKEN.balanceOf(caller);
        (success, result) = _call(selector, caller, address(ASSET_MODULE), data, expected);
        paid = REWARD_TOKEN.balanceOf(caller) - paid;
        if (!success) return (success, paid, result);

        ghostOwnRewardsOf[positionId] += earned - deferred;
        ghostRewardsPaidTo[positionId] += paid;
        if (paid + storedRewardOf(positionId) != reward) ghostClaimsUnequalToView++;
    }
}
