/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { AccountsGuardExtension } from "../../utils/extensions/AccountsGuardExtension.sol";
import { ActionData } from "../../../src/interfaces/IActionBase.sol";
import { ArcadiaOracle } from "../../utils/mocks/oracles/ArcadiaOracle.sol";
import { CommonBase } from "../../../lib/forge-std/src/Base.sol";
import { CreditorMock } from "../../utils/mocks/creditors/CreditorMock.sol";
import { ERC20Mock } from "../../utils/mocks/tokens/ERC20Mock.sol";
import { Factory } from "../../../src/Factory.sol";
import { Holdings } from "../libraries/Holdings.sol";
import { PrimaryAM } from "../../../src/asset-modules/abstracts/AbstractPrimaryAM.sol";
import { RegistryL2 } from "../../../src/registries/RegistryL2.sol";
import { SequencerUptimeOracle } from "../../utils/mocks/oracles/SequencerUptimeOracle.sol";
import { StdUtils } from "../../../lib/forge-std/src/StdUtils.sol";

enum Regime {
    ApprovedCreditor,
    Creditor,
    InAuction,
    Liquidatable,
    NoCreditor,
    NoOpenPosition,
    OpenPosition,
    Version4,
    Version5
}

struct OracleSequence {
    bool[] baseToQuoteAsset;
    address[] oracles;
}

/**
 * @notice Keeps the record of what the handlers did, and the value of it at the prices of the oracles.
 */
contract Ledger is CommonBase, StdUtils {
    using Holdings for ActionData;

    /* //////////////////////////////////////////////////////////////
                                CONSTANTS
    ////////////////////////////////////////////////////////////// */

    uint256 public constant ASSET_LIMIT = 15;
    uint256 public constant CUT_OFF_TIME = 2 days;
    uint256 public constant MAX_ERC721_ID = 999;

    /* //////////////////////////////////////////////////////////////
                                VARIABLES
    ////////////////////////////////////////////////////////////// */

    AccountsGuardExtension public immutable ACCOUNTS_GUARD;
    Factory public immutable FACTORY;
    uint256 public immutable MAX_AMOUNT;
    uint256 public immutable MAX_RATE;
    RegistryL2 public immutable REGISTRY;

    uint256 public nextTokenId;
    address public sequencerUptimeOracle;

    address[] public accounts;
    address[] public assetManagers;
    address[] public creditors;
    address[] public oracles;
    address[] public owners;

    address[] public assets;
    uint256[] public assetIds;

    mapping(address oracle => uint256 rate) public rateOf;
    mapping(address asset => address assetModule) public moduleOf;
    mapping(address asset => uint256 assetType) public typeOf;
    mapping(bytes32 assetKey => bool listed) public isListed;
    mapping(bytes32 assetKey => OracleSequence[] sequences) internal sequencesOf;
    mapping(bytes32 assetKey => uint256 index) public sequenceIndexOf;

    mapping(address account => uint256 timestamp) public actionTimestampOf;
    mapping(address account => address creditor) public creditorOf;
    mapping(address account => bool inAuction) public inAuctionOf;
    mapping(address account => address numeraire) public numeraireOf;
    mapping(address account => address owner) public ownerOf;
    mapping(address account => uint256 version) public versionOf;
    mapping(address account => mapping(address owner => address creditor)) public approvedCreditorOf;
    mapping(address account => mapping(address owner => mapping(address assetManager => bool set))) public
        isAssetManager;

    mapping(address account => ActionData held) internal holdings;
    mapping(address account => ActionData held) internal surplus;

    /* //////////////////////////////////////////////////////////////
                               CONSTRUCTOR
    ////////////////////////////////////////////////////////////// */

    constructor(
        AccountsGuardExtension accountsGuard,
        Factory factory,
        RegistryL2 registry,
        address sequencerUptimeOracle_,
        address[] memory owners_,
        address[] memory creditors_,
        address[] memory assetManagers_
    ) {
        ACCOUNTS_GUARD = accountsGuard;
        FACTORY = factory;
        REGISTRY = registry;
        sequencerUptimeOracle = sequencerUptimeOracle_;
        owners = owners_;
        creditors = creditors_;
        assetManagers = assetManagers_;
        MAX_AMOUNT = type(uint112).max >> (112 / (owners_.length + 1));
        MAX_RATE = type(uint256).max / 1e18 / 1e4 / ASSET_LIMIT / MAX_AMOUNT;
    }

    /* //////////////////////////////////////////////////////////////
                                 RECORDS
    ////////////////////////////////////////////////////////////// */

    function addAccount(address account, uint256 version, address owner, address creditor) external {
        accounts.push(account);
        versionOf[account] = version;
        ownerOf[account] = owner;
        setCreditor(account, creditor);
    }

    function addAsset(address asset, uint256 id, uint256 assetType, OracleSequence[] calldata sequences) external {
        assets.push(asset);
        assetIds.push(id);
        typeOf[asset] = assetType;
        for (uint256 i; i < sequences.length; ++i) {
            sequencesOf[keyOf(asset, id)].push(sequences[i]);
        }
    }

    function listAsset(address assetModule, address asset, uint256 id, uint256 sequenceIndex) external {
        moduleOf[asset] = assetModule;
        isListed[keyOf(asset, id)] = true;
        sequenceIndexOf[keyOf(asset, id)] = sequenceIndex;
    }

    function setSequenceIndex(address asset, uint256 id, uint256 sequenceIndex) external {
        sequenceIndexOf[keyOf(asset, id)] = sequenceIndex;
    }

    function addOracle(address oracle, uint256 rate) external {
        oracles.push(oracle);
        rateOf[oracle] = rate;
    }

    function setRate(address oracle, uint256 rate) external {
        rateOf[oracle] = rate;
    }

    function setSequencerUptimeOracle(address sequencerUptimeOracle_) external {
        sequencerUptimeOracle = sequencerUptimeOracle_;
    }

    function setCreditor(address account, address creditor) public {
        creditorOf[account] = creditor;
        if (creditor != address(0)) numeraireOf[account] = CreditorMock(creditor).numeraire();
    }

    function setActionTimestamp(address account) external {
        actionTimestampOf[account] = vm.getBlockTimestamp();
    }

    function setInAuction(address account, bool inAuction) external {
        inAuctionOf[account] = inAuction;
    }

    function setNumeraire(address account, address numeraire) external {
        numeraireOf[account] = numeraire;
    }

    function setOwner(address account, address owner) external {
        ownerOf[account] = owner;
    }

    function setApprovedCreditor(address account, address owner, address creditor) external {
        approvedCreditorOf[account][owner] = creditor;
    }

    function setAssetManager(address account, address owner, address assetManager, bool status) external {
        isAssetManager[account][owner][assetManager] = status;
    }

    function setHoldings(address account, ActionData memory held) external {
        holdings[account] = held.compact();
    }

    function setSurplus(address account, ActionData memory held) external {
        surplus[account] = held.compact();
    }

    function upgradeAccount(address account, uint256 version) external {
        versionOf[account] = version;
        if (version != 4) return;
        numeraireOf[account] = address(0);
        surplus[account] = getSurplus(account).join(getHoldings(account));
        holdings[account] = Holdings.create(0);
    }

    function useTokenId() external returns (uint256 tokenId) {
        tokenId = nextTokenId++;
    }

    /* //////////////////////////////////////////////////////////////
                             VIEW FUNCTIONS
    ////////////////////////////////////////////////////////////// */

    function accountsLength() external view returns (uint256 length) {
        length = accounts.length;
    }

    function assetManagersLength() external view returns (uint256 length) {
        length = assetManagers.length;
    }

    function assetsLength() external view returns (uint256 length) {
        length = assets.length;
    }

    function creditorsLength() external view returns (uint256 length) {
        length = creditors.length;
    }

    function oraclesLength() external view returns (uint256 length) {
        length = oracles.length;
    }

    function ownersLength() external view returns (uint256 length) {
        length = owners.length;
    }

    function accountAt(uint256 seed) external view returns (address account) {
        account = accounts[bound(seed, 0, accounts.length - 1)];
    }

    function accountIn(Regime regime, uint256 seed) external view returns (address account) {
        uint256 start = bound(seed, 0, accounts.length - 1);
        for (uint256 i; i < accounts.length; ++i) {
            account = accounts[(start + i) % accounts.length];
            if (isIn(regime, account)) return account;
        }
        return address(0);
    }

    function assetAt(uint256 seed) external view returns (address asset, uint256 id) {
        uint256 index = bound(seed, 0, assets.length - 1);
        asset = assets[index];
        id = assetIds[index];
    }

    function assetManagerAt(uint256 seed) external view returns (address assetManager) {
        assetManager = assetManagers[bound(seed, 0, assetManagers.length - 1)];
    }

    function creditorAt(uint256 seed) external view returns (address creditor) {
        creditor = creditors[bound(seed, 0, creditors.length - 1)];
    }

    function oracleAt(uint256 seed) external view returns (address oracle) {
        oracle = oracles[bound(seed, 0, oracles.length - 1)];
    }

    function ownerAt(uint256 seed) external view returns (address owner) {
        owner = owners[bound(seed, 0, owners.length - 1)];
    }

    function getHoldings(address account) public view returns (ActionData memory held) {
        held = holdings[account];
    }

    function getSurplus(address account) public view returns (ActionData memory held) {
        held = surplus[account];
    }

    function getSequence(address asset, uint256 id, uint256 index)
        public
        view
        returns (OracleSequence memory sequence)
    {
        sequence = sequencesOf[keyOf(asset, id)][index];
    }

    function keyOf(address asset, uint256 id) public view returns (bytes32 assetKey) {
        assetKey = bytes32((typeOf[asset] == 3 ? id << 160 : 0) | uint160(asset));
    }

    function isAllowed(address asset, uint256 id) external view returns (bool allowed) {
        allowed = isListed[keyOf(asset, id)] && (typeOf[asset] != 2 || id <= MAX_ERC721_ID);
    }

    function maxAmountOf(address owner) external view returns (uint256 maxAmount) {
        uint256 index;
        while (index < owners.length - 1 && owners[index] != owner) ++index;
        maxAmount = type(uint112).max >> (112 / (owners.length + 1) * (index + 1));
    }

    function getExposure(address creditor, address asset, uint256 id)
        external
        view
        returns (uint256 exposure, uint256 maxExposure)
    {
        (exposure, maxExposure,,) = PrimaryAM(moduleOf[asset]).riskParams(creditor, keyOf(asset, id));
    }

    function getOpenPosition(address account) public view returns (uint256 openPosition) {
        address creditor = creditorOf[account];
        if (creditor != address(0)) openPosition = CreditorMock(creditor).getOpenPosition(account);
    }

    function getMinimumMargin(address account) public view returns (uint256 minimumMargin) {
        address creditor = creditorOf[account];
        if (creditor != address(0)) minimumMargin = CreditorMock(creditor).minimumMargin();
    }

    function isIn(Regime regime, address account) public view returns (bool isInRegime) {
        if (regime == Regime.Version4) return versionOf[account] == 4;
        if (versionOf[account] != 5) return false;
        if (regime == Regime.Version5) return true;
        if (regime == Regime.InAuction) return inAuctionOf[account];

        address creditor = creditorOf[account];
        if (regime == Regime.ApprovedCreditor) {
            address approvedCreditor = approvedCreditorOf[account][ownerOf[account]];
            return approvedCreditor != address(0) && approvedCreditor != creditor;
        }
        if (creditor == address(0)) return regime == Regime.NoCreditor;
        if (regime == Regime.Creditor) return true;

        uint256 openPosition = getOpenPosition(account);
        if (regime == Regime.NoOpenPosition) return openPosition == 0;
        if (openPosition == 0 || regime == Regime.NoCreditor) return false;
        if (regime == Regime.OpenPosition) return true;

        ActionData memory held = getHoldings(account);
        if (!isPriced(creditor, numeraireOf[account], held)) return false;
        (, uint256 liquidationValue,) = getValues(creditor, numeraireOf[account], held);
        isInRegime = liquidationValue < openPosition + getMinimumMargin(account);
    }

    /* //////////////////////////////////////////////////////////////
                                VALUATION
    ////////////////////////////////////////////////////////////// */

    function isSequencerDown(address creditor) public view returns (bool isDown) {
        (, uint64 gracePeriod,) = REGISTRY.riskParams(creditor);
        try SequencerUptimeOracle(sequencerUptimeOracle).latestRoundData() returns (
            uint80, int256 answer, uint256 startedAt, uint256, uint80
        ) {
            isDown = answer == 1 || vm.getBlockTimestamp() < startedAt + gracePeriod;
        } catch { }
    }

    function isOracleActive(address oracle) public view returns (bool active) {
        try ArcadiaOracle(oracle).latestRoundData() returns (
            uint80 roundId, int256 answer, uint256, uint256 updatedAt, uint80
        ) {
            uint256 timestamp = vm.getBlockTimestamp();
            active = roundId > 0 && answer >= 0 && updatedAt <= timestamp && timestamp < updatedAt + CUT_OFF_TIME;
        } catch { }
    }

    function isActive(address asset, uint256 id) public view returns (bool active) {
        active = isListed[keyOf(asset, id)]
            && isSequenceActive(sequencesOf[keyOf(asset, id)][sequenceIndexOf[keyOf(asset, id)]]);
    }

    function isSequenceActive(OracleSequence memory sequence) public view returns (bool active) {
        active = true;
        for (uint256 i; i < sequence.oracles.length; ++i) {
            if (!isOracleActive(sequence.oracles[i])) active = false;
        }
    }

    function isPriced(address creditor, address numeraire, ActionData memory held) public view returns (bool priced) {
        if (isSequencerDown(creditor)) return false;
        for (uint256 i; i < held.assets.length; ++i) {
            if (held.assetAmounts[i] > 0 && !isActive(held.assets[i], held.assetIds[i])) return false;
        }
        priced = numeraire == address(0) || (isActive(numeraire, 0) && getRate(numeraire, 0) > 0);
    }

    function areRatesInRange() external view returns (bool inRange) {
        for (uint256 i; i < assets.length; ++i) {
            OracleSequence[] memory sequences = sequencesOf[keyOf(assets[i], assetIds[i])];
            for (uint256 j; j < sequences.length; ++j) {
                for (uint256 k; k < sequences[j].oracles.length; ++k) {
                    if (!sequences[j].baseToQuoteAsset[k] && rateOf[sequences[j].oracles[k]] == 0) return false;
                }
                if (getSequenceRate(sequences[j]) > MAX_RATE) return false;
            }
        }
        inRange = true;
    }

    function getRate(address asset, uint256 id) public view returns (uint256 rate) {
        rate = getSequenceRate(sequencesOf[keyOf(asset, id)][sequenceIndexOf[keyOf(asset, id)]]);
    }

    function getSequenceRate(OracleSequence memory sequence) public view returns (uint256 rate) {
        rate = 1e18;
        for (uint256 i; i < sequence.oracles.length; ++i) {
            uint256 oracleRate = rateOf[sequence.oracles[i]];
            rate = sequence.baseToQuoteAsset[i] ? rate * oracleRate / 1e18 : rate * 1e18 / oracleRate;
        }
    }

    function getUsdValue(address creditor, address asset, uint256 id, uint256 amount)
        public
        view
        returns (uint256 usdValue)
    {
        (uint128 minUsdValue,,) = REGISTRY.riskParams(creditor);
        usdValue = amount * getRate(asset, id) / unitOf(asset);
        usdValue = usdValue > minUsdValue ? usdValue - minUsdValue : 0;
    }

    function getValues(address creditor, address numeraire, ActionData memory held)
        public
        view
        returns (uint256 collateralValue, uint256 liquidationValue, uint256 totalValue)
    {
        for (uint256 i; i < held.assets.length; ++i) {
            if (held.assetAmounts[i] == 0) continue;
            address asset = held.assets[i];
            uint256 usdValue = getUsdValue(creditor, asset, held.assetIds[i], held.assetAmounts[i]);
            (,, uint16 collateralFactor, uint16 liquidationFactor) =
                PrimaryAM(moduleOf[asset]).riskParams(creditor, keyOf(asset, held.assetIds[i]));
            collateralValue += usdValue * collateralFactor;
            liquidationValue += usdValue * liquidationFactor;
            totalValue += usdValue;
        }
        collateralValue = toNumeraire(numeraire, collateralValue / 1e4);
        liquidationValue = toNumeraire(numeraire, liquidationValue / 1e4);
        totalValue = toNumeraire(numeraire, totalValue);
    }

    function toNumeraire(address numeraire, uint256 usdValue) public view returns (uint256 value) {
        value =
            numeraire == address(0) ? usdValue : usdValue * 1e18 / (1e18 * getRate(numeraire, 0) / unitOf(numeraire));
    }

    function unitOf(address asset) public view returns (uint256 unit) {
        if (asset == address(0)) return 1e18;
        unit = typeOf[asset] == 1 ? 10 ** ERC20Mock(asset).decimals() : 1;
    }
}
