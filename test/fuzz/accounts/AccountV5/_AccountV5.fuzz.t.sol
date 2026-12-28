/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { AccountV5Extension } from "../../../utils/extensions/AccountV5Extension.sol";
import { ActionData } from "../../../../src/interfaces/IActionBase.sol";
import { ActionTargetMock } from "../../../utils/mocks/action-targets/ActionTargetMock.sol";
import { BitPackingLib } from "../../../../src/libraries/BitPackingLib.sol";
import { ERC20Mock } from "../../../utils/mocks/tokens/ERC20Mock.sol";
import { ERC721Mock } from "../../../utils/mocks/tokens/ERC721Mock.sol";
import { ERC1155Mock } from "../../../utils/mocks/tokens/ERC1155Mock.sol";
import { ERC1155TokenReceiver } from "../../../../lib/solmate/src/tokens/ERC1155.sol";
import { Fuzz_Test } from "../../Fuzz.t.sol";
import { IAssetModule } from "../../../../src/interfaces/IAssetModule.sol";
import { IPermit2 } from "../../../utils/interfaces/IPermit2.sol";
import { RouterMock } from "../../../utils/mocks/action-targets/RouterMock.sol";
import { StdStorage, stdStorage } from "../../../../lib/forge-std/src/Test.sol";

/**
 * @notice Common logic needed by all "AccountV5" fuzz tests.
 */
abstract contract AccountV5_Fuzz_Test is Fuzz_Test {
    using stdStorage for StdStorage;
    /* ///////////////////////////////////////////////////////////////
                             VARIABLES
    /////////////////////////////////////////////////////////////// */

    /* ///////////////////////////////////////////////////////////////
                            TEST CONTRACTS
    /////////////////////////////////////////////////////////////// */

    AccountV5Extension internal accountExtension;
    RouterMock internal routerMock;
    ActionTargetMock internal actionTarget;

    /* ///////////////////////////////////////////////////////////////
                              SETUP
    /////////////////////////////////////////////////////////////// */

    function setUp() public virtual override(Fuzz_Test) {
        Fuzz_Test.setUp();

        // Deploy Account.
        accountExtension = new AccountV5Extension(address(factory), address(accountsGuard), address(0));

        // Set account in factory.
        stdstore.target(address(factory))
            .sig(factory.isAccount.selector)
            .with_key(address(accountExtension))
            .checked_write(true);

        // Initiate Account (set owner and numeraire).
        vm.prank(address(factory));
        accountExtension.initialize(users.accountOwner, address(registry), address(creditorStable1));
    }

    /* ///////////////////////////////////////////////////////////////
                            HELPER FUNCTIONS
    /////////////////////////////////////////////////////////////// */

    function openMarginAccount() internal {
        vm.startPrank(users.accountOwner);
        accountExtension.closeMarginAccount();
        accountExtension.openMarginAccount(address(creditorStable1));
        vm.stopPrank();
    }

    function mintDepositAssets(uint256 erc20Amount, uint8 erc721Id, uint256 erc1155Amount) internal {
        vm.startPrank(users.tokenCreator);
        mockERC20.token1.mint(users.accountOwner, erc20Amount);
        mockERC721.nft1.mint(users.accountOwner, erc721Id);
        mockERC1155.sft1.mint(users.accountOwner, 1, erc1155Amount);
        vm.stopPrank();
    }

    function approveAllAssets() internal {
        vm.startPrank(users.accountOwner);
        mockERC20.stable1.approve(address(accountExtension), type(uint256).max);
        mockERC20.stable2.approve(address(accountExtension), type(uint256).max);
        mockERC20.token1.approve(address(accountExtension), type(uint256).max);
        mockERC20.token2.approve(address(accountExtension), type(uint256).max);
        mockERC721.nft1.setApprovalForAll(address(accountExtension), true);
        mockERC1155.sft1.setApprovalForAll(address(accountExtension), true);
        vm.stopPrank();
    }

    function depositErc20InAccount(ERC20Mock token, uint256 amount, address sender, address accountExtension_)
        public
        returns (address[] memory assetAddresses, uint256[] memory assetIds, uint256[] memory assetAmounts)
    {
        assetAddresses = new address[](1);
        assetAddresses[0] = address(token);

        assetIds = new uint256[](1);
        assetIds[0] = 0;

        assetAmounts = new uint256[](1);
        assetAmounts[0] = amount;

        vm.prank(users.tokenCreator);
        token.mint(sender, amount);

        vm.startPrank(sender);
        token.approve(accountExtension_, amount);
        AccountV5Extension(accountExtension_).deposit(assetAddresses, assetIds, assetAmounts);
        vm.stopPrank();
    }

    function generateErc721DepositList(uint8 length)
        public
        returns (
            address[] memory assetAddresses,
            uint256[] memory assetIds,
            uint256[] memory assetAmounts,
            uint256[] memory assetTypes
        )
    {
        assetAddresses = new address[](length);
        assetIds = new uint256[](length);
        assetAmounts = new uint256[](length);
        assetTypes = new uint256[](length);

        uint256 id = 10;
        for (uint256 i; i < length; ++i) {
            vm.prank(users.tokenCreator);
            mockERC721.nft1.mint(users.accountOwner, id);
            assetAddresses[i] = address(mockERC721.nft1);
            assetIds[i] = id;
            assetAmounts[i] = 1;
            assetTypes[i] = 2;
            ++id;
        }
    }

    function depositAllAssetTypes(uint256 erc20Amount, uint8 erc721Id, uint256 erc1155Amount)
        internal
        returns (address[] memory assetAddresses, uint256[] memory assetIds, uint256[] memory assetAmounts)
    {
        assetAddresses = new address[](3);
        assetAddresses[0] = address(mockERC20.token1);
        assetAddresses[1] = address(mockERC721.nft1);
        assetAddresses[2] = address(mockERC1155.sft1);

        assetIds = new uint256[](3);
        assetIds[1] = erc721Id;
        assetIds[2] = 1;

        assetAmounts = new uint256[](3);
        assetAmounts[0] = erc20Amount;
        assetAmounts[1] = 1;
        assetAmounts[2] = erc1155Amount;

        mintDepositAssets(erc20Amount, erc721Id, erc1155Amount);
        approveAllAssets();
        vm.prank(users.accountOwner);
        accountExtension.deposit(assetAddresses, assetIds, assetAmounts);
    }

    function depositMultipleAssets(
        uint256 offset,
        uint256[4] memory erc20Amounts,
        uint256[4] memory erc1155Amounts,
        uint256 length
    ) internal returns (address[] memory assetAddresses, uint256[] memory assetIds, uint256[] memory assetAmounts) {
        // Deposits an equal number of ERC20, ERC721 and ERC1155 assets in the Account, "offset" rotates their order.
        offset = bound(offset, 0, 3);
        ERC20Mock[4] memory tokens = [mockERC20.stable1, mockERC20.stable2, mockERC20.token1, mockERC20.token2];
        ERC721Mock[2] memory nfts = [mockERC721.nft1, mockERC721.nft2];
        ERC1155Mock[2] memory sfts = [mockERC1155.sft1, mockERC1155.sft2];

        {
            bytes32 oracleSequence = BitPackingLib.pack(BA_TO_QA_SINGLE, oracleToken1ToUsdArr);
            vm.startPrank(users.owner);
            floorERC721AM.addAsset(address(mockERC721.nft2), 0, 999, oracleSequence);
            floorERC1155AM.addAsset(address(mockERC1155.sft2), 1, oracleSequence);
            floorERC1155AM.addAsset(address(mockERC1155.sft1), 2, oracleSequence);
            floorERC1155AM.addAsset(address(mockERC1155.sft2), 2, oracleSequence);
            vm.stopPrank();
        }

        assetAddresses = new address[](3 * length);
        assetIds = new uint256[](3 * length);
        assetAmounts = new uint256[](3 * length);
        for (uint256 i; i < length; ++i) {
            uint256 j = (i + offset) % 4;
            assetAddresses[i] = address(tokens[j]);
            assetAmounts[i] = bound(erc20Amounts[i], 1, type(uint112).max - 1);
            tokens[j].mint(users.accountOwner, assetAmounts[i]);

            assetAddresses[length + i] = address(nfts[j % 2]);
            assetIds[length + i] = j / 2;
            assetAmounts[length + i] = 1;
            nfts[j % 2].mint(users.accountOwner, j / 2);

            assetAddresses[2 * length + i] = address(sfts[j % 2]);
            assetIds[2 * length + i] = 1 + j / 2;
            assetAmounts[2 * length + i] = bound(erc1155Amounts[i], 1, type(uint112).max - 1);
            sfts[j % 2].mint(users.accountOwner, 1 + j / 2, assetAmounts[2 * length + i]);
        }

        vm.startPrank(users.riskManager);
        for (uint256 i; i < 3 * length; ++i) {
            registry.setRiskParametersOfPrimaryAsset(
                address(creditorStable1), assetAddresses[i], assetIds[i], type(uint112).max, 0, 0
            );
        }
        vm.stopPrank();

        approveAllAssets();
        vm.startPrank(users.accountOwner);
        mockERC721.nft2.setApprovalForAll(address(accountExtension), true);
        mockERC1155.sft2.setApprovalForAll(address(accountExtension), true);
        accountExtension.deposit(assetAddresses, assetIds, assetAmounts);
        vm.stopPrank();
    }

    function expectNoZeroAmountWithdrawal(address assetModule, address asset, uint256 assetId) internal {
        vm.expectCall(
            assetModule,
            abi.encodeCall(IAssetModule.processDirectWithdrawal, (accountExtension.creditor(), asset, assetId, 0)),
            0
        );
    }

    function assertExposures(address creditor, uint256 erc20Exposure, uint256 erc721Exposure, uint256 erc1155Exposure)
        internal
        view
    {
        (uint112 exposure,,,) =
            erc20AM.riskParams(creditor, bytes32(abi.encodePacked(uint96(0), address(mockERC20.token1))));
        assertEq(exposure, erc20Exposure);
        (exposure,,,) =
            floorERC721AM.riskParams(creditor, bytes32(abi.encodePacked(uint96(0), address(mockERC721.nft1))));
        assertEq(exposure, erc721Exposure);
        (exposure,,,) =
            floorERC1155AM.riskParams(creditor, bytes32(abi.encodePacked(uint96(1), address(mockERC1155.sft1))));
        assertEq(exposure, erc1155Exposure);
    }

    function getFlashActionData(
        uint8[2] memory erc721Ids,
        uint256[3] memory withdrawAmounts,
        uint256[3] memory transferFromOwnerAmounts
    ) internal returns (bytes memory callData) {
        // The Action Target can receive ERC1155 tokens and returns all assets it receives.
        vm.mockCall(
            address(actionTarget),
            abi.encodeWithSelector(ERC1155TokenReceiver.onERC1155Received.selector),
            abi.encode(ERC1155TokenReceiver.onERC1155Received.selector)
        );

        ActionData memory withdrawData = ActionData({
            assets: new address[](3),
            assetIds: new uint256[](3),
            assetAmounts: new uint256[](3),
            assetTypes: new uint256[](3)
        });
        withdrawData.assets[0] = address(mockERC20.token1);
        withdrawData.assets[1] = address(mockERC721.nft1);
        withdrawData.assets[2] = address(mockERC1155.sft1);
        withdrawData.assetIds[1] = erc721Ids[0];
        withdrawData.assetIds[2] = 1;

        ActionData memory transferFromOwnerData = ActionData({
            assets: withdrawData.assets,
            assetIds: new uint256[](3),
            assetAmounts: new uint256[](3),
            assetTypes: new uint256[](3)
        });
        transferFromOwnerData.assetIds[1] = erc721Ids[1];
        transferFromOwnerData.assetIds[2] = 1;
        for (uint256 i; i < 3; ++i) {
            withdrawData.assetAmounts[i] = withdrawAmounts[i];
            transferFromOwnerData.assetAmounts[i] = transferFromOwnerAmounts[i];
            transferFromOwnerData.assetTypes[i] = i + 1;
        }

        ActionData memory depositData = ActionData({
            assets: new address[](4),
            assetIds: new uint256[](4),
            assetAmounts: new uint256[](4),
            assetTypes: new uint256[](4)
        });
        depositData.assets[0] = address(mockERC20.token1);
        depositData.assets[1] = address(mockERC721.nft1);
        depositData.assets[2] = address(mockERC721.nft1);
        depositData.assets[3] = address(mockERC1155.sft1);
        depositData.assetIds[1] = erc721Ids[0];
        depositData.assetIds[2] = erc721Ids[1];
        depositData.assetIds[3] = 1;
        depositData.assetAmounts[1] = withdrawAmounts[1];
        depositData.assetAmounts[2] = transferFromOwnerAmounts[1];
        depositData.assetTypes[0] = 1;
        depositData.assetTypes[1] = withdrawAmounts[1] == 0 ? 0 : 2;
        depositData.assetTypes[2] = transferFromOwnerAmounts[1] == 0 ? 0 : 2;
        depositData.assetTypes[3] = 3;

        bytes[] memory data = new bytes[](3);
        data[0] = abi.encodeCall(mockERC20.token1.approve, (address(accountExtension), type(uint256).max));
        data[1] = abi.encodeCall(mockERC721.nft1.setApprovalForAll, (address(accountExtension), true));
        data[2] = abi.encodeCall(mockERC1155.sft1.setApprovalForAll, (address(accountExtension), true));

        IPermit2.PermitBatchTransferFrom memory permit;
        callData = abi.encode(
            withdrawData, transferFromOwnerData, permit, "", abi.encode(depositData, withdrawData.assets, data)
        );
    }
}
