/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { AccountErrors } from "../../../../src/libraries/Errors.sol";
import { AccountsGuard } from "../../../../src/accounts/helpers/AccountsGuard.sol";
import { AccountV4 } from "../../../../src/accounts/AccountV4.sol";
import { AccountV4_Fuzz_Test } from "./_AccountV4.fuzz.t.sol";
import { AccountV4Extension } from "../../../utils/extensions/AccountV4Extension.sol";
import { ActionData } from "../../../../src/interfaces/IActionBase.sol";
import { ActionTargetMock } from "../../../utils/mocks/action-targets/ActionTargetMock.sol";
import { Constants } from "../../../utils/Constants.sol";
import { ERC1155TokenReceiver } from "../../../../lib/solmate/src/tokens/ERC1155.sol";
import { IPermit2 } from "../../../utils/interfaces/IPermit2.sol";
import { Permit2Fixture } from "../../../utils/fixtures/permit2/Permit2Fixture.f.sol";
import { RouterMock } from "../../.././utils/mocks/action-targets/RouterMock.sol";
import {
    SignatureVerification
} from "../../../../lib/v4-periphery/lib/permit2/src/libraries/SignatureVerification.sol";
import { Utils } from "../../../utils/Utils.sol";

/**
 * @notice Fuzz tests for the function "flashAction" of contract "AccountV4".
 */
// forge-lint: disable-next-item(divide-before-multiply,unsafe-typecast)
contract FlashAction_AccountV4_Fuzz_Test is AccountV4_Fuzz_Test, Permit2Fixture {
    /* ///////////////////////////////////////////////////////////////
                              SETUP
    /////////////////////////////////////////////////////////////// */

    function setUp() public override(AccountV4_Fuzz_Test, Permit2Fixture) {
        AccountV4_Fuzz_Test.setUp();
        Permit2Fixture.setUp();

        // Deploy multicall contract and actions
        actionTarget = new ActionTargetMock();
        routerMock = new RouterMock();
    }

    /*//////////////////////////////////////////////////////////////
                              TESTS
    //////////////////////////////////////////////////////////////*/
    function testFuzz_Revert_flashAction_NonAssetManager(address sender, address assetManager)
        public
        canReceiveERC721(sender)
    {
        vm.assume(sender != users.accountOwner);
        vm.assume(sender != assetManager);
        vm.assume(sender != address(0));

        vm.prank(users.accountOwner);
        accountSpot.setAssetManager(assetManager, true);

        vm.startPrank(sender);
        vm.expectRevert("A: Only Asset Manager");
        accountSpot.flashAction(address(actionTarget), new bytes(0));
        vm.stopPrank();
    }

    function testFuzz_Revert_flashAction_OwnerChanged(address assetManager) public {
        vm.assume(assetManager != address(0));
        address newOwner = address(60); //Annoying to fuzz since it often fuzzes to existing contracts without an onERC721Received
        vm.assume(assetManager != newOwner);

        // Warp time to avoid CoolDownPeriodNotPassed error on transfer ownership.
        vm.warp(1 days);

        // Deploy account via factory (proxy)
        vm.startPrank(users.accountOwner);
        address payable proxyAddr = payable(factory.createAccount(12_345_678, 4, address(0)));
        AccountV4Extension proxy = AccountV4Extension(proxyAddr);
        vm.stopPrank();

        vm.prank(users.accountOwner);
        proxy.setAssetManager(assetManager, true);

        vm.prank(users.accountOwner);
        factory.safeTransferFrom(users.accountOwner, newOwner, address(proxy));

        vm.startPrank(assetManager);
        vm.expectRevert("A: Only Asset Manager");
        proxy.flashAction(address(actionTarget), new bytes(0));
        vm.stopPrank();
    }

    function testFuzz_Revert_flashAction_Paused(address actionTarget, bytes calldata actionData) public {
        // Given: The Accounts Guard is paused.
        vm.prank(users.owner);
        accountsGuard.setPauseFlag(true);

        // When: accountOwner calls "flashAction" on the Account.
        // Then: It reverts.
        vm.prank(users.accountOwner);
        vm.expectRevert(AccountsGuard.Paused.selector);
        accountSpot.flashAction(actionTarget, actionData);
    }

    function testFuzz_Revert_flashAction_Reentered(address actionTarget, bytes calldata actionData) public {
        // Reentrancy guard is in locked state.
        accountsGuard.setAccount(address(1));

        // Should revert if the reentrancy guard is locked.
        vm.startPrank(users.accountOwner);
        vm.expectRevert(AccountsGuard.Reentered.selector);
        accountSpot.flashAction(actionTarget, actionData);
        vm.stopPrank();
    }

    function testFuzz_Revert_flashAction_Withdraw_UnknownAssetType(
        address asset,
        uint256 assetId,
        uint256 assetAmount,
        uint256 assetType
    ) public {
        // Given: An asset with a non-zero amount and an unknown asset type is withdrawn.
        vm.assume(asset != address(0));
        vm.assume(assetType < 1 || assetType > 3);
        ActionData memory withdrawData = ActionData({
            assets: new address[](1),
            assetIds: new uint256[](1),
            assetAmounts: new uint256[](1),
            assetTypes: new uint256[](1)
        });
        withdrawData.assets[0] = asset;
        withdrawData.assetIds[0] = assetId;
        withdrawData.assetAmounts[0] = bound(assetAmount, 1, type(uint256).max);
        withdrawData.assetTypes[0] = assetType;
        ActionData memory emptyData;
        IPermit2.PermitBatchTransferFrom memory permit;
        bytes memory callData = abi.encode(withdrawData, emptyData, permit, "", "");

        // When: accountOwner calls "flashAction" on the Account.
        // Then: It reverts.
        vm.prank(users.accountOwner);
        vm.expectRevert(AccountErrors.UnknownAssetType.selector);
        accountSpot.flashAction(address(actionTarget), callData);
    }

    function testFuzz_Revert_flashAction_TransferFromOwner_UnknownAssetType(
        address asset,
        uint256 assetId,
        uint256 assetAmount,
        uint256 assetType
    ) public {
        // Given: An asset with an unknown asset type is transferred from accountOwner.
        vm.assume(assetType < 1 || assetType > 3);
        ActionData memory transferFromOwnerData = ActionData({
            assets: new address[](1),
            assetIds: new uint256[](1),
            assetAmounts: new uint256[](1),
            assetTypes: new uint256[](1)
        });
        transferFromOwnerData.assets[0] = asset;
        transferFromOwnerData.assetIds[0] = assetId;
        transferFromOwnerData.assetAmounts[0] = bound(assetAmount, 1, type(uint256).max);
        transferFromOwnerData.assetTypes[0] = assetType;
        ActionData memory emptyData;
        IPermit2.PermitBatchTransferFrom memory permit;
        bytes memory callData = abi.encode(emptyData, transferFromOwnerData, permit, "", "");

        // When: accountOwner calls "flashAction" on the Account.
        // Then: It reverts.
        vm.prank(users.accountOwner);
        vm.expectRevert(AccountErrors.UnknownAssetType.selector);
        accountSpot.flashAction(address(actionTarget), callData);
    }

    function testFuzz_Revert_flashAction_TransferFromOwner_NativeToken(uint256 ownerBalance, uint256 assetAmount)
        public
    {
        // Given: The native token is transferred from accountOwner as an ERC20.
        vm.deal(users.accountOwner, ownerBalance);
        ActionData memory transferFromOwnerData = ActionData({
            assets: new address[](1),
            assetIds: new uint256[](1),
            assetAmounts: new uint256[](1),
            assetTypes: new uint256[](1)
        });
        transferFromOwnerData.assetAmounts[0] = bound(assetAmount, 1, type(uint256).max);
        transferFromOwnerData.assetTypes[0] = 1;
        ActionData memory emptyData;
        IPermit2.PermitBatchTransferFrom memory permit;
        bytes memory callData = abi.encode(emptyData, transferFromOwnerData, permit, "", "");

        // When: accountOwner calls "flashAction" on the Account.
        // Then: It reverts.
        vm.prank(users.accountOwner);
        vm.expectRevert("TRANSFER_FROM_FAILED");
        accountSpot.flashAction(address(actionTarget), callData);
    }

    function testFuzz_Revert_flashAction_permit2_InvalidSignatureLength(
        uint256 token1Amount,
        uint256 stable1Amount,
        uint256 nonce,
        bytes calldata invalidSignature
    ) public {
        vm.assume(invalidSignature.length != 65 && invalidSignature.length != 64);

        // Set owner for Account
        accountSpot.setOwner(users.accountOwner);

        uint256[] memory amounts = new uint256[](2);
        amounts[0] = token1Amount;
        amounts[1] = stable1Amount;

        address[] memory tokens = new address[](2);
        tokens[0] = address(mockERC20.token1);
        tokens[1] = address(mockERC20.stable1);

        // Mint tokens and give unlimited approval on the Permit2 contract
        vm.startPrank(users.tokenCreator);
        mockERC20.token1.mint(users.accountOwner, token1Amount);
        mockERC20.stable1.mint(users.accountOwner, stable1Amount);
        vm.stopPrank();

        vm.startPrank(users.accountOwner);
        mockERC20.token1.approve(address(permit2), type(uint256).max);
        mockERC20.stable1.approve(address(permit2), type(uint256).max);
        vm.stopPrank();

        bytes memory callData;
        {
            uint256 deadline = block.timestamp;

            // Generate struct PermitBatchTransferFrom
            IPermit2.PermitBatchTransferFrom memory permit =
                Utils.defaultERC20PermitMultiple(tokens, amounts, nonce, deadline);

            // Get signature
            ActionData memory emptyData;
            address[] memory to;
            bytes[] memory data;

            bytes memory actionTargetData = abi.encode(emptyData, to, data);
            callData = abi.encode(emptyData, emptyData, permit, invalidSignature, actionTargetData);
        }

        // Call flashAction() on Account
        vm.prank(users.accountOwner);
        vm.expectRevert(SignatureVerification.InvalidSignatureLength.selector);
        accountSpot.flashAction(address(actionTarget), callData);
    }

    function testFuzz_Revert_flashAction_permit2_InvalidSignature(
        uint256 token1Amount,
        uint256 stable1Amount,
        uint256 nonce,
        bytes32 r,
        bytes32 s,
        bytes1 invalidV
    ) public {
        vm.assume(invalidV != bytes1(uint8(27)) && invalidV != bytes1(uint8(28)));

        // Set owner for Account
        accountSpot.setOwner(users.accountOwner);

        uint256[] memory amounts = new uint256[](2);
        amounts[0] = token1Amount;
        amounts[1] = stable1Amount;

        address[] memory tokens = new address[](2);
        tokens[0] = address(mockERC20.token1);
        tokens[1] = address(mockERC20.stable1);

        // Mint tokens and give unlimited approval on the Permit2 contract
        vm.startPrank(users.tokenCreator);
        mockERC20.token1.mint(users.accountOwner, token1Amount);
        mockERC20.stable1.mint(users.accountOwner, stable1Amount);
        vm.stopPrank();

        vm.startPrank(users.accountOwner);
        mockERC20.token1.approve(address(permit2), type(uint256).max);
        mockERC20.stable1.approve(address(permit2), type(uint256).max);
        vm.stopPrank();

        bytes memory callData;
        {
            // Generate struct PermitBatchTransferFrom
            IPermit2.PermitBatchTransferFrom memory permit =
                Utils.defaultERC20PermitMultiple(tokens, amounts, nonce, block.timestamp);

            // Get signature
            bytes memory signature = new bytes(65);
            assembly {
                mstore(add(signature, 32), r)
                mstore(add(signature, 64), s)
                mstore8(add(signature, 96), invalidV)
            }

            ActionData memory assetDataOut;
            ActionData memory transferFromOwner;
            ActionData memory assetDataIn;
            address[] memory to;
            bytes[] memory data;

            bytes memory actionTargetData = abi.encode(assetDataIn, to, data);
            callData = abi.encode(assetDataOut, transferFromOwner, permit, signature, actionTargetData);
        }

        vm.prank(users.accountOwner);
        vm.expectRevert(SignatureVerification.InvalidSignature.selector);
        accountSpot.flashAction(address(actionTarget), callData);
    }

    function testFuzz_Revert_flashAction_permit2_InvalidSigner(
        uint256 signerPrivateKey,
        uint256 token1Amount,
        uint256 stable1Amount,
        uint256 nonce
    ) public {
        // Private key must be less than the secp256k1 curve order and != 0
        signerPrivateKey = bound(
            signerPrivateKey,
            1,
            115_792_089_237_316_195_423_570_985_008_687_907_852_837_564_279_074_904_382_605_163_141_518_161_494_337 - 1
        );
        address signer = vm.addr(signerPrivateKey);

        // Set owner for Account
        accountSpot.setOwner(users.accountOwner);

        uint256[] memory amounts = new uint256[](2);
        amounts[0] = token1Amount;
        amounts[1] = stable1Amount;

        address[] memory tokens = new address[](2);
        tokens[0] = address(mockERC20.token1);
        tokens[1] = address(mockERC20.stable1);

        // Mint tokens and give unlimited approval on the Permit2 contract
        vm.startPrank(users.tokenCreator);
        mockERC20.token1.mint(users.accountOwner, token1Amount);
        mockERC20.stable1.mint(users.accountOwner, stable1Amount);
        vm.stopPrank();

        vm.startPrank(users.accountOwner);
        mockERC20.token1.approve(address(permit2), type(uint256).max);
        mockERC20.stable1.approve(address(permit2), type(uint256).max);
        vm.stopPrank();

        bytes memory callData;
        {
            // Generate struct PermitBatchTransferFrom
            IPermit2.PermitBatchTransferFrom memory permit =
                Utils.defaultERC20PermitMultiple(tokens, amounts, nonce, block.timestamp);

            // Get signature
            vm.prank(signer);
            bytes memory signature = Utils.getPermitBatchTransferSignature(
                permit, signerPrivateKey, permit2.DOMAIN_SEPARATOR(), address(accountSpot)
            );

            ActionData memory assetDataOut;
            ActionData memory transferFromOwner;
            ActionData memory assetDataIn;
            address[] memory to;
            bytes[] memory data;

            bytes memory actionTargetData = abi.encode(assetDataIn, to, data);
            callData = abi.encode(assetDataOut, transferFromOwner, permit, signature, actionTargetData);
        }

        vm.prank(users.accountOwner);
        vm.expectRevert(SignatureVerification.InvalidSigner.selector);
        accountSpot.flashAction(address(actionTarget), callData);
    }

    function testFuzz_Revert_flashAction_permit2_maliciousSpender(
        uint256 ownerPrivateKey,
        uint256 token1Amount,
        uint256 stable1Amount,
        uint256 nonce,
        address maliciousActor
    ) public {
        // Given : Malicious actor is not the spender
        vm.assume(maliciousActor != address(accountSpot));

        // Private key must be less than the secp256k1 curve order and != 0
        ownerPrivateKey = bound(
            ownerPrivateKey,
            1,
            115_792_089_237_316_195_423_570_985_008_687_907_852_837_564_279_074_904_382_605_163_141_518_161_494_337 - 1
        );
        address owner = vm.addr(ownerPrivateKey);

        // Set owner for Account
        accountSpot.setOwner(owner);

        // Mint tokens and give unlimited approval on the Permit2 contract
        vm.startPrank(users.tokenCreator);
        mockERC20.token1.mint(owner, token1Amount);
        mockERC20.stable1.mint(owner, stable1Amount);
        vm.stopPrank();

        vm.startPrank(owner);
        mockERC20.token1.approve(address(permit2), type(uint256).max);
        mockERC20.stable1.approve(address(permit2), type(uint256).max);
        vm.stopPrank();

        // Generate struct PermitBatchTransferFrom
        IPermit2.PermitBatchTransferFrom memory permit;
        {
            uint256[] memory amounts = new uint256[](2);
            amounts[0] = token1Amount;
            amounts[1] = stable1Amount;

            address[] memory tokens = new address[](2);
            tokens[0] = address(mockERC20.token1);
            tokens[1] = address(mockERC20.stable1);

            permit = Utils.defaultERC20PermitMultiple(tokens, amounts, nonce, block.timestamp);
        }

        // Get signature
        vm.prank(owner);
        bytes memory signature = Utils.getPermitBatchTransferSignature(
            permit, ownerPrivateKey, permit2.DOMAIN_SEPARATOR(), address(accountSpot)
        );

        IPermit2.SignatureTransferDetails[] memory transferDetails = new IPermit2.SignatureTransferDetails[](2);
        transferDetails[0] =
            IPermit2.SignatureTransferDetails({ to: address(actionTarget), requestedAmount: token1Amount });
        transferDetails[1] =
            IPermit2.SignatureTransferDetails({ to: address(actionTarget), requestedAmount: stable1Amount });

        vm.prank(maliciousActor);
        // The following call should revert as the caller is not the spender.
        vm.expectRevert(SignatureVerification.InvalidSigner.selector);
        permit2.permitTransferFrom(permit, transferDetails, owner, signature);
    }

    function testFuzz_Revert_flashAction_Withdraw_NativeTokenRefused(
        uint256 initialBalance,
        uint256 withdrawAmount,
        bytes32 reason
    ) public {
        // Given: An Account with a balance of the native token.
        initialBalance = bound(initialBalance, 1, type(uint256).max);
        vm.deal(address(accountSpot), initialBalance);

        // And: The Action Target refuses the native token.
        withdrawAmount = bound(withdrawAmount, 1, initialBalance);
        vm.mockCallRevert(address(actionTarget), withdrawAmount, bytes(""), abi.encodePacked(reason));

        // And: The native token is withdrawn to the Action Target.
        ActionData memory withdrawData = ActionData({
            assets: new address[](1),
            assetIds: new uint256[](1),
            assetAmounts: new uint256[](1),
            assetTypes: new uint256[](1)
        });
        withdrawData.assetAmounts[0] = withdrawAmount;
        ActionData memory emptyData;
        IPermit2.PermitBatchTransferFrom memory permit;
        bytes memory callData =
            abi.encode(withdrawData, emptyData, permit, "", abi.encode(emptyData, new address[](0), new bytes[](0)));

        // When: accountOwner calls "flashAction" on the Account.
        // Then: It reverts with the reason of the Action Target.
        vm.prank(users.accountOwner);
        vm.expectRevert(abi.encodePacked(reason));
        accountSpot.flashAction(address(actionTarget), callData);
    }

    function testFuzz_Revert_flashAction_Deposit_UnknownAssetType(
        address asset,
        uint256 assetId,
        uint256 assetAmount,
        uint256 assetType
    ) public {
        // Given: The Action Target returns an asset with an unknown asset type.
        vm.assume(assetType < 1 || assetType > 3);
        ActionData memory depositData = ActionData({
            assets: new address[](1),
            assetIds: new uint256[](1),
            assetAmounts: new uint256[](1),
            assetTypes: new uint256[](1)
        });
        depositData.assets[0] = asset;
        depositData.assetIds[0] = assetId;
        depositData.assetAmounts[0] = bound(assetAmount, 1, type(uint256).max);
        depositData.assetTypes[0] = assetType;
        ActionData memory emptyData;
        IPermit2.PermitBatchTransferFrom memory permit;
        bytes memory callData =
            abi.encode(emptyData, emptyData, permit, "", abi.encode(depositData, new address[](0), new bytes[](0)));

        // When: accountOwner calls "flashAction" on the Account.
        // Then: It reverts.
        vm.prank(users.accountOwner);
        vm.expectRevert(AccountErrors.UnknownAssetType.selector);
        accountSpot.flashAction(address(actionTarget), callData);
    }

    function testFuzz_Revert_flashAction_Deposit_NativeToken(uint256 targetBalance, uint256 assetAmount) public {
        // Given: The Action Target returns the native token.
        vm.deal(address(actionTarget), targetBalance);
        ActionData memory depositData = ActionData({
            assets: new address[](1),
            assetIds: new uint256[](1),
            assetAmounts: new uint256[](1),
            assetTypes: new uint256[](1)
        });
        depositData.assetAmounts[0] = bound(assetAmount, 1, type(uint256).max);
        ActionData memory emptyData;
        IPermit2.PermitBatchTransferFrom memory permit;
        bytes memory callData =
            abi.encode(emptyData, emptyData, permit, "", abi.encode(depositData, new address[](0), new bytes[](0)));

        // When: accountOwner calls "flashAction" on the Account.
        // Then: It reverts.
        vm.prank(users.accountOwner);
        vm.expectRevert(AccountErrors.UnknownAssetType.selector);
        accountSpot.flashAction(address(actionTarget), callData);
    }

    function testFuzz_Success_flashAction_Owner(uint32 time, bytes calldata signature) public {
        time = uint32(bound(time, 2 days + 1, type(uint32).max));

        uint256 token1AmountForAction = 1000 * 10 ** Constants.TOKEN_DECIMALS;
        uint256 token2AmountForAction = 1000 * 10 ** Constants.TOKEN_DECIMALS;
        uint256 stable1AmountForAction = 500 * 10 ** Constants.STABLE_DECIMALS;
        uint256 token1ToToken2Ratio = rates.token1ToUsd / rates.token2ToUsd;

        ActionData[] memory actionDatas = new ActionData[](3);
        bytes memory callData;
        {
            bytes[] memory data = new bytes[](5);
            address[] memory to = new address[](5);

            data[0] = abi.encodeWithSignature("approve(address,uint256)", address(routerMock), token1AmountForAction);
            data[1] = abi.encodeWithSignature(
                "swapAssets(address,address,uint256,uint256)",
                address(mockERC20.token1),
                address(mockERC20.token2),
                token1AmountForAction,
                token2AmountForAction * token1ToToken2Ratio
            );
            data[2] = abi.encodeWithSignature(
                "approve(address,uint256)", address(accountSpot), token2AmountForAction * token1ToToken2Ratio
            );
            data[3] = abi.encodeWithSignature("approve(address,uint256)", address(accountSpot), stable1AmountForAction);
            data[4] = abi.encodeWithSignature("approve(address,uint256)", address(accountSpot), 1);

            vm.prank(users.tokenCreator);
            mockERC20.token2.mint(address(routerMock), token2AmountForAction * token1ToToken2Ratio);

            to[0] = address(mockERC20.token1);
            to[1] = address(routerMock);
            to[2] = address(mockERC20.token2);
            to[3] = address(mockERC20.stable1);
            to[4] = address(mockERC721.nft1);

            actionDatas[0] = ActionData({
                assets: new address[](1),
                assetIds: new uint256[](1),
                assetAmounts: new uint256[](1),
                assetTypes: new uint256[](1)
            });

            actionDatas[0].assets[0] = address(mockERC20.token1);
            actionDatas[0].assetTypes[0] = 1;
            actionDatas[0].assetIds[0] = 0;
            actionDatas[0].assetAmounts[0] = token1AmountForAction;

            actionDatas[1] = ActionData({
                assets: new address[](3),
                assetIds: new uint256[](3),
                assetAmounts: new uint256[](3),
                assetTypes: new uint256[](3)
            });

            actionDatas[1].assets[0] = address(mockERC20.token2);
            // Add stable 1 that will be sent owner owner wallet to actionTarget contract
            actionDatas[1].assets[1] = address(mockERC20.stable1);
            // Add nft1 that will be sent owner owner wallet to actionTarget contract
            actionDatas[1].assets[2] = address(mockERC721.nft1);
            actionDatas[1].assetTypes[0] = 1;
            actionDatas[1].assetTypes[1] = 1;
            actionDatas[1].assetTypes[2] = 2;
            actionDatas[1].assetIds[0] = 0;
            actionDatas[1].assetIds[1] = 0;
            actionDatas[1].assetIds[2] = 1;
            actionDatas[1].assetAmounts[0] = token2AmountForAction * token1ToToken2Ratio;
            actionDatas[1].assetAmounts[1] = stable1AmountForAction;
            actionDatas[1].assetAmounts[2] = 1;

            actionDatas[2] = ActionData({
                assets: new address[](2),
                assetIds: new uint256[](2),
                assetAmounts: new uint256[](2),
                assetTypes: new uint256[](2)
            });

            actionDatas[2].assets[0] = address(mockERC20.stable1);
            actionDatas[2].assets[1] = address(mockERC721.nft1);
            actionDatas[2].assetAmounts[0] = stable1AmountForAction;
            actionDatas[2].assetAmounts[1] = 1;
            actionDatas[2].assetTypes[0] = 1;
            actionDatas[2].assetTypes[1] = 2;
            actionDatas[2].assetIds[0] = 0;
            actionDatas[2].assetIds[1] = 1;

            IPermit2.TokenPermissions[] memory tokenPermissions;

            callData = abi.encode(
                actionDatas[0], actionDatas[2], tokenPermissions, signature, abi.encode(actionDatas[1], to, data)
            );
        }

        // Deposit token1 in account first
        mockERC20.token1.mint(address(accountSpot), token1AmountForAction);

        vm.startPrank(users.accountOwner);
        deal(address(mockERC20.stable1), users.accountOwner, stable1AmountForAction);
        mockERC721.nft1.mint(users.accountOwner, 1);
        // Approve the "stable1" and "nft1" tokens that will need to be transferred owner owner to actionTarget contract
        mockERC20.stable1.approve(address(accountSpot), stable1AmountForAction);
        mockERC721.nft1.approve(address(accountSpot), 1);
        vm.stopPrank();

        // Assert the Account has no TOKEN2 and STABLE1 balance initially
        assertEq(mockERC20.token2.balanceOf(address(accountSpot)), 0);
        assertEq(mockERC20.stable1.balanceOf(address(accountSpot)), 0);
        // Assert the owner of token id 1 of mockERC721.nft1 contract is accountOwner
        assertEq(mockERC721.nft1.ownerOf(1), users.accountOwner);

        vm.warp(time);

        // Call flashAction() on Account
        vm.prank(users.accountOwner);
        vm.expectEmit(address(accountSpot));
        emit AccountV4.Transfers(
            address(accountSpot),
            address(actionTarget),
            actionDatas[0].assets,
            actionDatas[0].assetIds,
            actionDatas[0].assetAmounts,
            actionDatas[0].assetTypes
        );
        vm.expectEmit(address(accountSpot));
        emit AccountV4.Transfers(
            users.accountOwner,
            address(actionTarget),
            actionDatas[2].assets,
            actionDatas[2].assetIds,
            actionDatas[2].assetAmounts,
            actionDatas[2].assetTypes
        );
        vm.expectEmit(address(accountSpot));
        emit AccountV4.Transfers(
            address(actionTarget),
            address(accountSpot),
            actionDatas[1].assets,
            actionDatas[1].assetIds,
            actionDatas[1].assetAmounts,
            actionDatas[1].assetTypes
        );
        accountSpot.flashAction(address(actionTarget), callData);

        // Assert that the Account now has a balance of TOKEN2 and STABLE1
        assertGt(mockERC20.token2.balanceOf(address(accountSpot)), 0);
        assertEq(mockERC20.stable1.balanceOf(address(accountSpot)), stable1AmountForAction);
        // Assert that token id 1 of mockERC721.nft1 contract was transferred to the Account
        assertEq(mockERC721.nft1.ownerOf(1), address(accountSpot));

        // And: lastActionTimestamp is updated.
        assertEq(accountSpot.lastActionTimestamp(), time);
    }

    function testFuzz_Success_flashAction_ERC721AndERC1155(
        uint8[2] memory erc721Ids,
        uint256[2] memory erc1155Amounts,
        uint256 withdrawAmount
    ) public {
        // Given: An Account with an ERC721 and an ERC1155.
        vm.assume(erc721Ids[0] != erc721Ids[1]);
        erc1155Amounts[0] = bound(erc1155Amounts[0], 1, type(uint256).max - 1);
        mintDepositAssets(0, erc721Ids[0], erc1155Amounts[0], address(accountSpot));

        // And: accountOwner has an ERC721 and an ERC1155.
        erc1155Amounts[1] = bound(erc1155Amounts[1], 1, type(uint256).max - erc1155Amounts[0]);
        mintDepositAssets(0, erc721Ids[1], erc1155Amounts[1], users.accountOwner);
        vm.startPrank(users.accountOwner);
        mockERC721.nft1.setApprovalForAll(address(accountSpot), true);
        mockERC1155.sft1.setApprovalForAll(address(accountSpot), true);
        vm.stopPrank();

        // And: The Action Target can receive ERC1155 tokens.
        vm.mockCall(
            address(actionTarget),
            abi.encodeWithSelector(ERC1155TokenReceiver.onERC1155Received.selector),
            abi.encode(ERC1155TokenReceiver.onERC1155Received.selector)
        );

        // And: The Action Target returns all assets it receives.
        bytes memory callData;
        {
            ActionData memory withdrawData = ActionData({
                assets: new address[](2),
                assetIds: new uint256[](2),
                assetAmounts: new uint256[](2),
                assetTypes: new uint256[](2)
            });
            withdrawData.assets[0] = address(mockERC721.nft1);
            withdrawData.assets[1] = address(mockERC1155.sft1);
            withdrawData.assetIds[0] = erc721Ids[0];
            withdrawData.assetIds[1] = 1;
            withdrawData.assetAmounts[0] = 1;
            withdrawData.assetAmounts[1] = bound(withdrawAmount, 1, erc1155Amounts[0]);
            withdrawData.assetTypes[0] = 2;
            withdrawData.assetTypes[1] = 3;

            ActionData memory transferFromOwnerData = ActionData({
                assets: withdrawData.assets,
                assetIds: new uint256[](2),
                assetAmounts: new uint256[](2),
                assetTypes: withdrawData.assetTypes
            });
            transferFromOwnerData.assetIds[0] = erc721Ids[1];
            transferFromOwnerData.assetIds[1] = 1;
            transferFromOwnerData.assetAmounts[0] = 1;
            transferFromOwnerData.assetAmounts[1] = erc1155Amounts[1];

            ActionData memory depositData = ActionData({
                assets: new address[](3),
                assetIds: new uint256[](3),
                assetAmounts: new uint256[](3),
                assetTypes: new uint256[](3)
            });
            depositData.assets[0] = address(mockERC721.nft1);
            depositData.assets[1] = address(mockERC721.nft1);
            depositData.assets[2] = address(mockERC1155.sft1);
            depositData.assetIds[0] = erc721Ids[0];
            depositData.assetIds[1] = erc721Ids[1];
            depositData.assetIds[2] = 1;
            depositData.assetAmounts[0] = 1;
            depositData.assetAmounts[1] = 1;
            depositData.assetTypes[0] = 2;
            depositData.assetTypes[1] = 2;
            depositData.assetTypes[2] = 3;

            address[] memory to = new address[](2);
            to[0] = address(mockERC721.nft1);
            to[1] = address(mockERC1155.sft1);
            bytes[] memory data = new bytes[](2);
            data[0] = abi.encodeCall(mockERC721.nft1.setApprovalForAll, (address(accountSpot), true));
            data[1] = abi.encodeCall(mockERC1155.sft1.setApprovalForAll, (address(accountSpot), true));

            IPermit2.PermitBatchTransferFrom memory permit;
            callData = abi.encode(withdrawData, transferFromOwnerData, permit, "", abi.encode(depositData, to, data));
        }

        // When: accountOwner calls "flashAction" on the Account.
        vm.prank(users.accountOwner);
        accountSpot.flashAction(address(actionTarget), callData);

        // Then: All assets are in the Account.
        assertEq(mockERC721.nft1.ownerOf(erc721Ids[0]), address(accountSpot));
        assertEq(mockERC721.nft1.ownerOf(erc721Ids[1]), address(accountSpot));
        assertEq(mockERC1155.sft1.balanceOf(address(accountSpot), 1), erc1155Amounts[0] + erc1155Amounts[1]);
    }

    function testFuzz_Success_flashAction_WithdrawNativeToken(
        uint256 initialBalance,
        uint256 withdrawAmount,
        uint256 assetType
    ) public {
        // Given: An Account with a balance of the native token.
        initialBalance = bound(initialBalance, 1, type(uint256).max);
        vm.deal(address(accountSpot), initialBalance);

        // And: The Action Target can receive the native token.
        withdrawAmount = bound(withdrawAmount, 1, initialBalance);
        vm.mockCall(address(actionTarget), withdrawAmount, bytes(""), bytes(""));

        // And: The native token is withdrawn to the Action Target.
        ActionData memory withdrawData = ActionData({
            assets: new address[](1),
            assetIds: new uint256[](1),
            assetAmounts: new uint256[](1),
            assetTypes: new uint256[](1)
        });
        withdrawData.assetAmounts[0] = withdrawAmount;
        withdrawData.assetTypes[0] = assetType;
        ActionData memory emptyData;
        IPermit2.PermitBatchTransferFrom memory permit;
        bytes memory callData =
            abi.encode(withdrawData, emptyData, permit, "", abi.encode(emptyData, new address[](0), new bytes[](0)));

        // When: accountOwner calls "flashAction" on the Account.
        vm.prank(users.accountOwner);
        accountSpot.flashAction(address(actionTarget), callData);

        // Then: The native token is transferred to the Action Target.
        assertEq(address(accountSpot).balance, initialBalance - withdrawAmount);
        assertEq(address(actionTarget).balance, withdrawAmount);
    }

    function testFuzz_Success_flashAction_NoAssets(bool isAssetManager, uint32 time) public {
        // Given: accountOwner can also be one of its own Asset Managers.
        vm.prank(users.accountOwner);
        accountSpot.setAssetManager(users.accountOwner, isAssetManager);
        vm.warp(time);

        // And: No assets are withdrawn, transferred or deposited.
        ActionData memory noAssets;
        IPermit2.PermitBatchTransferFrom memory permit;
        bytes memory callData =
            abi.encode(noAssets, noAssets, permit, "", abi.encode(noAssets, new address[](0), new bytes[](0)));

        // When: accountOwner calls "flashAction" on the Account.
        vm.recordLogs();
        vm.prank(users.accountOwner);
        accountSpot.flashAction(address(actionTarget), callData);

        // Then: No events are emitted.
        assertEq(vm.getRecordedLogs().length, 0);

        // And: lastActionTimestamp is updated.
        assertEq(accountSpot.lastActionTimestamp(), time);
    }

    function testFuzz_Success_flashAction_ZeroAmounts(
        uint112 erc20Amount,
        uint8[2] memory erc721Ids,
        uint112 erc1155Amount,
        uint256 nativeAmount,
        uint256[4] memory assetTypes
    ) public {
        // Given: An Account with assets.
        vm.assume(erc721Ids[0] != erc721Ids[1]);
        mintDepositAssets(erc20Amount, erc721Ids[0], erc1155Amount, address(accountSpot));
        vm.deal(address(accountSpot), nativeAmount);

        // And: accountOwner has an ERC721.
        mintDepositAssets(0, erc721Ids[1], 0, users.accountOwner);

        // And: All withdrawn, transferred and deposited amounts are zero.
        bytes memory callData;
        {
            ActionData memory withdrawData = ActionData({
                assets: new address[](4),
                assetIds: new uint256[](4),
                assetAmounts: new uint256[](4),
                assetTypes: new uint256[](4)
            });
            withdrawData.assets[1] = address(mockERC20.token1);
            withdrawData.assets[2] = address(mockERC721.nft1);
            withdrawData.assets[3] = address(mockERC1155.sft1);
            withdrawData.assetIds[2] = erc721Ids[0];
            withdrawData.assetIds[3] = 1;
            for (uint256 i; i < 4; ++i) {
                withdrawData.assetTypes[i] = assetTypes[i];
            }

            ActionData memory transferFromOwnerData = ActionData({
                assets: withdrawData.assets,
                assetIds: new uint256[](4),
                assetAmounts: new uint256[](4),
                assetTypes: withdrawData.assetTypes
            });
            transferFromOwnerData.assetIds[2] = erc721Ids[1];
            transferFromOwnerData.assetIds[3] = 1;

            ActionData memory depositData = ActionData({
                assets: withdrawData.assets,
                assetIds: transferFromOwnerData.assetIds,
                assetAmounts: new uint256[](4),
                assetTypes: new uint256[](4)
            });

            IPermit2.PermitBatchTransferFrom memory permit;
            callData = abi.encode(
                withdrawData,
                transferFromOwnerData,
                permit,
                "",
                abi.encode(depositData, new address[](0), new bytes[](0))
            );
        }

        // When: accountOwner calls "flashAction" on the Account.
        vm.prank(users.accountOwner);
        accountSpot.flashAction(address(actionTarget), callData);

        // Then: No assets are transferred.
        assertEq(address(accountSpot).balance, nativeAmount);
        assertEq(mockERC20.token1.balanceOf(address(accountSpot)), erc20Amount);
        assertEq(mockERC721.nft1.ownerOf(erc721Ids[0]), address(accountSpot));
        assertEq(mockERC721.nft1.ownerOf(erc721Ids[1]), users.accountOwner);
        assertEq(mockERC1155.sft1.balanceOf(address(accountSpot), 1), erc1155Amount);
    }

    function testFuzz_Success_flashActionByAssetManager_AssetManager(
        address assetManager,
        uint32 time,
        bytes calldata signature
    ) public {
        time = uint32(bound(time, 2 days + 1, type(uint32).max));
        vm.assume(users.accountOwner != assetManager);
        vm.startPrank(users.accountOwner);
        accountSpot.setAssetManager(assetManager, true);
        vm.stopPrank();

        uint256 token1AmountForAction = 1000 * 10 ** Constants.TOKEN_DECIMALS;
        uint256 token2AmountForAction = 1000 * 10 ** Constants.TOKEN_DECIMALS;
        uint256 token1ToToken2Ratio = rates.token1ToUsd / rates.token2ToUsd;

        bytes memory callData;
        {
            bytes[] memory data = new bytes[](3);
            address[] memory to = new address[](3);

            data[0] = abi.encodeWithSignature("approve(address,uint256)", address(routerMock), token1AmountForAction);
            data[1] = abi.encodeWithSignature(
                "swapAssets(address,address,uint256,uint256)",
                address(mockERC20.token1),
                address(mockERC20.token2),
                token1AmountForAction,
                token2AmountForAction * token1ToToken2Ratio
            );
            data[2] = abi.encodeWithSignature(
                "approve(address,uint256)", address(accountSpot), token2AmountForAction * token1ToToken2Ratio
            );

            mockERC20.token2.mint(address(routerMock), token2AmountForAction * token1ToToken2Ratio);

            to[0] = address(mockERC20.token1);
            to[1] = address(routerMock);
            to[2] = address(mockERC20.token2);

            ActionData memory assetDataOut = ActionData({
                assets: new address[](1),
                assetIds: new uint256[](1),
                assetAmounts: new uint256[](1),
                assetTypes: new uint256[](1)
            });

            assetDataOut.assets[0] = address(mockERC20.token1);
            assetDataOut.assetTypes[0] = 1;
            assetDataOut.assetIds[0] = 0;
            assetDataOut.assetAmounts[0] = token1AmountForAction;

            ActionData memory assetDataIn = ActionData({
                assets: new address[](1),
                assetIds: new uint256[](1),
                assetAmounts: new uint256[](1),
                assetTypes: new uint256[](1)
            });

            assetDataIn.assets[0] = address(mockERC20.token2);
            assetDataIn.assetTypes[0] = 1;
            assetDataIn.assetIds[0] = 0;

            ActionData memory transferFromOwner;
            IPermit2.TokenPermissions[] memory tokenPermissions;

            callData = abi.encode(
                assetDataOut, transferFromOwner, tokenPermissions, signature, abi.encode(assetDataIn, to, data)
            );
        }

        vm.warp(time);

        // Deposit token1 in account first
        mockERC20.token1.mint(address(accountSpot), token1AmountForAction);

        vm.startPrank(assetManager);

        // Assert the account has no TOKEN2 balance initially
        assertEq(mockERC20.token2.balanceOf(address(accountSpot)), 0);

        // Call flashAction() on Account
        accountSpot.flashAction(address(actionTarget), callData);

        // Assert that the Account now has a balance of TOKEN2
        assertGt(mockERC20.token2.balanceOf(address(accountSpot)), 0);

        vm.stopPrank();

        // And: lastActionTimestamp is updated.
        assertEq(accountSpot.lastActionTimestamp(), time);
    }

    function testFuzz_Success_flashActionByAssetManager_TransferFromOwner(address assetManager, uint256 amount) public {
        // Given: An Asset Manager of accountOwner.
        vm.assume(assetManager != users.accountOwner);
        vm.prank(users.accountOwner);
        accountSpot.setAssetManager(assetManager, true);

        // And: accountOwner has an ERC20.
        mockERC20.token1.mint(users.accountOwner, amount);
        vm.prank(users.accountOwner);
        mockERC20.token1.approve(address(accountSpot), amount);

        // And: The Action Target returns the ERC20 it receives.
        ActionData memory transferData = ActionData({
            assets: new address[](1),
            assetIds: new uint256[](1),
            assetAmounts: new uint256[](1),
            assetTypes: new uint256[](1)
        });
        transferData.assets[0] = address(mockERC20.token1);
        transferData.assetAmounts[0] = amount;
        transferData.assetTypes[0] = 1;
        bytes[] memory data = new bytes[](1);
        data[0] = abi.encodeCall(mockERC20.token1.approve, (address(accountSpot), amount));
        ActionData memory emptyData;
        IPermit2.PermitBatchTransferFrom memory permit;
        bytes memory callData =
            abi.encode(emptyData, transferData, permit, "", abi.encode(transferData, transferData.assets, data));

        // When: The Asset Manager calls "flashAction" on the Account.
        vm.prank(assetManager);
        accountSpot.flashAction(address(actionTarget), callData);

        // Then: The ERC20 of accountOwner is in the Account.
        assertEq(mockERC20.token1.balanceOf(address(accountSpot)), amount);
        assertEq(mockERC20.token1.balanceOf(users.accountOwner), 0);
    }

    function testFuzz_Success_flashAction_permit2(
        uint256 ownerPrivateKey,
        uint256 token1Amount,
        uint256 stable1Amount,
        uint256 nonce
    ) public {
        // Private key must be less than the secp256k1 curve order and != 0
        ownerPrivateKey = bound(
            ownerPrivateKey,
            1,
            115_792_089_237_316_195_423_570_985_008_687_907_852_837_564_279_074_904_382_605_163_141_518_161_494_337 - 1
        );
        address owner = vm.addr(ownerPrivateKey);

        // Initialize Account params
        accountSpot.setOwner(owner);

        uint256[] memory amounts = new uint256[](2);
        amounts[0] = token1Amount;
        amounts[1] = stable1Amount;

        address[] memory tokens = new address[](2);
        tokens[0] = address(mockERC20.token1);
        tokens[1] = address(mockERC20.stable1);

        // Mint tokens and give unlimited approval on the Permit2 contract
        vm.startPrank(users.tokenCreator);
        mockERC20.token1.mint(owner, token1Amount);
        mockERC20.stable1.mint(owner, stable1Amount);
        vm.stopPrank();

        vm.startPrank(owner);
        mockERC20.token1.approve(address(permit2), type(uint256).max);
        mockERC20.stable1.approve(address(permit2), type(uint256).max);
        vm.stopPrank();

        bytes memory callData;
        {
            uint256 deadline = block.timestamp;

            // Generate struct PermitBatchTransferFrom
            IPermit2.PermitBatchTransferFrom memory permit =
                Utils.defaultERC20PermitMultiple(tokens, amounts, nonce, deadline);

            // Get signature
            vm.prank(owner);
            bytes memory signature = Utils.getPermitBatchTransferSignature(
                permit, ownerPrivateKey, permit2.DOMAIN_SEPARATOR(), address(accountSpot)
            );

            ActionData memory assetDataOut;
            ActionData memory transferFromOwner;
            ActionData memory assetDataIn;
            address[] memory to;
            bytes[] memory data;

            bytes memory actionTargetData = abi.encode(assetDataIn, to, data);
            callData = abi.encode(assetDataOut, transferFromOwner, permit, signature, actionTargetData);
        }

        // Check state pre function call
        assertEq(mockERC20.token1.balanceOf(owner), token1Amount);
        assertEq(mockERC20.stable1.balanceOf(owner), stable1Amount);
        assertEq(mockERC20.token1.balanceOf(address(actionTarget)), 0);
        assertEq(mockERC20.stable1.balanceOf(address(actionTarget)), 0);

        // Call flashAction() on Account
        address[] memory assets = new address[](2);
        assets[0] = address(mockERC20.token1);
        assets[1] = address(mockERC20.stable1);
        uint256[] memory types = new uint256[](2);
        types[0] = 1;
        types[1] = 1;
        vm.expectEmit(address(accountSpot));
        emit AccountV4.Transfers(address(owner), address(actionTarget), assets, new uint256[](2), amounts, types);
        vm.prank(owner);
        accountSpot.flashAction(address(actionTarget), callData);

        // Check state after function call
        assertEq(mockERC20.token1.balanceOf(owner), 0);
        assertEq(mockERC20.stable1.balanceOf(owner), 0);
        assertEq(mockERC20.token1.balanceOf(address(actionTarget)), token1Amount);
        assertEq(mockERC20.stable1.balanceOf(address(actionTarget)), stable1Amount);
    }

    function testFuzz_Success_flashAction_NativeEth(uint112 amount) public {
        // Given: Owner has enough balance.
        vm.deal(users.accountOwner, amount);

        bytes memory callData;
        {
            bytes[] memory data = new bytes[](0);
            address[] memory to = new address[](0);

            ActionData memory actionData;
            IPermit2.TokenPermissions[] memory tokenPermissions;
            bytes memory signature;

            callData = abi.encode(actionData, actionData, tokenPermissions, signature, abi.encode(actionData, to, data));
        }

        // When: Native ETH is deposited into spot Account.
        vm.prank(users.accountOwner);
        // forge-lint: disable-next-item(arbitrary-send-eth)
        accountSpot.flashAction{ value: amount }(address(actionTarget), callData);

        // Then : It should return the correct balance.
        assertEq(address(accountSpot).balance, amount);
    }
}
