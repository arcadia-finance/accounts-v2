/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { AccountErrors, GuardianErrors, RegistryErrors } from "../../src/libraries/Errors.sol";
import { AccountsGuard } from "../../src/accounts/helpers/AccountsGuard.sol";
import { AccountV5 } from "../../src/accounts/AccountV5.sol";
import { ActionData } from "../../src/interfaces/IActionBase.sol";
import { Constants } from "../utils/Constants.sol";
import { CreditorMock } from "../utils/mocks/creditors/CreditorMock.sol";
import { ERC20Mock } from "../utils/mocks/tokens/ERC20Mock.sol";
import { ERC721Mock } from "../utils/mocks/tokens/ERC721Mock.sol";
import { ERC1155Mock } from "../utils/mocks/tokens/ERC1155Mock.sol";
import { Holdings } from "./libraries/Holdings.sol";
import { Invariant_Test } from "./Invariant.t.sol";
import { PrimaryAM } from "../../src/asset-modules/abstracts/AbstractPrimaryAM.sol";
import { Regime } from "./handlers/Ledger.sol";

/**
 * @notice Invariant tests for contract "AccountV5" with the registry and the exposures of its creditors.
 */
contract AccountV5_Invariant_Test is Invariant_Test {
    using Holdings for ActionData;

    /* //////////////////////////////////////////////////////////////
                                 PROBES
    ////////////////////////////////////////////////////////////// */

    function testFuzz_Success_probe_LiquidationFromStartToEnd(uint256 seed, address initiator, bool isRepaid) public {
        // Given: An account in auction.
        address account_ = givenAuction(seed, initiator);
        uint256 index = indexOf(account_);

        // When: Its owner withdraws.
        accountOwnerHandler.withdraw(index, seed);

        // Then: The withdrawal is refused.
        assertTrue(AccountV5(account_).inAuction());
        assertEq(
            accountOwnerHandler.revertsByReason(
                accountOwnerHandler.withdraw.selector, AccountErrors.AccountInAuction.selector
            ),
            1
        );
        assertInvariants();

        // When: Assets are sold, the account is bought in and the auction ends.
        while (liquidatorHandler.successes(liquidatorHandler.auctionBid.selector) == 0) {
            seed = nextSeed(seed);
            liquidatorHandler.auctionBid(index, seed, seed, seed);
        }
        while (liquidatorHandler.successes(liquidatorHandler.auctionBoughtIn.selector) == 0) {
            seed = nextSeed(seed);
            liquidatorHandler.auctionBoughtIn(index, seed);
        }
        assertInvariants();
        liquidatorHandler.endAuction(index, isRepaid);

        // Then: The account is out of the auction.
        assertFalse(AccountV5(account_).inAuction());
        assertEq(liquidatorHandler.successes(liquidatorHandler.endAuction.selector), 1);
        assertInvariants();
    }

    function testFuzz_Success_probe_RefinancingByAnApprovedCreditor(uint256 seed) public {
        // Given: An account with a creditor.
        address account_ = ledger.accountIn(Regime.Creditor, seed);
        address creditor;

        // When: Its creditor lends, and the creditors its owner approves run flash actions.
        while (creditorHandler.ghostRefinancedPositions() == 0) {
            seed = nextSeed(seed);
            creditor = ledger.creditorOf(account_);
            creditorHandler.increaseOpenPosition(indexOf(account_), seed);
            accountOwnerHandler.setApprovedCreditor(indexOf(account_), seed, seed);
            creditorHandler.flashActionByCreditor(indexOf(account_), seed, seed, seed);
        }

        // Then: The account moved to another creditor, the open position at the first is repaid.
        assertNotEq(AccountV5(account_).creditor(), creditor);
        assertEq(AccountV5(account_).approvedCreditor(AccountV5(account_).owner()), address(0));
        assertEq(CreditorMock(creditor).getOpenPosition(account_), 0);
        assertGt(creditorHandler.ghostHealthChecks(), 0);
        assertGt(creditorHandler.ghostCapChecks(), 0);
        assertInvariants();
    }

    function testFuzz_Success_probe_MarginAccountAtAnotherCreditor(uint256 seed) public {
        // Given: An account with a creditor and a repaid open position.
        address account_ = ledger.accountIn(Regime.OpenPosition, seed);
        address creditor = ledger.creditorOf(account_);
        creditorHandler.repay(indexOf(account_), type(uint256).max);

        // When: Its owner opens a margin account at another creditor.
        while (ledger.creditorOf(account_) == creditor) {
            seed = nextSeed(seed);
            accountOwnerHandler.openMarginAccount(indexOf(account_), seed);
        }

        // Then: The account has the other creditor.
        assertNotEq(AccountV5(account_).creditor(), creditor);
        assertInvariants();
    }

    function testFuzz_Success_probe_TransferAfterTheCoolDown(uint256 seed) public {
        // Given: An account whose asset manager acts for its owner.
        address account_ = ledger.accountAt(seed);
        address owner = ledger.ownerOf(account_);
        for (uint256 i; i < ledger.assetManagersLength(); ++i) {
            accountOwnerHandler.setAssetManager(indexOf(account_), i, true);
        }

        // And: The other owners removed the asset managers for themselves.
        for (uint256 i; i < ledger.ownersLength(); ++i) {
            if (ledger.owners(i) != owner) accountOwnerHandler.removeAssetManager(indexOf(account_), i, seed);
        }
        while (accountOwnerHandler.ghostManagerActions() == 0) {
            seed = nextSeed(seed);
            accountOwnerHandler.flashAction(indexOf(account_), seed, seed);
        }

        // When: The owner transfers the account right after an action, and later.
        bytes4 selector = accountOwnerHandler.transferAccount.selector;
        while (accountOwnerHandler.revertsByReason(selector, AccountErrors.CoolDownPeriodNotPassed.selector) == 0) {
            seed = nextSeed(seed);
            accountOwnerHandler.skim(indexOf(account_), seed, seed);
            accountOwnerHandler.transferAccount(indexOf(account_), seed, seed);
        }
        while (ledger.ownerOf(account_) == owner) {
            seed = nextSeed(seed);
            accountOwnerHandler.transferAccount(indexOf(account_), seed, seed);
        }

        // Then: The account has a new owner.
        assertGt(accountOwnerHandler.successes(selector), 0);
        assertNotEq(AccountV5(account_).owner(), owner);

        // And: The asset managers of the earlier owner are refused.
        bytes4 reason = bytes4(keccak256(abi.encodeWithSignature("Error(string)", "A: Only Asset Manager")));
        uint256 refused = accountOwnerHandler.revertsByReason(accountOwnerHandler.flashAction.selector, reason);
        while (accountOwnerHandler.revertsByReason(accountOwnerHandler.flashAction.selector, reason) == refused) {
            seed = nextSeed(seed);
            accountOwnerHandler.flashAction(indexOf(account_), seed, seed);
        }
        assertInvariants();
    }

    function testFuzz_Success_probe_WithdrawalAboveALoweredCap(uint256 seed) public {
        // Given: An account with a creditor and a repaid open position.
        address account_ = ledger.accountIn(Regime.OpenPosition, seed);
        creditorHandler.repay(indexOf(account_), type(uint256).max);

        // And: The caps are at or below the exposures.
        for (uint256 i; i < ledger.assetsLength(); ++i) {
            if (ledger.moduleOf(ledger.assets(i)) == address(0)) continue;
            uint256 lowered = riskManagerHandler.ghostCapsBelowExposure();
            while (riskManagerHandler.ghostCapsBelowExposure() == lowered) {
                seed = nextSeed(seed);
                riskManagerHandler.setRiskParametersOfPrimaryAsset(creditorIndexOf(account_), i, seed, seed, seed);
            }
        }

        // When: The owner withdraws, and closes the margin account.
        while (accountOwnerHandler.ghostWithdrawalsAboveCap() == 0) {
            seed = nextSeed(seed);
            accountOwnerHandler.withdraw(indexOf(account_), seed);
        }
        assertInvariants();
        while (ledger.creditorOf(account_) != address(0)) {
            seed = nextSeed(seed);
            accountOwnerHandler.closeMarginAccount(indexOf(account_));
        }

        // Then: Neither is refused.
        assertEq(accountOwnerHandler.reverts(accountOwnerHandler.closeMarginAccount.selector), 0);
        assertInvariants();
    }

    function testFuzz_Success_probe_SequencerDowntime(uint256 seed, uint256 gracePeriod) public {
        // Given: Accounts with and without an open position, and a grace period of the creditor.
        address account_ = ledger.accountIn(Regime.OpenPosition, seed);
        address creditor = ledger.creditorOf(account_);
        uint256 indexWithoutPosition = indexOf(ledger.accountIn(Regime.NoCreditor, seed));
        riskManagerHandler.setRiskParameters(creditorIndexOf(account_), seed, gracePeriod, type(uint256).max);

        // When: The sequencer goes down.
        while (!ledger.isSequencerDown(address(0))) {
            seed = nextSeed(seed);
            oracleHandler.setSequencerStatus(seed);
            protocolOwnerHandler.setSequencerUptimeOracle(seed);
        }

        // Then: The account with an open position is not valued.
        liquidatorHandler.startLiquidation(indexOf(account_), address(0));
        assertEq(
            liquidatorHandler.revertsByReason(
                liquidatorHandler.startLiquidation.selector, RegistryErrors.SequencerDown.selector
            ),
            1
        );

        // And: The account without one deposits and withdraws.
        while (accountOwnerHandler.ghostMovedWhileDown() < 2) {
            seed = nextSeed(seed);
            accountOwnerHandler.deposit(indexWithoutPosition, seed);
            accountOwnerHandler.withdraw(indexWithoutPosition, seed);
        }
        assertInvariants();

        // When: The sequencer is up for longer than the grace period.
        while (ledger.isSequencerDown(address(0))) {
            seed = nextSeed(seed);
            oracleHandler.setSequencerStatus(seed);
        }
        assertInvariants();
        while (ledger.isSequencerDown(creditor)) {
            seed = nextSeed(seed);
            oracleHandler.passTime(seed);
        }
        oracleHandler.postRounds();

        // Then: The account is valued again.
        liquidatorHandler.startLiquidation(indexOf(account_), address(0));
        assertEq(
            liquidatorHandler.revertsByReason(
                liquidatorHandler.startLiquidation.selector, RegistryErrors.SequencerDown.selector
            ),
            1
        );
        assertInvariants();
    }

    function testFuzz_Success_probe_PauseOfTheRegistry(uint256 seed, address caller) public {
        // Given: A pause of the registry.
        address account_ = ledger.accountIn(Regime.NoCreditor, seed);
        uint256 pauseSeed = seed - seed % 8 + 5;
        protocolOwnerHandler.pauseRegistry(pauseSeed, seed, seed);
        assertEq(protocolOwnerHandler.ghostRegistryPauses(), 1);

        // When: The owner of an account withdraws and closes, and the guardian pauses again.
        bytes4 selector = accountOwnerHandler.withdraw.selector;
        accountOwnerHandler.withdraw(indexOf(account_), seed);
        protocolOwnerHandler.pauseRegistry(pauseSeed, seed, seed);

        // Then: Both are refused.
        assertEq(accountOwnerHandler.revertsByReason(selector, GuardianErrors.FunctionIsPaused.selector), 1);
        assertEq(protocolOwnerHandler.reverts(protocolOwnerHandler.pauseRegistry.selector), 1);
        assertInvariants();

        // When: Anyone opens withdrawals again, and the guardian pauses.
        while (protocolOwnerHandler.ghostReopened() == 0) {
            seed = nextSeed(seed);
            protocolOwnerHandler.reopenWithdrawals(seed, caller);
        }
        protocolOwnerHandler.pauseRegistry(pauseSeed, seed, seed);

        // Then: The pause is refused, and assets leave the account.
        assertEq(protocolOwnerHandler.reverts(protocolOwnerHandler.pauseRegistry.selector), 2);
        assertTrue(registry.depositPaused());
        uint256 withdrawals = accountOwnerHandler.successes(selector);
        while (accountOwnerHandler.successes(selector) == withdrawals) {
            seed = nextSeed(seed);
            accountOwnerHandler.withdraw(indexOf(account_), seed);
        }
        assertInvariants();
    }

    function testFuzz_Success_probe_PauseOfTheAccounts(uint256 seed) public {
        // Given: A pause of the accounts.
        address account_ = ledger.accountIn(Regime.OpenPosition, seed);
        protocolOwnerHandler.pauseAccounts(seed - seed % 8 + 5);
        assertTrue(accountsGuard.paused());

        // When: The account deposits and borrows, and withdraws.
        uint256 deposits = accountOwnerHandler.successes(accountOwnerHandler.deposit.selector);
        accountOwnerHandler.deposit(indexOf(account_), seed);
        creditorHandler.increaseOpenPosition(indexOf(account_), seed);
        while (accountOwnerHandler.ghostOpenWhilePaused() == 0) {
            seed = nextSeed(seed);
            accountOwnerHandler.withdraw(indexOf(account_), seed);
        }

        // Then: Only the withdrawal goes through.
        assertEq(accountOwnerHandler.successes(accountOwnerHandler.deposit.selector), deposits);
        assertEq(
            accountOwnerHandler.revertsByReason(accountOwnerHandler.deposit.selector, AccountsGuard.Paused.selector), 1
        );
        assertEq(
            creditorHandler.revertsByReason(
                creditorHandler.increaseOpenPosition.selector, AccountsGuard.Paused.selector
            ),
            1
        );
        assertInvariants();
    }

    function testFuzz_Success_probe_FifteenAssets(uint256 seed) public {
        // Given: An account.
        address account_ = ledger.accountAt(seed);
        uint256 index = indexOf(account_);

        // When: Its owner deposits until it is full, and once more.
        while (ledger.getHoldings(account_).assets.length < ledger.ASSET_LIMIT()) {
            seed = nextSeed(seed);
            accountOwnerHandler.deposit(index, seed);
        }
        assertEq(getStoredAssets(account_).assets.length, ledger.ASSET_LIMIT());
        assertGt(accountOwnerHandler.ghostValuedDeposits(), 0);
        assertInvariants();
        bytes4 selector = accountOwnerHandler.deposit.selector;
        uint256 refused = accountOwnerHandler.revertsByReason(selector, AccountErrors.TooManyAssets.selector);
        while (accountOwnerHandler.revertsByReason(selector, AccountErrors.TooManyAssets.selector) == refused) {
            seed = nextSeed(seed);
            accountOwnerHandler.deposit(index, seed);
        }

        // Then: The account stores as many assets as before.
        assertEq(getStoredAssets(account_).assets.length, ledger.ASSET_LIMIT());

        // And: Its assets can leave.
        while (ledger.getHoldings(account_).assets.length == ledger.ASSET_LIMIT()) {
            seed = nextSeed(seed);
            accountOwnerHandler.withdraw(index, seed);
        }
        assertInvariants();
    }

    function testFuzz_Success_probe_SeveralIdsOfAnERC1155(uint256 seed) public {
        // Given: An account without an open position that holds two ids of an ERC1155.
        address account_ = ledger.accountAt(seed);
        creditorHandler.repay(indexOf(account_), type(uint256).max);
        AccountV5 accountV5 = AccountV5(account_);
        address asset = address(mockERC1155.sft1);
        while (accountV5.erc1155Balances(asset, 1) == 0 || accountV5.erc1155Balances(asset, 2) == 0) {
            seed = nextSeed(seed);
            accountOwnerHandler.deposit(indexOf(account_), seed);
            accountOwnerHandler.withdraw(indexOf(account_), seed);
        }
        assertInvariants();

        // When: One of them leaves.
        while ((accountV5.erc1155Balances(asset, 1) == 0) == (accountV5.erc1155Balances(asset, 2) == 0)) {
            seed = nextSeed(seed);
            accountOwnerHandler.deposit(indexOf(account_), seed);
            accountOwnerHandler.withdraw(indexOf(account_), seed);
        }

        // Then: The other one stays.
        assertInvariants();
    }

    function testFuzz_Success_probe_CallsOfAStranger(uint256 seed, uint256 callerSeed) public {
        // When: A stranger calls the accounts and the protocol contracts.
        strangerHandler.callAccountAsOwner(seed, callerSeed);
        strangerHandler.callAccountAsRole(seed, callerSeed);
        strangerHandler.callFactory(seed, callerSeed);
        strangerHandler.callRegistry(seed, callerSeed);
        strangerHandler.callModules(seed, callerSeed);
        strangerHandler.callAccountsGuard(callerSeed);

        // Then: Every call is refused.
        assertGt(strangerHandler.ghostStrangerCalls(), 0);
        assertInvariants();
    }

    function testFuzz_Success_probe_ReplacedOracleSequence(uint256 seed) public {
        // When: An oracle breaks and the owner replaces a sequence that reads it.
        while (protocolOwnerHandler.ghostSequencesReplaced() == 0) {
            seed = nextSeed(seed);
            oracleHandler.postRounds();
            oracleHandler.breakRound(seed, seed);
            protocolOwnerHandler.setOracles(seed, seed);
        }

        // Then: A sequence that works is not replaced.
        while (
            protocolOwnerHandler.revertsByReason(
                    protocolOwnerHandler.setOracles.selector, PrimaryAM.OracleStillActive.selector
                ) == 0
        ) {
            seed = nextSeed(seed);
            oracleHandler.postRounds();
            protocolOwnerHandler.setOracles(seed, seed);
        }
        assertInvariants();
    }

    /* //////////////////////////////////////////////////////////////
                                ACCOUNTS
    ////////////////////////////////////////////////////////////// */

    function invariant_assetLimit() public view {
        for (uint256 i; i < ledger.accountsLength(); ++i) {
            address account_ = ledger.accounts(i);
            if (!ledger.isIn(Regime.Version5, account_)) continue;
            assertLe(getStoredAssets(account_).assets.length, ledger.ASSET_LIMIT());
        }
    }

    function invariant_storedOnce() public view {
        for (uint256 i; i < ledger.accountsLength(); ++i) {
            address account_ = ledger.accounts(i);
            if (!ledger.isIn(Regime.Version5, account_)) continue;

            ActionData memory stored = getStoredAssets(account_);
            assertEq(stored.compact().assets.length, stored.assets.length);
            for (uint256 j; j < ledger.assetsLength(); ++j) {
                (address asset, uint256 id) = (ledger.assets(j), ledger.assetIds(j));
                uint256 assetType = ledger.typeOf(asset);
                if (assetType == 1) assertEq(AccountV5(account_).erc20Balances(asset), stored.amountOf(asset, 0));
                if (assetType == 3) {
                    assertEq(AccountV5(account_).erc1155Balances(asset, id), stored.amountOf(asset, id));
                }
            }
        }
    }

    function invariant_custody() public view {
        for (uint256 i; i < ledger.accountsLength(); ++i) {
            address account_ = ledger.accounts(i);
            ActionData memory held = ledger.getHoldings(account_);
            if (ledger.isIn(Regime.Version5, account_)) {
                // And: The stored balances are what was deposited and not withdrawn or sold.
                ActionData memory stored = getStoredAssets(account_);
                assertEq(stored.assets.length, held.assets.length);
                for (uint256 j; j < stored.assets.length; ++j) {
                    assertEq(stored.assetAmounts[j], held.amountOf(stored.assets[j], stored.assetIds[j]));
                }
            }

            // And: The balances are the stored ones plus what was sent straight to the account.
            held = held.join(ledger.getSurplus(account_));
            assertEq(account_.balance, held.amountOf(address(0), 0));
            for (uint256 j; j < ledger.assetsLength(); ++j) {
                (address asset, uint256 id) = (ledger.assets(j), ledger.assetIds(j));
                uint256 assetType = ledger.typeOf(asset);
                if (assetType == 1) assertEq(ERC20Mock(asset).balanceOf(account_), held.amountOf(asset, id));
                if (assetType == 3) assertEq(ERC1155Mock(asset).balanceOf(account_, id), held.amountOf(asset, id));
            }
            for (uint256 j; j < held.assets.length; ++j) {
                if (ledger.typeOf(held.assets[j]) != 2) continue;
                assertEq(ERC721Mock(held.assets[j]).ownerOf(held.assetIds[j]), account_);
            }
        }
    }

    function invariant_oneOwner() public view {
        for (uint256 i; i < ledger.accountsLength(); ++i) {
            address account_ = ledger.accounts(i);
            assertEq(AccountV5(account_).owner(), factory.ownerOfAccount(account_));
        }
    }

    function invariant_noPositionWithoutACreditor() public view {
        for (uint256 i; i < ledger.accountsLength(); ++i) {
            AccountV5 account_ = AccountV5(ledger.accounts(i));
            if (account_.creditor() != address(0)) continue;
            assertEq(account_.liquidator(), address(0));
            assertEq(account_.minimumMargin(), 0);
            assertFalse(account_.inAuction());
        }
    }

    function invariant_healthyAfterEveryAction() public view {
        for (uint256 i; i < accountsHandlers.length; ++i) {
            assertEq(accountsHandlers[i].ghostUnhealthyAfterAction(), 0);
        }
        assertEq(accountOwnerHandler.ghostCollateralLowered(), 0);
    }

    function invariant_frozenInAuction() public view {
        for (uint256 i; i < ledger.accountsLength(); ++i) {
            address account_ = ledger.accounts(i);
            if (!AccountV5(account_).inAuction()) continue;
            assertEq(liquidatorHandler.getState(account_), liquidatorHandler.ghostAuctionState(account_));
        }
    }

    function invariant_coolDown() public view {
        for (uint256 i; i < ledger.accountsLength(); ++i) {
            address account_ = ledger.accounts(i);
            assertEq(AccountV5(account_).lastActionTimestamp(), ledger.actionTimestampOf(account_));
        }
        assertEq(accountOwnerHandler.ghostTransfersInCoolDown(), 0);
        assertEq(accountOwnerHandler.ghostTransfersInAuction(), 0);
    }

    function invariant_managersFollowTheOwner() public view {
        assertEq(accountOwnerHandler.ghostUnsetManagerActions(), 0);
    }

    function invariant_guardReleased() public view {
        for (uint256 i; i < accountsHandlers.length; ++i) {
            assertEq(accountsHandlers[i].ghostGuardHeld(), 0);
        }
    }

    function invariant_paused() public view {
        for (uint256 i; i < accountsHandlers.length; ++i) {
            assertEq(accountsHandlers[i].ghostActionsWhilePaused(), 0);
            assertEq(accountsHandlers[i].ghostRefusedWhilePaused(), 0);
        }
    }

    /* //////////////////////////////////////////////////////////////
                          REGISTRY AND EXPOSURES
    ////////////////////////////////////////////////////////////// */

    function invariant_exposureIsWhatAccountsHold() public view {
        for (uint256 i; i < ledger.creditorsLength(); ++i) {
            address creditor = ledger.creditors(i);
            ActionData memory held = Holdings.create(0);
            for (uint256 j; j < ledger.accountsLength(); ++j) {
                if (ledger.creditorOf(ledger.accounts(j)) != creditor) continue;
                ActionData memory data = ledger.getHoldings(ledger.accounts(j));
                for (uint256 k; k < data.assets.length; ++k) {
                    if (ledger.typeOf(data.assets[k]) == 2) data.assetIds[k] = 0;
                }
                held = held.join(data);
            }
            for (uint256 j; j < ledger.assetsLength(); ++j) {
                (address asset, uint256 id) = (ledger.assets(j), ledger.assetIds(j));
                if (ledger.moduleOf(asset) == address(0)) continue;
                (uint256 exposure,) = ledger.getExposure(creditor, asset, id);
                assertEq(exposure, held.amountOf(asset, id));
            }
        }
    }

    function invariant_caps() public view {
        for (uint256 i; i < accountsHandlers.length; ++i) {
            assertEq(accountsHandlers[i].ghostCapsExceeded(), 0);
        }
    }

    function invariant_withdrawalsNeverBlockedByCaps() public view {
        for (uint256 i; i < accountsHandlers.length; ++i) {
            assertEq(accountsHandlers[i].ghostWithdrawalsBlockedByCap(), 0);
        }
    }

    function invariant_factors() public view {
        for (uint256 i; i < ledger.creditorsLength(); ++i) {
            for (uint256 j; j < ledger.assetsLength(); ++j) {
                address asset = ledger.assets(j);
                if (ledger.moduleOf(asset) == address(0)) continue;
                (,, uint16 collateralFactor, uint16 liquidationFactor) = PrimaryAM(ledger.moduleOf(asset))
                    .riskParams(ledger.creditors(i), ledger.keyOf(asset, ledger.assetIds(j)));
                assertLe(collateralFactor, liquidationFactor);
                assertLe(liquidationFactor, 1e4);
            }
        }
    }

    function invariant_orderOfValues() public view {
        for (uint256 i; i < ledger.accountsLength(); ++i) {
            address account_ = ledger.accounts(i);
            if (!ledger.isIn(Regime.Version5, account_)) continue;
            assertOrderOfValues(account_, address(0));
            assertOrderOfValues(account_, ledger.numeraireOf(account_));
            for (uint256 j; j < ledger.creditorsLength(); ++j) {
                assertOrderOfValues(account_, CreditorMock(ledger.creditors(j)).numeraire());
            }
        }
    }

    function invariant_sumOfParts() public view {
        for (uint256 i; i < ledger.accountsLength(); ++i) {
            address account_ = ledger.accounts(i);
            address creditor = ledger.creditorOf(account_);
            ActionData memory held = ledger.getHoldings(account_);
            if (!ledger.isIn(Regime.Version5, account_) || !ledger.isPriced(creditor, address(0), held)) continue;

            uint256 usdValue;
            for (uint256 j; j < held.assets.length; ++j) {
                usdValue += ledger.getUsdValue(creditor, held.assets[j], held.assetIds[j], held.assetAmounts[j]);
            }
            assertEq(AccountV5(account_).getAccountValue(address(0)), usdValue);
        }
    }

    function invariant_appendOnly() public view {
        for (uint256 i; i < ledger.assetsLength(); ++i) {
            address asset = ledger.assets(i);
            address assetModule = ledger.moduleOf(asset);
            assertEq(registry.inRegistry(asset), assetModule != address(0));
            assertEq(registry.isAllowed(asset, ledger.assetIds(i)), ledger.isAllowed(asset, ledger.assetIds(i)));
            if (assetModule == address(0)) continue;

            (uint96 assetType, address registeredModule) = registry.assetToAssetInformation(asset);
            assertEq(assetType, ledger.typeOf(asset));
            assertEq(registeredModule, assetModule);
            assertTrue(registry.isAssetModule(assetModule));
        }
        for (uint256 i; i < ledger.oraclesLength(); ++i) {
            uint256 oracleId = chainlinkOM.oracleToOracleId(ledger.oracles(i));
            (,, address oracle) = chainlinkOM.oracleInformation(oracleId);
            assertEq(oracle, ledger.oracles(i));
            assertEq(registry.oracleToOracleModule(oracleId), address(chainlinkOM));
        }
        assertTrue(registry.isOracleModule(address(chainlinkOM)));
    }

    function invariant_workingSequence() public view {
        for (uint256 i; i < ledger.assetsLength(); ++i) {
            (address asset, uint256 id) = (ledger.assets(i), ledger.assetIds(i));
            bytes32 assetKey = ledger.keyOf(asset, id);
            if (!ledger.isListed(assetKey)) continue;
            (, bytes32 oracleSequence) = PrimaryAM(ledger.moduleOf(asset)).assetToInformation(assetKey);
            assertEq(oracleSequence, protocolOwnerHandler.packSequence(asset, id, ledger.sequenceIndexOf(assetKey)));
        }
        assertEq(protocolOwnerHandler.ghostWorkingSequencesReplaced(), 0);
        assertEq(protocolOwnerHandler.ghostBrokenSequencesSet(), 0);
    }

    function invariant_withdrawalsReopen() public view {
        assertEq(protocolOwnerHandler.ghostEarlyPauses(), 0);
        assertEq(protocolOwnerHandler.ghostReopeningsRefused(), 0);
    }

    function invariant_sequencer() public view {
        for (uint256 i; i < ledger.accountsLength(); ++i) {
            address account_ = ledger.accounts(i);
            if (!ledger.isIn(Regime.Version5, account_)) continue;
            if (!ledger.isSequencerDown(ledger.creditorOf(account_))) continue;
            assertSequencerDown(account_, abi.encodeCall(AccountV5.getCollateralValue, ()));
            assertSequencerDown(account_, abi.encodeCall(AccountV5.getLiquidationValue, ()));
            assertSequencerDown(account_, abi.encodeCall(AccountV5.getAccountValue, (address(0))));
        }
        for (uint256 i; i < accountsHandlers.length; ++i) {
            assertEq(accountsHandlers[i].ghostValuedWhileDown(), 0);
            assertEq(accountsHandlers[i].ghostStoppedWhileDown(), 0);
        }
    }

    /* //////////////////////////////////////////////////////////////
                              AUTHORISATION
    ////////////////////////////////////////////////////////////// */

    function invariant_roles() public view {
        assertEq(strangerHandler.ghostStrangerSuccesses(), 0);

        // And: The values of an account are those its owner, creditor and liquidator left.
        for (uint256 i; i < ledger.accountsLength(); ++i) {
            AccountV5 account_ = AccountV5(ledger.accounts(i));
            address creditor = ledger.creditorOf(address(account_));
            assertEq(account_.owner(), ledger.ownerOf(address(account_)));
            assertEq(account_.creditor(), creditor);
            assertEq(account_.numeraire(), ledger.numeraireOf(address(account_)));
            assertEq(account_.inAuction(), ledger.inAuctionOf(address(account_)));
            assertEq(account_.liquidator(), creditor == address(0) ? address(0) : Constants.LIQUIDATOR);
            assertEq(account_.minimumMargin(), ledger.getMinimumMargin(address(account_)));
            for (uint256 j; j < ledger.ownersLength(); ++j) {
                address owner = ledger.owners(j);
                assertEq(account_.approvedCreditor(owner), ledger.approvedCreditorOf(address(account_), owner));
                for (uint256 k; k < ledger.assetManagersLength(); ++k) {
                    address manager = ledger.assetManagers(k);
                    assertEq(
                        account_.isAssetManager(owner, manager),
                        ledger.isAssetManager(address(account_), owner, manager)
                    );
                }
            }
        }

        // And: The flags and parameters are those the owner, guardian and risk manager set.
        assertEq(factory.createPaused(), protocolOwnerHandler.ghostCreatePaused());
        assertEq(accountsGuard.paused(), protocolOwnerHandler.ghostAccountsPaused());
        assertEq(registry.withdrawPaused(), protocolOwnerHandler.ghostWithdrawPaused());
        assertEq(registry.depositPaused(), protocolOwnerHandler.ghostDepositPaused());
        assertEq(registry.pauseTimestamp(), protocolOwnerHandler.ghostPauseTimestamp());
        assertEq(registry.getSequencerUptimeOracle(), ledger.sequencerUptimeOracle());
        assertRoleHolders(factory.owner(), factory.guardian());
        assertRoleHolders(registry.owner(), registry.guardian());
        assertRoleHolders(accountsGuard.owner(), accountsGuard.guardian());
        for (uint256 i; i < ledger.creditorsLength(); ++i) {
            address creditor = ledger.creditors(i);
            assertEq(
                riskManagerHandler.getCreditorParameters(creditor), riskManagerHandler.ghostCreditorParameters(creditor)
            );
            for (uint256 j; j < ledger.assetsLength(); ++j) {
                (address asset, uint256 id) = (ledger.assets(j), ledger.assetIds(j));
                bytes32 parameters = riskManagerHandler.ghostAssetParameters(creditor, ledger.keyOf(asset, id));
                if (parameters == bytes32(0)) continue;
                assertEq(riskManagerHandler.getAssetParameters(creditor, asset, id), parameters);
            }
        }
    }

    /* //////////////////////////////////////////////////////////////
                             HELPER FUNCTIONS
    ////////////////////////////////////////////////////////////// */

    function assertInvariants() internal view {
        invariant_assetLimit();
        invariant_storedOnce();
        invariant_custody();
        invariant_oneOwner();
        invariant_noPositionWithoutACreditor();
        invariant_healthyAfterEveryAction();
        invariant_frozenInAuction();
        invariant_coolDown();
        invariant_managersFollowTheOwner();
        invariant_guardReleased();
        invariant_paused();
        invariant_exposureIsWhatAccountsHold();
        invariant_caps();
        invariant_withdrawalsNeverBlockedByCaps();
        invariant_factors();
        invariant_orderOfValues();
        invariant_sumOfParts();
        invariant_appendOnly();
        invariant_workingSequence();
        invariant_withdrawalsReopen();
        invariant_sequencer();
        invariant_roles();
        invariant_revertsOnlyForExpectedReasons();
    }

    function assertOrderOfValues(address account_, address numeraire) internal view {
        address creditor = ledger.creditorOf(account_);
        ActionData memory held = ledger.getHoldings(account_);
        if (!ledger.isPriced(creditor, numeraire, held)) return;

        ActionData memory stored = getStoredAssets(account_);
        uint256 collateralValue =
            registry.getCollateralValue(numeraire, creditor, stored.assets, stored.assetIds, stored.assetAmounts);
        uint256 liquidationValue =
            registry.getLiquidationValue(numeraire, creditor, stored.assets, stored.assetIds, stored.assetAmounts);
        uint256 totalValue =
            registry.getTotalValue(numeraire, creditor, stored.assets, stored.assetIds, stored.assetAmounts);
        assertLe(collateralValue, liquidationValue);
        assertLe(liquidationValue, totalValue);

        // And: They are the values at the prices of the oracles.
        (uint256 expectedCollateralValue, uint256 expectedLiquidationValue, uint256 expectedTotalValue) =
            ledger.getValues(creditor, numeraire, held);
        assertEq(collateralValue, expectedCollateralValue);
        assertEq(liquidationValue, expectedLiquidationValue);
        assertEq(totalValue, expectedTotalValue);
    }

    function assertSequencerDown(address account_, bytes memory data) internal view {
        (bool success, bytes memory result) = account_.staticcall(data);
        assertFalse(success);
        assertEq(bytes4(result), RegistryErrors.SequencerDown.selector);
    }

    function assertRoleHolders(address owner, address guardian) internal view {
        assertEq(owner, users.owner);
        assertEq(guardian, users.guardian);
    }

    function getStoredAssets(address account_) internal view returns (ActionData memory stored) {
        (stored.assets, stored.assetIds, stored.assetAmounts) = AccountV5(account_).generateAssetData();
    }
}
