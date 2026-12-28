/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { DerivedAM } from "../../../src/asset-modules/abstracts/AbstractDerivedAM.sol";
import { Pool, PositionLedger, Protocol } from "./PositionLedger.sol";
import { RegistryL2 } from "../../../src/registries/RegistryL2.sol";
import { RiskManagerHandler } from "./RiskManagerHandler.sol";
import { UniswapV4HooksRegistry } from "../../../src/asset-modules/UniswapV4/UniswapV4HooksRegistry.sol";

/**
 * @notice Acts as the risk manager of the creditors, for the primary assets and for the protocols of positions.
 */
contract ProtocolRiskManagerHandler is RiskManagerHandler {
    /* //////////////////////////////////////////////////////////////
                                VARIABLES
    ////////////////////////////////////////////////////////////// */

    UniswapV4HooksRegistry internal immutable HOOKS_REGISTRY;
    PositionLedger internal immutable POSITION_LEDGER;

    // The limits that were set at or below the exposure to the protocol.
    uint256 public ghostProtocolCapsBelowExposure;

    /* //////////////////////////////////////////////////////////////
                               CONSTRUCTOR
    ////////////////////////////////////////////////////////////// */

    constructor(PositionLedger ledger, UniswapV4HooksRegistry hooksRegistry, address riskManager)
        RiskManagerHandler(ledger, riskManager)
    {
        POSITION_LEDGER = ledger;
        HOOKS_REGISTRY = hooksRegistry;
    }

    /* //////////////////////////////////////////////////////////////
                                 ACTIONS
    ////////////////////////////////////////////////////////////// */

    function setRiskParametersOfDerivedAM(
        uint256 creditorSeed,
        uint256 poolSeed,
        uint256 maxUsdExposure,
        uint256 riskFactor
    ) external countCall(this.setRiskParametersOfDerivedAM.selector) advanceBlock {
        address creditor = LEDGER.creditorAt(creditorSeed);
        Pool memory pool = POSITION_LEDGER.getPool(poolSeed % POSITION_LEDGER.poolsLength());
        if (pool.protocol == Protocol.PrimaryAsset) return;
        (uint112 usdExposure,,) = DerivedAM(pool.assetModule).riskParams(creditor);
        maxUsdExposure = _isIllegal(maxUsdExposure)
            ? bound(maxUsdExposure, 0, usdExposure)
            : bound(maxUsdExposure, usdExposure, type(uint112).max);
        riskFactor = bound(riskFactor, 0, _isIllegal(riskFactor) ? type(uint16).max : ONE_4);

        bytes memory data = abi.encodeCall(
            RegistryL2.setRiskParametersOfDerivedAM,
            (creditor, pool.assetModule, uint112(maxUsdExposure), uint16(riskFactor))
        );
        (bool success,) = _call(
            this.setRiskParametersOfDerivedAM.selector,
            RISK_MANAGER,
            pool.protocol == Protocol.UniswapV4 ? address(HOOKS_REGISTRY) : address(REGISTRY),
            data,
            riskFactor > ONE_4 ? DerivedAM.RiskFactorNotInLimits.selector : bytes4(0)
        );
        if (success && maxUsdExposure <= usdExposure) ghostProtocolCapsBelowExposure++;
    }
}
