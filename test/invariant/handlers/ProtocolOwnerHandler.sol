/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { AccountPlaceholder } from "../../../src/accounts/AccountPlaceholder.sol";
import { AccountsGuard } from "../../../src/accounts/helpers/AccountsGuard.sol";
import { AccountsGuardExtension } from "../../utils/extensions/AccountsGuardExtension.sol";
import { BaseHandler } from "./BaseHandler.sol";
import { BitPackingLib } from "../../../src/libraries/BitPackingLib.sol";
import { ChainlinkOM } from "../../../src/oracle-modules/ChainlinkOM.sol";
import { Constants } from "../../utils/Constants.sol";
import { ERC20PrimaryAM } from "../../../src/asset-modules/ERC20-Primaries/ERC20PrimaryAM.sol";
import { Factory } from "../../../src/Factory.sol";
import { FactoryErrors, GuardianErrors, RegistryErrors } from "../../../src/libraries/Errors.sol";
import { FloorERC1155AM } from "../../utils/mocks/asset-modules/FloorERC1155AM.sol";
import { Ledger, OracleSequence } from "./Ledger.sol";
import { PrimaryAM } from "../../../src/asset-modules/abstracts/AbstractPrimaryAM.sol";
import { RegistryL2 } from "../../../src/registries/RegistryL2.sol";
import { SequencerUptimeOracle } from "../../utils/mocks/oracles/SequencerUptimeOracle.sol";

/**
 * @notice Acts as the owner of the protocol contracts and as their guardian.
 */
contract ProtocolOwnerHandler is BaseHandler {
    /* //////////////////////////////////////////////////////////////
                                CONSTANTS
    ////////////////////////////////////////////////////////////// */

    uint256 internal constant PAUSE_ODDS = 8;
    uint256 internal constant UNPAUSE_COOL_DOWN = 1440 minutes;
    uint256 internal constant PAUSE_COOL_DOWN = 1441 minutes;

    /* //////////////////////////////////////////////////////////////
                                VARIABLES
    ////////////////////////////////////////////////////////////// */

    AccountsGuardExtension internal immutable ACCOUNTS_GUARD;
    ChainlinkOM internal immutable CHAINLINK_OM;
    ERC20PrimaryAM internal immutable ERC20_PRIMARY_AM;
    Factory internal immutable FACTORY;
    FloorERC1155AM internal immutable FLOOR_ERC1155_AM;
    address internal immutable GUARDIAN;
    Ledger internal immutable LEDGER;
    address internal immutable OWNER;
    RegistryL2 internal immutable REGISTRY;

    // The flags the owner and the guardian set last.
    bool public ghostAccountsPaused;
    bool public ghostCreatePaused;
    bool public ghostDepositPaused;
    bool public ghostWithdrawPaused;
    // The time of the last pause of the registry.
    uint256 public ghostPauseTimestamp;
    // The pauses of the registry, and those within the cool-down of the pause before.
    uint256 public ghostRegistryPauses;
    uint256 public ghostEarlyPauses;
    // The times anyone opened withdrawals again, and the times it was refused after the cool-down.
    uint256 public ghostReopened;
    uint256 public ghostReopeningsRefused;
    // The versions and the information set for each of them.
    uint256 public ghostLatestVersion;
    mapping(uint256 version => bool blocked) public ghostIsBlocked;
    mapping(uint256 version => address implementation) public ghostImplementationOf;
    mapping(uint256 version => address registry) public ghostRegistryOf;
    // The oracle sequences that were replaced, those that still worked, and those replaced by a broken one.
    uint256 public ghostSequencesReplaced;
    uint256 public ghostWorkingSequencesReplaced;
    uint256 public ghostBrokenSequencesSet;

    /* //////////////////////////////////////////////////////////////
                               CONSTRUCTOR
    ////////////////////////////////////////////////////////////// */

    constructor(
        Ledger ledger,
        ChainlinkOM chainlinkOM,
        ERC20PrimaryAM erc20PrimaryAM,
        FloorERC1155AM floorERC1155AM,
        address owner,
        address guardian
    ) {
        LEDGER = ledger;
        ACCOUNTS_GUARD = ledger.ACCOUNTS_GUARD();
        FACTORY = ledger.FACTORY();
        REGISTRY = ledger.REGISTRY();
        CHAINLINK_OM = chainlinkOM;
        ERC20_PRIMARY_AM = erc20PrimaryAM;
        FLOOR_ERC1155_AM = floorERC1155AM;
        OWNER = owner;
        GUARDIAN = guardian;

        ghostLatestVersion = ledger.FACTORY().latestAccountVersion();
        for (uint256 i = 1; i <= ghostLatestVersion; ++i) {
            (ghostRegistryOf[i], ghostImplementationOf[i],) = ledger.FACTORY().versionInformation(i);
        }
    }

    /* //////////////////////////////////////////////////////////////
                                 PAUSING
    ////////////////////////////////////////////////////////////// */

    function pauseAccounts(uint256 seed) external countCall(this.pauseAccounts.selector) advanceBlock {
        bool isPause = seed % PAUSE_ODDS == 5;
        bool paused = isPause || seed % PAUSE_ODDS == 3;
        (bool success,) = _call(
            this.pauseAccounts.selector,
            isPause ? GUARDIAN : OWNER,
            address(ACCOUNTS_GUARD),
            isPause ? abi.encodeCall(AccountsGuard.pause, ()) : abi.encodeCall(AccountsGuard.setPauseFlag, (paused)),
            isPause && ghostAccountsPaused ? AccountsGuard.Paused.selector : bytes4(0)
        );
        if (success) ghostAccountsPaused = paused;
    }

    function pauseFactory(uint256 seed, bool createPaused) external countCall(this.pauseFactory.selector) advanceBlock {
        bool isPause = seed % PAUSE_ODDS == 5;
        (bool success,) = _call(
            this.pauseFactory.selector,
            isPause ? GUARDIAN : OWNER,
            address(FACTORY),
            isPause ? abi.encodeWithSignature("pause()") : abi.encodeWithSignature("unpause(bool)", createPaused),
            bytes4(0)
        );
        if (success) ghostCreatePaused = isPause || (ghostCreatePaused && createPaused);
    }

    function pauseRegistry(uint256 seed, uint256 withdrawSeed, uint256 depositSeed)
        external
        countCall(this.pauseRegistry.selector)
        advanceBlock
    {
        bool isPause = seed % PAUSE_ODDS == 5;
        bool isEarly = isPause && vm.getBlockTimestamp() <= ghostPauseTimestamp + PAUSE_COOL_DOWN;
        (bool withdrawPaused, bool depositPaused) = (_isIllegal(withdrawSeed), _isIllegal(depositSeed));
        (bool success,) = _call(
            this.pauseRegistry.selector,
            isPause ? GUARDIAN : OWNER,
            address(REGISTRY),
            isPause
                ? abi.encodeWithSignature("pause()")
                : abi.encodeWithSignature("unpause(bool,bool)", withdrawPaused, depositPaused),
            isEarly ? GuardianErrors.CoolDownPeriodNotPassed.selector : bytes4(0)
        );
        if (!success) return;

        ghostWithdrawPaused = isPause || (ghostWithdrawPaused && withdrawPaused);
        ghostDepositPaused = isPause || (ghostDepositPaused && depositPaused);
        if (!isPause) return;
        if (isEarly) ghostEarlyPauses++;
        ghostPauseTimestamp = vm.getBlockTimestamp();
        ghostRegistryPauses++;
    }

    function reopenWithdrawals(uint256 seed, address caller)
        external
        countCall(this.reopenWithdrawals.selector)
        advanceBlock
    {
        uint256 coolDownEnd = ghostPauseTimestamp + UNPAUSE_COOL_DOWN;
        if (!_isIllegal(seed) && vm.getBlockTimestamp() <= coolDownEnd) vm.warp(coolDownEnd + 1);
        bool isEarly = vm.getBlockTimestamp() <= coolDownEnd;

        (bool success,) = _call(
            this.reopenWithdrawals.selector,
            caller,
            address(REGISTRY),
            abi.encodeWithSignature("unpause()"),
            isEarly ? GuardianErrors.CoolDownPeriodNotPassed.selector : bytes4(0)
        );
        if (!success && !isEarly) ghostReopeningsRefused++;
        if (!success) return;

        if (ghostWithdrawPaused) ghostReopened++;
        ghostWithdrawPaused = false;
    }

    /* //////////////////////////////////////////////////////////////
                                 VERSIONS
    ////////////////////////////////////////////////////////////// */

    function setNewAccountInfo(uint256 seed) external countCall(this.setNewAccountInfo.selector) advanceBlock {
        uint256 version = ghostLatestVersion + 1;
        uint256 kind = _isIllegal(seed) && seed != version ? (_nextSeed(seed) >> 2) % 5 : 5;
        address registry = address(REGISTRY);
        address implementation = address(
            new AccountPlaceholder(
                kind == 3 ? address(this) : address(FACTORY), address(ACCOUNTS_GUARD), kind == 2 ? seed : version
            )
        );
        bytes4 expected;
        if (kind == 0) expected = FactoryErrors.VersionRootIsZero.selector;
        if (kind == 1) (implementation, expected) = (address(0), FactoryErrors.ImplIsZero.selector);
        if (kind == 2) expected = FactoryErrors.VersionMismatch.selector;
        if (kind == 3) expected = FactoryErrors.FactoryMismatch.selector;
        if (kind == 4) {
            registry = address(new AccountPlaceholder(address(this), address(ACCOUNTS_GUARD), version));
            expected = FactoryErrors.FactoryMismatch.selector;
        }

        (bool success,) = _call(
            this.setNewAccountInfo.selector,
            OWNER,
            address(FACTORY),
            abi.encodeCall(
                Factory.setNewAccountInfo, (registry, implementation, kind == 0 ? bytes32(0) : Constants.ROOT, "")
            ),
            expected
        );
        if (!success) return;

        ghostLatestVersion = version;
        ghostImplementationOf[version] = implementation;
        ghostRegistryOf[version] = registry;
    }

    function blockAccountVersion(uint256 versionSeed)
        external
        countCall(this.blockAccountVersion.selector)
        advanceBlock
    {
        uint256 version = bound(versionSeed, 0, ghostLatestVersion + 1);
        if ((version == 4 || version == 5) && !_isIllegal(versionSeed)) version = ghostLatestVersion;

        (bool success,) = _call(
            this.blockAccountVersion.selector,
            OWNER,
            address(FACTORY),
            abi.encodeCall(Factory.blockAccountVersion, (version)),
            version == 0 || version > ghostLatestVersion ? FactoryErrors.InvalidAccountVersion.selector : bytes4(0)
        );
        if (success) ghostIsBlocked[version] = true;
    }

    /* //////////////////////////////////////////////////////////////
                             ASSETS AND ORACLES
    ////////////////////////////////////////////////////////////// */

    function addAsset(uint256 assetSeed, uint256 sequenceSeed) external countCall(this.addAsset.selector) advanceBlock {
        (address asset, uint256 id) = _drawAsset(assetSeed, false);
        uint256 index = _nextSeed(sequenceSeed) % 2;
        bool isERC20 = LEDGER.typeOf(asset) == 1;
        if (!isERC20 && LEDGER.typeOf(asset) != 3) return;
        bool isListed = LEDGER.isListed(LEDGER.keyOf(asset, id));

        bytes4 expected;
        if (isListed && !isERC20) {
            expected = FloorERC1155AM.AssetAlreadyInAM.selector;
        } else if (!LEDGER.isSequenceActive(LEDGER.getSequence(asset, id, index))) {
            expected = PrimaryAM.BadOracleSequence.selector;
        } else if (isListed) {
            expected = RegistryErrors.AssetAlreadyInRegistry.selector;
        }
        address module = isERC20 ? address(ERC20_PRIMARY_AM) : address(FLOOR_ERC1155_AM);
        (bool success,) = _call(
            this.addAsset.selector,
            OWNER,
            module,
            isERC20
                ? abi.encodeCall(ERC20PrimaryAM.addAsset, (asset, packSequence(asset, id, index)))
                : abi.encodeCall(FloorERC1155AM.addAsset, (asset, id, packSequence(asset, id, index))),
            expected
        );
        if (success) LEDGER.listAsset(module, asset, id, index);
    }

    function setOracles(uint256 assetSeed, uint256 sequenceSeed)
        external
        countCall(this.setOracles.selector)
        advanceBlock
    {
        (address asset, uint256 id) = _drawAsset(assetSeed, true);
        uint256 index = _nextSeed(sequenceSeed) % 2;
        bytes32 oracleSequence;
        if ((_nextSeed(sequenceSeed) >> 1) % ILLEGAL_ODDS != 0) oracleSequence = packSequence(asset, id, index);
        bool isWorking = LEDGER.isActive(asset, id);
        bool isBroken = oracleSequence == bytes32(0) || !LEDGER.isSequenceActive(LEDGER.getSequence(asset, id, index));

        bytes4 expected;
        if (!LEDGER.isListed(LEDGER.keyOf(asset, id))) expected = RegistryErrors.Min1Oracle.selector;
        else if (isWorking) expected = PrimaryAM.OracleStillActive.selector;
        else if (oracleSequence == bytes32(0)) expected = RegistryErrors.Min1Oracle.selector;
        else if (isBroken) expected = PrimaryAM.BadOracleSequence.selector;
        address module = LEDGER.moduleOf(asset);
        (bool success,) = _call(
            this.setOracles.selector,
            OWNER,
            module == address(0) ? address(ERC20_PRIMARY_AM) : module,
            abi.encodeCall(PrimaryAM.setOracles, (asset, id, oracleSequence)),
            expected
        );
        if (!success) return;

        LEDGER.setSequenceIndex(asset, id, index);
        ghostSequencesReplaced++;
        if (isWorking) ghostWorkingSequencesReplaced++;
        if (isBroken) ghostBrokenSequencesSet++;
    }

    function setSequencerUptimeOracle(uint256 seed)
        external
        countCall(this.setSequencerUptimeOracle.selector)
        advanceBlock
    {
        SequencerUptimeOracle sequencerUptimeOracle = new SequencerUptimeOracle();
        sequencerUptimeOracle.setLatestRoundData(0, vm.getBlockTimestamp());
        bool isReverting = _isIllegal(seed);
        sequencerUptimeOracle.setRevertsFlag(isReverting);

        bytes4 expected = isReverting ? RegistryErrors.OracleReverting.selector : bytes4(0);
        try SequencerUptimeOracle(LEDGER.sequencerUptimeOracle()).latestRoundData() {
            expected = RegistryErrors.OracleNotReverting.selector;
        } catch { }
        (bool success,) = _call(
            this.setSequencerUptimeOracle.selector,
            OWNER,
            address(REGISTRY),
            abi.encodeCall(RegistryL2.setSequencerUptimeOracle, (address(sequencerUptimeOracle))),
            expected
        );
        if (success) LEDGER.setSequencerUptimeOracle(address(sequencerUptimeOracle));
    }

    /* //////////////////////////////////////////////////////////////
                             VIEW FUNCTIONS
    ////////////////////////////////////////////////////////////// */

    function packSequence(address asset, uint256 id, uint256 index) public view returns (bytes32 oracleSequence) {
        OracleSequence memory sequence = LEDGER.getSequence(asset, id, index);
        uint80[] memory oracleIds = new uint80[](sequence.oracles.length);
        for (uint256 i; i < oracleIds.length; ++i) {
            oracleIds[i] = uint80(CHAINLINK_OM.oracleToOracleId(sequence.oracles[i]));
        }
        oracleSequence = BitPackingLib.pack(sequence.baseToQuoteAsset, oracleIds);
    }

    /* //////////////////////////////////////////////////////////////
                             HELPER FUNCTIONS
    ////////////////////////////////////////////////////////////// */

    function _drawAsset(uint256 seed, bool isListed) internal view returns (address asset, uint256 id) {
        if (!_isIllegal(seed)) {
            uint256 length = LEDGER.assetsLength();
            for (uint256 i; i < length; ++i) {
                uint256 index = (seed % length + i) % length;
                (asset, id) = (LEDGER.assets(index), LEDGER.assetIds(index));
                if (LEDGER.isListed(LEDGER.keyOf(asset, id)) == isListed && !LEDGER.isActive(asset, id)) {
                    return (asset, id);
                }
            }
        }
        (asset, id) = LEDGER.assetAt(seed);
    }
}
