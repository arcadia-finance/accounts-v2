/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { AccountErrors, FactoryErrors, GuardianErrors, RegistryErrors } from "../../../src/libraries/Errors.sol";
import { AccountsGuard } from "../../../src/accounts/helpers/AccountsGuard.sol";
import { AccountsHandler } from "./AccountsHandler.sol";
import { AccountV5 } from "../../../src/accounts/AccountV5.sol";
import { ActionData } from "../../../src/interfaces/IActionBase.sol";
import { AssetModule } from "../../../src/asset-modules/abstracts/AbstractAM.sol";
import { ChainlinkOM } from "../../../src/oracle-modules/ChainlinkOM.sol";
import { ERC20PrimaryAM } from "../../../src/asset-modules/ERC20-Primaries/ERC20PrimaryAM.sol";
import { Factory } from "../../../src/Factory.sol";
import { Holdings } from "../libraries/Holdings.sol";
import { Ledger, Regime } from "./Ledger.sol";
import { PrimaryAM } from "../../../src/asset-modules/abstracts/AbstractPrimaryAM.sol";
import { RegistryL2 } from "../../../src/registries/RegistryL2.sol";

/**
 * @notice Calls the functions behind a role without having it, and the functions of the accounts of others.
 */
contract StrangerHandler is AccountsHandler {
    /* //////////////////////////////////////////////////////////////
                                VARIABLES
    ////////////////////////////////////////////////////////////// */

    ChainlinkOM internal immutable CHAINLINK_OM;
    ERC20PrimaryAM internal immutable ERC20_PRIMARY_AM;
    address internal immutable STRANGER;

    // The calls of a stranger, and those that went through.
    uint256 public ghostStrangerCalls;
    uint256 public ghostStrangerSuccesses;

    /* //////////////////////////////////////////////////////////////
                               CONSTRUCTOR
    ////////////////////////////////////////////////////////////// */

    constructor(
        Ledger ledger,
        address actionTarget,
        ChainlinkOM chainlinkOM,
        ERC20PrimaryAM erc20PrimaryAM,
        address stranger
    ) AccountsHandler(ledger, actionTarget) {
        CHAINLINK_OM = chainlinkOM;
        ERC20_PRIMARY_AM = erc20PrimaryAM;
        STRANGER = stranger;
    }

    /* //////////////////////////////////////////////////////////////
                                 ACTIONS
    ////////////////////////////////////////////////////////////// */

    function callAccountAsOwner(uint256 accountSeed, uint256 callerSeed)
        external
        countCall(this.callAccountAsOwner.selector)
        advanceBlock
    {
        address account = LEDGER.accountIn(Regime.Version5, accountSeed);
        if (account == address(0)) return;
        address caller = _drawCaller(callerSeed, account);
        ActionData memory held = LEDGER.getHoldings(account);
        address creditor = LEDGER.creditorAt(callerSeed);
        bytes4 expected = AccountErrors.OnlyOwner.selector;

        _refuse(
            caller,
            account,
            abi.encodeCall(AccountV5.withdraw, (held.assets, held.assetIds, held.assetAmounts)),
            expected
        );
        _refuse(
            caller,
            account,
            abi.encodeCall(AccountV5.deposit, (held.assets, held.assetIds, held.assetAmounts)),
            expected
        );
        _refuse(caller, account, abi.encodeCall(AccountV5.skim, (address(0), 0, 0)), expected);
        _refuse(caller, account, abi.encodeCall(AccountV5.setNumeraire, (LEDGER.assets(0))), expected);
        _refuse(caller, account, abi.encodeCall(AccountV5.openMarginAccount, (creditor)), expected);
        _refuse(caller, account, abi.encodeCall(AccountV5.closeMarginAccount, ()), expected);
        address[] memory assetManagers = new address[](1);
        assetManagers[0] = caller;
        bool[] memory statuses = new bool[](1);
        statuses[0] = true;
        _refuse(
            caller,
            account,
            abi.encodeCall(AccountV5.setAssetManagers, (assetManagers, statuses, new bytes[](1))),
            expected
        );
        _refuse(
            caller,
            account,
            abi.encodeCall(
                AccountV5.setMerklOperators, (assetManagers, statuses, new bytes[](1), caller, new address[](0))
            ),
            expected
        );
        _refuse(caller, account, abi.encodeCall(AccountV5.removeMerklOperator, (caller)), expected);
    }

    function callAccountAsRole(uint256 accountSeed, uint256 callerSeed)
        external
        countCall(this.callAccountAsRole.selector)
        advanceBlock
    {
        address account = LEDGER.accountIn(Regime.Version5, accountSeed);
        if (account == address(0)) return;
        address caller = _drawCaller(callerSeed, account);
        ActionData memory held = LEDGER.getHoldings(account);
        ActionData memory none = Holdings.create(0);
        bytes memory actionData = _encodeAction(held, none, abi.encode(none, new address[](0), new bytes[](0)));
        bytes4 expected = _actionRevert(account);

        _refuse(
            caller,
            account,
            abi.encodeCall(AccountV5.flashAction, (ACTION_TARGET, actionData)),
            _errorOf("A: Only Asset Manager")
        );
        _refuse(
            caller,
            account,
            abi.encodeCall(AccountV5.flashActionByCreditor, ("", ACTION_TARGET, actionData)),
            expected == bytes4(0) ? AccountErrors.OnlyCreditor.selector : expected
        );
        expected = AccountErrors.OnlyCreditor.selector;
        _refuse(caller, account, abi.encodeCall(AccountV5.increaseOpenPosition, (0)), expected);
        expected = AccountErrors.OnlyLiquidator.selector;
        _refuse(caller, account, abi.encodeCall(AccountV5.startLiquidation, (caller)), expected);
        _refuse(
            caller,
            account,
            abi.encodeCall(AccountV5.auctionBid, (held.assets, held.assetIds, held.assetAmounts, caller)),
            expected
        );
        _refuse(caller, account, abi.encodeCall(AccountV5.auctionBoughtIn, (caller)), expected);
        _refuse(caller, account, abi.encodeCall(AccountV5.endAuction, ()), expected);
        expected = AccountErrors.OnlyFactory.selector;
        _refuse(
            caller, account, abi.encodeCall(AccountV5.initialize, (caller, address(REGISTRY), address(0))), expected
        );
        _refuse(caller, account, abi.encodeCall(AccountV5.transferOwnership, (caller)), expected);
        _refuse(caller, account, abi.encodeCall(AccountV5.upgradeAccount, (caller, address(REGISTRY), 4, "")), expected);
    }

    function callFactory(uint256 accountSeed, uint256 callerSeed)
        external
        countCall(this.callFactory.selector)
        advanceBlock
    {
        address account = LEDGER.accountAt(accountSeed);
        address caller = _drawCaller(callerSeed, account);
        address owner = FACTORY.ownerOfAccount(account);
        address target = address(FACTORY);
        uint256 id = FACTORY.accountIndex(account);

        _refuse(
            caller,
            target,
            abi.encodeCall(Factory.upgradeAccountVersion, (account, 4, new bytes32[](0))),
            FactoryErrors.OnlyAccountOwner.selector
        );
        bytes4 expected = _errorOf("NOT_AUTHORIZED");
        _refuse(caller, target, abi.encodeWithSignature("approve(address,uint256)", caller, id), expected);
        if (LEDGER.inAuctionOf(account)) {
            expected = AccountErrors.AccountInAuction.selector;
        } else if (vm.getBlockTimestamp() <= LEDGER.actionTimestampOf(account) + COOL_DOWN_PERIOD) {
            expected = AccountErrors.CoolDownPeriodNotPassed.selector;
        }
        _refuse(
            caller,
            target,
            abi.encodeWithSignature("transferFrom(address,address,uint256)", owner, caller, id),
            expected
        );
        _refuse(
            caller,
            target,
            abi.encodeWithSignature("safeTransferFrom(address,address,address)", owner, caller, account),
            expected
        );
        _refuse(
            caller, target, abi.encodeCall(Factory.safeTransferAccount, (owner)), FactoryErrors.OnlyAccount.selector
        );
        _refuse(caller, target, abi.encodeWithSignature("pause()"), GuardianErrors.OnlyGuardian.selector);

        expected = _errorOf("UNAUTHORIZED");
        _refuse(caller, target, abi.encodeWithSignature("unpause(bool)", false), expected);
        _refuse(caller, target, abi.encodeCall(Factory.blockAccountVersion, (5)), expected);
        _refuse(
            caller,
            target,
            abi.encodeCall(Factory.setNewAccountInfo, (address(REGISTRY), caller, bytes32(uint256(1)), "")),
            expected
        );
        _refuse(caller, target, abi.encodeCall(Factory.setBaseURI, ("uri")), expected);
        _refuseOwnership(caller, target);
    }

    function callRegistry(uint256 creditorSeed, uint256 callerSeed)
        external
        countCall(this.callRegistry.selector)
        advanceBlock
    {
        address caller = _drawCaller(callerSeed, address(0));
        address creditor = LEDGER.creditorAt(creditorSeed);
        address asset = LEDGER.assets(0);
        address target = address(REGISTRY);

        bytes4 expected = _errorOf("UNAUTHORIZED");
        _refuse(caller, target, abi.encodeWithSignature("unpause(bool,bool)", false, false), expected);
        _refuse(caller, target, abi.encodeCall(RegistryL2.addAssetModule, (caller)), expected);
        _refuse(caller, target, abi.encodeCall(RegistryL2.addOracleModule, (caller)), expected);
        _refuse(caller, target, abi.encodeCall(RegistryL2.setSequencerUptimeOracle, (caller)), expected);
        _refuseOwnership(caller, target);
        _refuse(caller, target, abi.encodeWithSignature("pause()"), GuardianErrors.OnlyGuardian.selector);

        expected = RegistryErrors.Unauthorized.selector;
        _refuse(caller, target, abi.encodeCall(RegistryL2.setRiskParameters, (creditor, 0, 0, 0)), expected);
        _refuse(
            caller,
            target,
            abi.encodeCall(RegistryL2.setRiskParametersOfPrimaryAsset, (creditor, asset, 0, type(uint112).max, 1, 1)),
            expected
        );
        _refuse(
            caller, target, abi.encodeCall(RegistryL2.setRiskParametersOfDerivedAM, (creditor, caller, 0, 0)), expected
        );

        expected = RegistryErrors.OnlyAssetModule.selector;
        _refuse(caller, target, abi.encodeCall(RegistryL2.addAsset, (1, caller)), expected);
        _refuse(
            caller,
            target,
            abi.encodeCall(
                RegistryL2.getUsdValueExposureToUnderlyingAssetAfterDeposit, (creditor, asset, 0, 1, int256(1))
            ),
            expected
        );
        _refuse(
            caller,
            target,
            abi.encodeCall(
                RegistryL2.getUsdValueExposureToUnderlyingAssetAfterWithdrawal, (creditor, asset, 0, 0, -int256(1))
            ),
            expected
        );
        _refuse(caller, target, abi.encodeCall(RegistryL2.addOracle, ()), RegistryErrors.OnlyOracleModule.selector);

        ActionData memory data = Holdings.create(1);
        Holdings.set(data, 0, asset, 0, 1);
        _refuse(
            caller,
            target,
            abi.encodeCall(RegistryL2.batchProcessDeposit, (creditor, data.assets, data.assetIds, data.assetAmounts)),
            REGISTRY.depositPaused() ? GuardianErrors.FunctionIsPaused.selector : RegistryErrors.OnlyAccount.selector
        );
        _refuse(
            caller,
            target,
            abi.encodeCall(
                RegistryL2.batchProcessWithdrawal, (creditor, data.assets, data.assetIds, data.assetAmounts)
            ),
            REGISTRY.withdrawPaused() ? GuardianErrors.FunctionIsPaused.selector : RegistryErrors.OnlyAccount.selector
        );
    }

    function callModules(uint256 creditorSeed, uint256 callerSeed)
        external
        countCall(this.callModules.selector)
        advanceBlock
    {
        address caller = _drawCaller(callerSeed, address(0));
        address creditor = LEDGER.creditorAt(creditorSeed);
        address asset = LEDGER.assets(0);
        address target = address(ERC20_PRIMARY_AM);

        bytes4 expected = AssetModule.OnlyRegistry.selector;
        _refuse(
            caller,
            target,
            abi.encodeCall(PrimaryAM.setRiskParameters, (creditor, asset, 0, type(uint112).max, 1, 1)),
            expected
        );
        _refuse(caller, target, abi.encodeCall(PrimaryAM.processDirectDeposit, (creditor, asset, 0, 1)), expected);
        _refuse(caller, target, abi.encodeCall(PrimaryAM.processDirectWithdrawal, (creditor, asset, 0, 1)), expected);
        _refuse(
            caller,
            target,
            abi.encodeCall(PrimaryAM.processIndirectDeposit, (creditor, asset, 0, 1, int256(1))),
            expected
        );
        _refuse(
            caller,
            target,
            abi.encodeCall(PrimaryAM.processIndirectWithdrawal, (creditor, asset, 0, 0, -int256(1))),
            expected
        );

        expected = _errorOf("UNAUTHORIZED");
        _refuse(caller, target, abi.encodeCall(ERC20PrimaryAM.addAsset, (caller, bytes32(0))), expected);
        _refuse(caller, target, abi.encodeCall(PrimaryAM.setOracles, (asset, 0, bytes32(0))), expected);
        _refuse(caller, target, abi.encodeWithSignature("transferOwnership(address)", caller), expected);
        target = address(CHAINLINK_OM);
        _refuse(caller, target, abi.encodeCall(ChainlinkOM.addOracle, (caller, "BASE", "USD", 1)), expected);
        _refuse(caller, target, abi.encodeWithSignature("transferOwnership(address)", caller), expected);
    }

    function callAccountsGuard(uint256 callerSeed) external countCall(this.callAccountsGuard.selector) advanceBlock {
        address caller = _drawCaller(callerSeed, address(0));
        address target = address(ACCOUNTS_GUARD);

        bytes4 expected = AccountsGuard.OnlyAccount.selector;
        _refuse(caller, target, abi.encodeCall(AccountsGuard.lock, (false)), expected);
        _refuse(caller, target, abi.encodeCall(AccountsGuard.unLock, ()), expected);
        _refuse(caller, target, abi.encodeCall(AccountsGuard.pause, ()), AccountsGuard.OnlyGuardian.selector);
        _refuse(caller, target, abi.encodeCall(AccountsGuard.setPauseFlag, (true)), _errorOf("UNAUTHORIZED"));
        _refuseOwnership(caller, target);
    }

    /* //////////////////////////////////////////////////////////////
                             HELPER FUNCTIONS
    ////////////////////////////////////////////////////////////// */

    function _drawCaller(uint256 seed, address account) internal view returns (address caller) {
        caller = STRANGER;
        if (_nextSeed(seed) % 2 == 0) return caller;
        address owner = LEDGER.ownerAt(seed);
        if (account != address(0) && FACTORY.ownerOfAccount(account) != owner) caller = owner;
    }

    function _refuse(address caller, address target, bytes memory data, bytes4 expected) internal {
        (bool success,) = _call(bytes4(data), caller, target, data, expected);
        ghostStrangerCalls++;
        if (success) ghostStrangerSuccesses++;
    }

    function _refuseOwnership(address caller, address target) internal {
        bytes4 expected = _errorOf("UNAUTHORIZED");
        _refuse(caller, target, abi.encodeWithSignature("changeGuardian(address)", caller), expected);
        _refuse(caller, target, abi.encodeWithSignature("transferOwnership(address)", caller), expected);
    }
}
