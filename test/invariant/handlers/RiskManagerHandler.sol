/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { ActionData } from "../../../src/interfaces/IActionBase.sol";
import { BaseHandler } from "./BaseHandler.sol";
import { Ledger } from "./Ledger.sol";
import { PrimaryAM } from "../../../src/asset-modules/abstracts/AbstractPrimaryAM.sol";
import { RegistryL2 } from "../../../src/registries/RegistryL2.sol";
import { SequencerUptimeOracle } from "../../utils/mocks/oracles/SequencerUptimeOracle.sol";

/**
 * @notice Acts as the risk manager of the creditors.
 */
contract RiskManagerHandler is BaseHandler {
    /* //////////////////////////////////////////////////////////////
                                CONSTANTS
    ////////////////////////////////////////////////////////////// */

    uint256 internal constant ONE_4 = 10_000;

    /* //////////////////////////////////////////////////////////////
                                VARIABLES
    ////////////////////////////////////////////////////////////// */

    Ledger internal immutable LEDGER;
    RegistryL2 internal immutable REGISTRY;
    address internal immutable RISK_MANAGER;

    // The caps that were set at or below the exposure to the asset.
    uint256 public ghostCapsBelowExposure;

    // The hash of the parameters set last, per creditor and per creditor and asset.
    mapping(address creditor => bytes32 parameters) public ghostCreditorParameters;
    mapping(address creditor => mapping(bytes32 assetKey => bytes32 parameters)) public ghostAssetParameters;

    /* //////////////////////////////////////////////////////////////
                               CONSTRUCTOR
    ////////////////////////////////////////////////////////////// */

    constructor(Ledger ledger, address riskManager) {
        LEDGER = ledger;
        REGISTRY = ledger.REGISTRY();
        RISK_MANAGER = riskManager;
        for (uint256 i; i < ledger.creditorsLength(); ++i) {
            address creditor = ledger.creditors(i);
            ghostCreditorParameters[creditor] = getCreditorParameters(creditor);
            for (uint256 j; j < ledger.assetsLength(); ++j) {
                (address asset, uint256 id) = (ledger.assets(j), ledger.assetIds(j));
                if (ledger.moduleOf(asset) == address(0)) continue;
                ghostAssetParameters[creditor][ledger.keyOf(asset, id)] = getAssetParameters(creditor, asset, id);
            }
        }
    }

    /* //////////////////////////////////////////////////////////////
                                 ACTIONS
    ////////////////////////////////////////////////////////////// */

    function setRiskParameters(
        uint256 creditorSeed,
        uint256 accountSeed,
        uint256 gracePeriod,
        uint256 maxRecursiveCalls
    ) external countCall(this.setRiskParameters.selector) advanceBlock {
        address creditor = LEDGER.creditorAt(creditorSeed);
        uint256 minUsdValue = _drawMinUsdValue(accountSeed);
        gracePeriod = bound(gracePeriod, 0, _maxGracePeriod(gracePeriod));
        maxRecursiveCalls = _nextSeed(maxRecursiveCalls) % 8 == 0 ? 0 : bound(maxRecursiveCalls, 1, type(uint64).max);

        (bool success,) = _call(
            this.setRiskParameters.selector,
            RISK_MANAGER,
            address(REGISTRY),
            abi.encodeCall(
                RegistryL2.setRiskParameters,
                (creditor, uint128(minUsdValue), uint64(gracePeriod), uint64(maxRecursiveCalls))
            ),
            bytes4(0)
        );
        if (success) {
            ghostCreditorParameters[creditor] = keccak256(abi.encode(minUsdValue, gracePeriod, maxRecursiveCalls));
        }
    }

    function setRiskParametersOfPrimaryAsset(
        uint256 creditorSeed,
        uint256 assetSeed,
        uint256 maxExposure,
        uint256 collateralFactor,
        uint256 liquidationFactor
    ) external countCall(this.setRiskParametersOfPrimaryAsset.selector) advanceBlock {
        address creditor = LEDGER.creditorAt(creditorSeed);
        (address asset, uint256 id) = LEDGER.assetAt(assetSeed);
        bool isKnown = LEDGER.moduleOf(asset) != address(0);
        (uint256 exposure,) = isKnown ? LEDGER.getExposure(creditor, asset, id) : (0, 0);
        maxExposure =
            _isIllegal(maxExposure) ? bound(maxExposure, 0, exposure) : bound(maxExposure, exposure, type(uint112).max);
        {
            uint256 maxFactor = _isIllegal(liquidationFactor) ? type(uint16).max : ONE_4;
            liquidationFactor = bound(liquidationFactor, 0, maxFactor);
            collateralFactor = bound(collateralFactor, 0, maxFactor == ONE_4 ? liquidationFactor : maxFactor);
        }

        bytes memory callData = abi.encodeCall(
            RegistryL2.setRiskParametersOfPrimaryAsset,
            (creditor, asset, id, uint112(maxExposure), uint16(collateralFactor), uint16(liquidationFactor))
        );
        (bool success,) = _call(
            this.setRiskParametersOfPrimaryAsset.selector,
            RISK_MANAGER,
            address(REGISTRY),
            callData,
            isKnown ? _factorsRevert(collateralFactor, liquidationFactor) : EMPTY_REVERT
        );
        if (!success) return;

        ghostAssetParameters[creditor][LEDGER.keyOf(asset, id)] =
            keccak256(abi.encode(maxExposure, collateralFactor, liquidationFactor));
        if (maxExposure <= exposure) ghostCapsBelowExposure++;
    }

    /* //////////////////////////////////////////////////////////////
                             VIEW FUNCTIONS
    ////////////////////////////////////////////////////////////// */

    function getCreditorParameters(address creditor) public view returns (bytes32 parameters) {
        (uint128 minUsdValue, uint64 gracePeriod, uint64 maxRecursiveCalls) = REGISTRY.riskParams(creditor);
        parameters = keccak256(abi.encode(minUsdValue, gracePeriod, maxRecursiveCalls));
    }

    function getAssetParameters(address creditor, address asset, uint256 id) public view returns (bytes32 parameters) {
        (, uint112 maxExposure, uint16 collateralFactor, uint16 liquidationFactor) =
            PrimaryAM(LEDGER.moduleOf(asset)).riskParams(creditor, LEDGER.keyOf(asset, id));
        parameters = keccak256(abi.encode(maxExposure, collateralFactor, liquidationFactor));
    }

    /* //////////////////////////////////////////////////////////////
                             HELPER FUNCTIONS
    ////////////////////////////////////////////////////////////// */

    function _factorsRevert(uint256 collateralFactor, uint256 liquidationFactor)
        internal
        pure
        returns (bytes4 expected)
    {
        if (collateralFactor > ONE_4) return PrimaryAM.CollFactorNotInLimits.selector;
        if (liquidationFactor > ONE_4) return PrimaryAM.LiqFactorNotInLimits.selector;
        if (collateralFactor > liquidationFactor) return PrimaryAM.CollFactorExceedsLiqFactor.selector;
    }

    function _drawMinUsdValue(uint256 seed) internal view returns (uint256 minUsdValue) {
        if (_nextSeed(seed) % 2 == 0) return 0;
        ActionData memory held = LEDGER.getHoldings(LEDGER.accountAt(seed));
        if (held.assets.length == 0) return 0;
        uint256 index = _nextSeed(seed) % held.assets.length;
        minUsdValue = held.assetAmounts[index] * LEDGER.getRate(held.assets[index], held.assetIds[index])
            / LEDGER.unitOf(held.assets[index]);
        if (minUsdValue > type(uint128).max / 2) minUsdValue = type(uint128).max / 2;
        if ((_nextSeed(seed) >> 8) % 2 == 0) minUsdValue = bound(_nextSeed(seed), 0, 2 * minUsdValue);
    }

    function _maxGracePeriod(uint256 seed) internal view returns (uint256 maxGracePeriod) {
        maxGracePeriod = LEDGER.CUT_OFF_TIME();
        if (_isIllegal(seed)) return maxGracePeriod;
        try SequencerUptimeOracle(LEDGER.sequencerUptimeOracle()).latestRoundData() returns (
            uint80, int256, uint256 startedAt, uint256, uint80
        ) {
            uint256 upTime = vm.getBlockTimestamp() - startedAt;
            if (upTime < maxGracePeriod) maxGracePeriod = upTime;
        } catch { }
    }
}
