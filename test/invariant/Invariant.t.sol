/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { AccountOwnerHandler } from "./handlers/AccountOwnerHandler.sol";
import { AccountsHandler } from "./handlers/AccountsHandler.sol";
import { ActionTarget } from "./mocks/ActionTarget.sol";
import { ArcadiaOracle } from "../utils/mocks/oracles/ArcadiaOracle.sol";
import { BadERC721TokenReceiver } from "../utils/mocks/BadERC721TokenReceiver.sol";
import { BaseHandler } from "./handlers/BaseHandler.sol";
import { BaseInvariant_Test } from "./BaseInvariant.t.sol";
import { BitPackingLib } from "../../src/libraries/BitPackingLib.sol";
import { Constants } from "../utils/Constants.sol";
import { CreditorHandler } from "./handlers/CreditorHandler.sol";
import { DonorHandler } from "./handlers/DonorHandler.sol";
import { Ledger, OracleSequence, Regime } from "./handlers/Ledger.sol";
import { LiquidatorHandler } from "./handlers/LiquidatorHandler.sol";
import { OracleHandler } from "./handlers/OracleHandler.sol";
import { ProtocolOwnerHandler } from "./handlers/ProtocolOwnerHandler.sol";
import { RiskManagerHandler } from "./handlers/RiskManagerHandler.sol";
import { StrangerHandler } from "./handlers/StrangerHandler.sol";

/**
 * @notice Common logic needed by all invariant tests with accounts.
 */
abstract contract Invariant_Test is BaseInvariant_Test {
    /* //////////////////////////////////////////////////////////////
                                CONSTANTS
    ////////////////////////////////////////////////////////////// */

    uint256 internal constant INITIAL_ACCOUNTS = 8;

    /* //////////////////////////////////////////////////////////////
                                VARIABLES
    ////////////////////////////////////////////////////////////// */

    ArcadiaOracle internal usdToStable1;
    ArcadiaOracle internal usdToStable2;
    ArcadiaOracle internal usdToToken1;
    ArcadiaOracle internal usdToToken2;
    ArcadiaOracle internal usdToToken4;

    /* //////////////////////////////////////////////////////////////
                             TEST CONTRACTS
    ////////////////////////////////////////////////////////////// */

    Ledger internal ledger;
    AccountOwnerHandler internal accountOwnerHandler;
    CreditorHandler internal creditorHandler;
    DonorHandler internal donorHandler;
    LiquidatorHandler internal liquidatorHandler;
    OracleHandler internal oracleHandler;
    ProtocolOwnerHandler internal protocolOwnerHandler;
    RiskManagerHandler internal riskManagerHandler;
    StrangerHandler internal strangerHandler;

    AccountsHandler[] internal accountsHandlers;

    /* //////////////////////////////////////////////////////////////
                                  SETUP
    ////////////////////////////////////////////////////////////// */

    function setUp() public virtual override {
        super.setUp();
        setProtocolState();
        deployLedger();
        deployHandlers();
        targetHandlers();
        setAccountState();
    }

    function setProtocolState() internal {
        // A guardian and liquidators, a second oracle per token, factors and ids for all assets.
        creditorUsd.setLiquidator(Constants.LIQUIDATOR);
        creditorToken1.setLiquidator(Constants.LIQUIDATOR);

        usdToStable1 = initMockedOracle("USD / STABLE1", 1e18);
        usdToStable2 = initMockedOracle("USD / STABLE2", 1e18);
        usdToToken1 = initMockedOracle("USD / TOKEN1", int256(1e36 / toRate(mockOracles.token1ToUsd)));
        usdToToken2 = initMockedOracle("USD / TOKEN2", int256(1e36 / toRate(mockOracles.token2ToUsd)));
        usdToToken4 = initMockedOracle("USD / TOKEN4", int256(1e36 / toRate(mockOracles.token4ToUsd)));

        vm.startPrank(users.owner);
        accountsGuard.changeGuardian(users.guardian);
        chainlinkOM.addOracle(address(mockOracles.token4ToUsd), "TOKEN4", "USD", 2 days);
        chainlinkOM.addOracle(address(usdToStable1), "USD", "STABLE1", 2 days);
        chainlinkOM.addOracle(address(usdToStable2), "USD", "STABLE2", 2 days);
        chainlinkOM.addOracle(address(usdToToken1), "USD", "TOKEN1", 2 days);
        chainlinkOM.addOracle(address(usdToToken2), "USD", "TOKEN2", 2 days);
        chainlinkOM.addOracle(address(usdToToken4), "USD", "TOKEN4", 2 days);
        floorERC721AM.addAsset(
            address(mockERC721.nft2), 0, 999, BitPackingLib.pack(BA_TO_QA_DOUBLE, oracleNft1ToToken1ToUsd)
        );
        floorERC1155AM.addAsset(
            address(mockERC1155.sft1), 2, BitPackingLib.pack(BA_TO_QA_DOUBLE, oracleSft1ToToken1ToUsd)
        );
        floorERC1155AM.addAsset(
            address(mockERC1155.sft2), 1, BitPackingLib.pack(BA_TO_QA_DOUBLE, oracleSft1ToToken1ToUsd)
        );
        vm.stopPrank();

        address[3] memory creditors = [address(creditorUsd), address(creditorStable1), address(creditorToken1)];
        address[5] memory assets = [
            address(mockERC721.nft1),
            address(mockERC721.nft2),
            address(mockERC1155.sft1),
            address(mockERC1155.sft1),
            address(mockERC1155.sft2)
        ];
        uint8[5] memory ids = [0, 0, 1, 2, 1];
        vm.startPrank(users.riskManager);
        for (uint256 i; i < creditors.length; ++i) {
            for (uint256 j; j < assets.length; ++j) {
                registry.setRiskParametersOfPrimaryAsset(
                    creditors[i],
                    assets[j],
                    ids[j],
                    type(uint112).max,
                    Constants.TOKEN_TO_TOKEN_COLL_FACTOR,
                    Constants.TOKEN_TO_TOKEN_LIQ_FACTOR
                );
            }
        }
        vm.stopPrank();
    }

    function deployLedger() internal {
        address[] memory owners = new address[](4);
        (owners[0], owners[1], owners[2], owners[3]) =
        (users.accountOwner, users.liquidityProvider, address(new ActionTarget()), users.swapper);
        address[] memory creditors = new address[](3);
        (creditors[0], creditors[1], creditors[2]) =
        (address(creditorUsd), address(creditorStable1), address(creditorToken1));
        address[] memory assetManagers = new address[](3);
        (assetManagers[0], assetManagers[1], assetManagers[2]) =
        (makeAddr("assetManager1"), makeAddr("assetManager2"), makeAddr("assetManager3"));
        ledger = new Ledger(
            accountsGuard, factory, registry, address(sequencerUptimeOracle), owners, creditors, assetManagers
        );
        ledger.addAccount(address(account), account.ACCOUNT_VERSION(), users.accountOwner, address(0));

        addToken(address(mockERC20.stable1), mockOracles.stable1ToUsd, usdToStable1);
        addToken(address(mockERC20.stable2), mockOracles.stable2ToUsd, usdToStable2);
        addToken(address(mockERC20.token1), mockOracles.token1ToUsd, usdToToken1);
        addToken(address(mockERC20.token2), mockOracles.token2ToUsd, usdToToken2);
        addToken(address(mockERC20.token4), mockOracles.token4ToUsd, usdToToken4);
        ledger.addOracle(address(mockOracles.nft1ToToken1), toRate(mockOracles.nft1ToToken1));
        ledger.addOracle(address(mockOracles.sft1ToToken1), toRate(mockOracles.sft1ToToken1));
        ledger.addAsset(address(mockERC721.nft1), 0, 2, getSequences(mockOracles.nft1ToToken1));
        ledger.addAsset(address(mockERC721.nft2), 0, 2, getSequences(mockOracles.nft1ToToken1));
        for (uint256 id = 1; id <= 3; ++id) {
            ledger.addAsset(address(mockERC1155.sft1), id, 3, getSequences(mockOracles.sft1ToToken1));
        }
        ledger.addAsset(address(mockERC1155.sft2), 1, 3, getSequences(mockOracles.sft1ToToken1));

        ledger.listAsset(address(erc20AM), address(mockERC20.stable1), 0, 0);
        ledger.listAsset(address(erc20AM), address(mockERC20.stable2), 0, 0);
        ledger.listAsset(address(erc20AM), address(mockERC20.token1), 0, 0);
        ledger.listAsset(address(erc20AM), address(mockERC20.token2), 0, 0);
        ledger.listAsset(address(floorERC721AM), address(mockERC721.nft1), 0, 0);
        ledger.listAsset(address(floorERC721AM), address(mockERC721.nft2), 0, 0);
        ledger.listAsset(address(floorERC1155AM), address(mockERC1155.sft1), 1, 0);
        ledger.listAsset(address(floorERC1155AM), address(mockERC1155.sft1), 2, 0);
        ledger.listAsset(address(floorERC1155AM), address(mockERC1155.sft2), 1, 0);
    }

    function deployHandlers() internal virtual {
        address actionTarget = address(new ActionTarget());
        address refusingRecipient = address(new BadERC721TokenReceiver());

        accountOwnerHandler = new AccountOwnerHandler(ledger, actionTarget, refusingRecipient);
        creditorHandler = new CreditorHandler(ledger, actionTarget);
        donorHandler = new DonorHandler(ledger);
        liquidatorHandler = new LiquidatorHandler(ledger, actionTarget, Constants.LIQUIDATOR, refusingRecipient);
        oracleHandler = new OracleHandler(ledger, users.transmitter);
        protocolOwnerHandler =
            new ProtocolOwnerHandler(ledger, chainlinkOM, erc20AM, floorERC1155AM, users.owner, users.guardian);
        riskManagerHandler = new RiskManagerHandler(ledger, users.riskManager);
        strangerHandler = new StrangerHandler(ledger, actionTarget, chainlinkOM, erc20AM, users.unprivilegedAddress);

        accountsHandlers = [
            AccountsHandler(accountOwnerHandler),
            AccountsHandler(creditorHandler),
            AccountsHandler(liquidatorHandler),
            AccountsHandler(strangerHandler)
        ];
        handlers = [
            BaseHandler(accountOwnerHandler),
            BaseHandler(creditorHandler),
            BaseHandler(donorHandler),
            BaseHandler(liquidatorHandler),
            BaseHandler(oracleHandler),
            BaseHandler(protocolOwnerHandler),
            BaseHandler(riskManagerHandler),
            BaseHandler(strangerHandler)
        ];
    }

    function setAccountState() internal {
        // Accounts of every owner with and without a creditor, assets, and an open position at each creditor.
        for (uint256 i; i < INITIAL_ACCOUNTS; ++i) {
            accountOwnerHandler.createAccount(i, uint32(i + 1), 0, INITIAL_ACCOUNTS / 2 + i);
        }
        for (uint256 i; i < ledger.accountsLength(); ++i) {
            address account_ = ledger.accounts(i);
            bool hasCreditor = ledger.creditorOf(account_) != address(0);
            uint256 seed = i;
            while (
                ledger.getHoldings(account_).assets.length < 3 || (hasCreditor && ledger.getOpenPosition(account_) == 0)
            ) {
                accountOwnerHandler.deposit(i, seed);
                if (hasCreditor) creditorHandler.increaseOpenPosition(i, seed);
                ++seed;
            }
        }
    }

    /* //////////////////////////////////////////////////////////////
                             HELPER FUNCTIONS
    ////////////////////////////////////////////////////////////// */

    function addToken(address token, ArcadiaOracle tokenToUsd, ArcadiaOracle usdToToken) internal {
        ledger.addOracle(address(tokenToUsd), toRate(tokenToUsd));
        ledger.addOracle(address(usdToToken), toRate(usdToToken));

        OracleSequence[] memory sequences = new OracleSequence[](2);
        for (uint256 i; i < sequences.length; ++i) {
            sequences[i] = OracleSequence({ baseToQuoteAsset: new bool[](1), oracles: new address[](1) });
        }
        (sequences[0].baseToQuoteAsset[0], sequences[0].oracles[0]) = (true, address(tokenToUsd));
        sequences[1].oracles[0] = address(usdToToken);
        ledger.addAsset(token, 0, 1, sequences);
    }

    function getSequences(ArcadiaOracle assetToToken1) internal view returns (OracleSequence[] memory sequences) {
        // The two sequences of an asset that is quoted in TOKEN1, one per oracle of TOKEN1.
        sequences = new OracleSequence[](2);
        for (uint256 i; i < sequences.length; ++i) {
            sequences[i] = OracleSequence({ baseToQuoteAsset: new bool[](2), oracles: new address[](2) });
            (sequences[i].baseToQuoteAsset[0], sequences[i].oracles[0]) = (true, address(assetToToken1));
        }
        (sequences[0].baseToQuoteAsset[1], sequences[0].oracles[1]) = (true, address(mockOracles.token1ToUsd));
        sequences[1].oracles[1] = address(usdToToken1);
    }

    function toRate(ArcadiaOracle oracle) internal view returns (uint256 rate) {
        (, int256 answer,,,) = oracle.latestRoundData();
        rate = uint256(answer) * 10 ** (18 - oracle.decimals());
    }

    function givenAuction(uint256 seed, address initiator) internal returns (address account_) {
        // An account in auction, after its assets lost their liquidation factor.
        account_ = ledger.accountIn(Regime.OpenPosition, seed);
        for (uint256 i; i < ledger.assetsLength(); ++i) {
            riskManagerHandler.setRiskParametersOfPrimaryAsset(
                creditorIndexOf(account_), i, type(uint256).max, type(uint256).max, 0
            );
        }
        liquidatorHandler.startLiquidation(indexOf(account_), initiator);
        assertTrue(ledger.inAuctionOf(account_));
    }

    function creditorIndexOf(address account_) internal view returns (uint256 index) {
        while (ledger.creditors(index) != ledger.creditorOf(account_)) ++index;
    }

    function indexOf(address account_) internal view returns (uint256 index) {
        while (ledger.accounts(index) != account_) ++index;
    }
}
