/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { AccountErrors } from "../../../../src/libraries/Errors.sol";
import { AccountLogicMock } from "../../../utils/mocks/accounts/AccountLogicMock.sol";
import { AccountsGuard } from "../../../../src/accounts/helpers/AccountsGuard.sol";
import { AccountV5_Fuzz_Test } from "./_AccountV5.fuzz.t.sol";
import { AccountVariableVersion } from "../../../utils/mocks/accounts/AccountVariableVersion.sol";
import { Constants } from "../../../utils/Constants.sol";
import { Factory } from "../../../../src/Factory.sol";
import { RegistryL2Extension } from "../../../utils/extensions/RegistryL2Extension.sol";

/**
 * @notice Fuzz tests for the function "upgradeAccount" of contract "AccountV5".
 */
// forge-lint: disable-next-item(unsafe-typecast)
contract UpgradeAccount_AccountV5_Fuzz_Test is AccountV5_Fuzz_Test {
    /* ///////////////////////////////////////////////////////////////
                              VARIABLES
    /////////////////////////////////////////////////////////////// */

    struct Checks {
        address numeraire;
        address owner;
        address liquidator;
        address registry;
        address creditor;
        address[] assetAddresses;
        uint256[] assetIds;
        uint256[] assetAmounts;
    }

    /* ///////////////////////////////////////////////////////////////
                              TEST CONTRACTS
    /////////////////////////////////////////////////////////////// */

    AccountLogicMock internal accountLogicMock;

    /* ///////////////////////////////////////////////////////////////
                        HELPER FUNCTIONS
    /////////////////////////////////////////////////////////////// */

    function createCompareStruct() public view returns (Checks memory) {
        Checks memory checks;

        checks.numeraire = account.numeraire();
        checks.owner = account.owner();
        checks.liquidator = account.liquidator();
        checks.registry = account.registry();
        checks.creditor = account.creditor();
        (checks.assetAddresses, checks.assetIds, checks.assetAmounts) = account.generateAssetData();

        return checks;
    }

    /* ///////////////////////////////////////////////////////////////
                              SETUP
    /////////////////////////////////////////////////////////////// */

    function setUp() public override {
        AccountV5_Fuzz_Test.setUp();

        // Set a Mocked Account Logic contract in the Factory.
        uint256 nextVersion = factory.latestAccountVersion() + 1;
        vm.startPrank(users.owner);
        accountLogicMock = new AccountLogicMock(nextVersion, address(factory));
        bytes32 root = keccak256(abi.encodePacked(account.ACCOUNT_VERSION(), nextVersion));
        factory.setNewAccountInfo(address(registry), address(accountLogicMock), root, "");
        vm.stopPrank();
    }

    /*//////////////////////////////////////////////////////////////
                              TESTS
    //////////////////////////////////////////////////////////////*/

    function testFuzz_Revert_upgradeAccount_NonFactory(
        address newImplementation,
        address newRegistry,
        uint256 newVersion,
        address nonFactory,
        bytes calldata data
    ) public {
        vm.assume(nonFactory != address(factory));

        // Should revert if not called by the Factory.
        vm.startPrank(nonFactory);
        vm.expectRevert(AccountErrors.OnlyFactory.selector);
        account.upgradeAccount(newImplementation, newRegistry, newVersion, data);
        vm.stopPrank();
    }

    function testFuzz_Revert_upgradeAccount_Reentered(
        address newImplementation,
        address newRegistry,
        uint256 newVersion,
        bytes calldata data
    ) public {
        // Reentrancy guard is in locked state.
        accountsGuard.setAccount(address(1));

        // Should revert if the reentrancy guard is locked.
        vm.startPrank(address(factory));
        vm.expectRevert(AccountsGuard.Reentered.selector);
        accountExtension.upgradeAccount(newImplementation, newRegistry, newVersion, data);
        vm.stopPrank();
    }

    function testFuzz_Revert_upgradeAccount_NotDuringAuction(
        address newImplementation,
        address newRegistry,
        uint256 newVersion,
        bytes calldata data
    ) public {
        // Set "inAuction" to true.
        accountExtension.setInAuction();

        // Should revert if Account is being auctioned.
        vm.startPrank(address(factory));
        vm.expectRevert(AccountErrors.AccountInAuction.selector);
        accountExtension.upgradeAccount(newImplementation, newRegistry, newVersion, data);
        vm.stopPrank();
    }

    function testFuzz_Revert_upgradeAccount_InvalidAccountVersion(
        address newImplementation,
        uint256 newVersion,
        bytes calldata data
    ) public {
        // Given: Creditor is set.
        vm.prank(users.accountOwner);
        account.openMarginAccount(address(creditorStable1));
        // Check in creditor if new version is allowed should fail.
        creditorStable1.setCallResult(false);

        vm.startPrank(address(factory));
        vm.expectRevert(AccountErrors.InvalidAccountVersion.selector);
        account.upgradeAccount(newImplementation, address(registry), newVersion, data);
        vm.stopPrank();
    }

    function testFuzz_Revert_upgradeAccount_InvalidRegistry(address newImplementation, bytes calldata data)
        public
        canReceiveERC721(newImplementation)
    {
        vm.assume(!isPrecompile(newImplementation));
        // And: The new implementation does not overwrite a contract the upgrade path needs.
        vm.assume(newImplementation != address(0));
        vm.assume(newImplementation != address(vm));
        vm.assume(newImplementation != address(account));
        vm.assume(newImplementation != address(accountV5Logic));
        vm.assume(newImplementation != address(factory));
        vm.assume(newImplementation != address(registry));
        vm.assume(newImplementation != address(sequencerUptimeOracle));

        // Given: Creditor is set.
        vm.prank(users.accountOwner);
        account.openMarginAccount(address(creditorStable1));

        uint256 accountVersion = factory.latestAccountVersion() + 1;
        AccountVariableVersion accountVarVersion = new AccountVariableVersion(accountVersion, address(factory));
        bytes memory code = address(accountVarVersion).code;
        vm.etch(newImplementation, code);
        AccountVariableVersion(newImplementation).setAccountVersion(accountVersion);
        AccountVariableVersion(newImplementation).setFactory(address(factory));

        vm.startPrank(users.owner);
        RegistryL2Extension registry2 =
            new RegistryL2Extension(users.owner, address(factory), address(sequencerUptimeOracle));
        vm.assume(newImplementation != address(registry2));
        factory.setNewAccountInfo(address(registry2), newImplementation, Constants.ROOT, data);
        vm.stopPrank();

        vm.startPrank(address(factory));
        vm.expectRevert(AccountErrors.InvalidRegistry.selector);
        // forge-lint: disable-next-line(unsafe-typecast)
        account.upgradeAccount(newImplementation, address(registry2), uint16(accountVersion), data);
        vm.stopPrank();
    }

    function testFuzz_Revert_upgradeAccount_InvalidRegistry_NoNumeraire(
        address newRegistry,
        uint256 newVersion,
        bytes calldata data
    ) public {
        // Given: An Account without a numeraire.
        assertEq(account.numeraire(), address(0));

        // And: A new Registry.
        vm.assume(newRegistry.code.length == 0);
        vm.assume(!isPrecompile(newRegistry));
        vm.etch(newRegistry, address(registry).code);

        // When: The Factory calls "upgradeAccount" on the Account.
        // Then: It reverts.
        vm.prank(address(factory));
        vm.expectRevert(AccountErrors.InvalidRegistry.selector);
        account.upgradeAccount(address(accountLogicMock), newRegistry, newVersion, data);
    }

    function testFuzz_Success_upgradeAccount_Paused(uint112 exposure) public {
        // Given: An Account with assets.
        depositErc20InAccount(account, mockERC20.stable1, exposure);
        Checks memory checkBefore = createCompareStruct();

        // And: The Accounts Guard is paused.
        vm.prank(users.owner);
        accountsGuard.setPauseFlag(true);

        // When: accountOwner upgrades the Account.
        uint256 newVersion = factory.latestAccountVersion();
        vm.prank(users.accountOwner);
        factory.upgradeAccountVersion(address(account), newVersion, new bytes32[](0));

        // Then: The Account version is updated.
        assertEq(account.ACCOUNT_VERSION(), newVersion);

        // And: The state of the Account is unchanged.
        assertEq(keccak256(abi.encode(createCompareStruct())), keccak256(abi.encode(checkBefore)));
    }

    function testFuzz_Success_upgradeAccountVersion(
        uint112 erc20Amount,
        uint8 erc721Id,
        uint112 erc1155Amount,
        uint256 debt,
        uint32 time
    ) public {
        // Given: "exposure" is strictly smaller than "maxExposure".
        erc20Amount = uint112(bound(erc20Amount, 0, type(uint112).max - 1));
        erc1155Amount = uint112(bound(erc1155Amount, 0, type(uint112).max - 1));

        // And: an account in a random state (with assets, a creditor and debt).
        vm.prank(users.accountOwner);
        account.openMarginAccount(address(creditorStable1)); // Mocked Creditor, approves all account-versions by default.

        address[] memory assetAddresses = new address[](3);
        assetAddresses[0] = address(mockERC20.token1);
        assetAddresses[1] = address(mockERC721.nft1);
        assetAddresses[2] = address(mockERC1155.sft1);

        uint256[] memory assetIds = new uint256[](3);
        assetIds[0] = 0;
        assetIds[1] = erc721Id;
        assetIds[2] = 1;

        uint256[] memory assetAmounts = new uint256[](3);
        assetAmounts[0] = erc20Amount;
        assetAmounts[1] = 1;
        assetAmounts[2] = erc1155Amount;

        mockERC20.token1.mint(users.accountOwner, erc20Amount);
        mockERC721.nft1.mint(users.accountOwner, erc721Id);
        mockERC1155.sft1.mint(users.accountOwner, 1, erc1155Amount);
        vm.startPrank(users.accountOwner);
        mockERC20.token1.approve(address(account), type(uint256).max);
        mockERC721.nft1.setApprovalForAll(address(account), true);
        mockERC1155.sft1.setApprovalForAll(address(account), true);
        vm.stopPrank();

        vm.prank(users.accountOwner);
        account.deposit(assetAddresses, assetIds, assetAmounts);

        // Mock initial debt.
        creditorStable1.setOpenPosition(address(account), debt);

        Checks memory checkBefore = createCompareStruct();

        bytes32[] memory proofs = new bytes32[](0);

        vm.warp(time);

        // When: "users.accountOwner" Upgrade the account to AccountLogicMockLogic.
        // Then: The hook on the new logic is called with the old parameters.
        vm.expectCall(
            address(account),
            abi.encodeCall(account.upgradeHook, (address(accountV5Logic), address(registry), 5, bytes("")))
        );
        vm.startPrank(users.accountOwner);
        vm.expectEmit(true, true, true, true);
        emit Factory.AccountUpgraded(address(account), factory.latestAccountVersion());
        factory.upgradeAccountVersion(address(account), factory.latestAccountVersion(), proofs);
        vm.stopPrank();

        // Then: Hook on new logic contract was called.
        assertEq(AccountLogicMock(address(account)).storageV2(), 5);

        // And: Proxy formwards calls to new logic contract.
        assertEq(AccountLogicMock(address(account)).returnFive(), 5);

        // And: The storage slots of all persisted data on the proxy contract are not overwritten.
        Checks memory checkAfter = createCompareStruct();
        assertEq(keccak256(abi.encode(checkAfter)), keccak256(abi.encode(checkBefore)));

        // And: The Account version is updated.
        assertEq(account.ACCOUNT_VERSION(), factory.latestAccountVersion());

        // And: lastActionTimestamp is updated.
        assertEq(account.lastActionTimestamp(), time);
    }

    function testFuzz_Success_upgradeAccount_NewRegistry(uint256 newVersion, bytes calldata data) public {
        // Given: An Account with a numeraire.
        vm.prank(users.accountOwner);
        account.setNumeraire(address(mockERC20.stable1));

        // And: A new Registry that can price the numeraire.
        RegistryL2Extension newRegistry =
            new RegistryL2Extension(users.owner, address(factory), address(sequencerUptimeOracle));
        vm.prank(users.owner);
        newRegistry.addAssetModule(address(erc20AM));
        vm.prank(address(erc20AM));
        newRegistry.addAsset(1, address(mockERC20.stable1));

        // When: The Factory calls "upgradeAccount" on the Account.
        // Then: The hook on the new logic is called with the old parameters.
        vm.expectCall(
            address(account), abi.encodeCall(account.upgradeHook, (address(accountV5Logic), address(registry), 5, data))
        );
        vm.prank(address(factory));
        account.upgradeAccount(address(accountLogicMock), address(newRegistry), newVersion, data);

        // And: The Registry is updated and the numeraire is unchanged.
        assertEq(account.registry(), address(newRegistry));
        assertEq(account.numeraire(), address(mockERC20.stable1));
    }
}
