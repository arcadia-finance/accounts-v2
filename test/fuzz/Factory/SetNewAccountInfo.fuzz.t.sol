/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { AccountLogicMock } from "../../utils/mocks/accounts/AccountLogicMock.sol";
import { AccountVariableVersion } from "../../utils/mocks/accounts/AccountVariableVersion.sol";
import { Constants } from "../../utils/Constants.sol";
import { Factory } from "../../../src/Factory.sol";
import { Factory_Fuzz_Test } from "./_Factory.fuzz.t.sol";
import { FactoryErrors } from "../../../src/libraries/Errors.sol";
import { RegistryL2, RegistryL2Extension } from "../../utils/extensions/RegistryL2Extension.sol";

/**
 * @notice Fuzz tests for the function "setNewAccountInfo" of contract "Factory".
 */
// forge-lint: disable-next-item(unsafe-typecast)
contract SetNewAccountInfo_Factory_Fuzz_Test is Factory_Fuzz_Test {
    /* ///////////////////////////////////////////////////////////////
                              VARIABLES
    /////////////////////////////////////////////////////////////// */

    AccountVariableVersion internal accountVarVersion;
    RegistryL2Extension internal registry2;

    /* ///////////////////////////////////////////////////////////////
                              SETUP
    /////////////////////////////////////////////////////////////// */

    function setUp() public override {
        Factory_Fuzz_Test.setUp();

        accountVarVersion = new AccountVariableVersion(1, address(factory));
    }

    /*//////////////////////////////////////////////////////////////
                              TESTS
    //////////////////////////////////////////////////////////////*/
    function testFuzz_Revert_setNewAccountInfo_NonOwner(address unprivilegedAddress_, address logic) public {
        vm.assume(unprivilegedAddress_ != users.owner);
        vm.assume(logic != address(registry));

        vm.startPrank(unprivilegedAddress_);
        vm.expectRevert("UNAUTHORIZED");
        factory.setNewAccountInfo(address(registry), logic, Constants.ROOT, "");
        vm.stopPrank();
    }

    function testFuzz_Revert_setNewAccountInfo_VersionRootIsZero(address registry_, address logic) public {
        vm.assume(logic != address(registry));

        vm.startPrank(users.owner);
        vm.expectRevert(FactoryErrors.VersionRootIsZero.selector);
        factory.setNewAccountInfo(registry_, logic, bytes32(0), "");
        vm.stopPrank();
    }

    function testFuzz_Revert_setNewAccountInfo_LogicAddressIsZero(address registry_, bytes32 versionRoot) public {
        vm.assume(versionRoot != bytes32(0));

        vm.startPrank(users.owner);
        vm.expectRevert(FactoryErrors.ImplIsZero.selector);
        factory.setNewAccountInfo(registry_, address(0), versionRoot, "");
        vm.stopPrank();
    }

    function testFuzz_Revert_setNewAccountInfo_InvalidAccountContract(address newAssetAddress, address logic) public {
        vm.assume(!isPrecompile(logic));
        vm.assume(logic != address(factory));
        vm.assume(logic != address(registry));
        vm.assume(logic != address(vm));
        vm.assume(logic != address(accountV5Logic));
        vm.assume(logic != address(account));
        vm.assume(logic != address(sequencerUptimeOracle));
        vm.assume(logic != address(accountVarVersion));
        vm.assume(logic != address(0));
        vm.assume(newAssetAddress != address(0));

        vm.startPrank(users.owner);
        registry2 = new RegistryL2Extension(users.owner, address(factory), address(sequencerUptimeOracle));
        if (logic.code.length == 0 && !isPrecompile(logic)) {
            vm.expectRevert(bytes(""));
        } else {
            try AccountLogicMock(logic).ACCOUNT_VERSION() returns (uint256) {
                vm.assume(false);
            } catch { }
            vm.expectRevert(bytes(""));
        }
        factory.setNewAccountInfo(address(registry2), logic, Constants.ROOT, "");
        vm.stopPrank();
    }

    function testFuzz_Revert_setNewAccountInfo_InvalidAccountVersion() public {
        AccountLogicMock newAccountLogicMock =
            new AccountLogicMock(factory.latestAccountVersion() + 1, address(factory));
        AccountLogicMock newAccountLogicMock2 =
            new AccountLogicMock(factory.latestAccountVersion() + 1, address(factory));

        vm.startPrank(users.owner);
        //first set an actual version 2
        factory.setNewAccountInfo(address(registry), address(newAccountLogicMock), Constants.ROOT, "");
        //then try to register another account logic address which has version 2 in its bytecode
        vm.expectRevert(FactoryErrors.VersionMismatch.selector);
        factory.setNewAccountInfo(address(registry), address(newAccountLogicMock2), Constants.ROOT, "");
        vm.stopPrank();
    }

    function testFuzz_Revert_setNewAccountInfo_NotNextAccountVersion(uint16 accountVersion) public {
        // Given: An implementation with a version that is not the next version.
        vm.assume(accountVersion != factory.latestAccountVersion() + 1);
        accountVarVersion.setAccountVersion(accountVersion);

        // When: The owner sets the implementation as new Account version.
        // Then: It reverts.
        vm.prank(users.owner);
        vm.expectRevert(FactoryErrors.VersionMismatch.selector);
        factory.setNewAccountInfo(address(registry), address(accountVarVersion), Constants.ROOT, "");
    }

    function testFuzz_Revert_setNewAccountInfo_InvalidAccountFactory(address nonFactory) public {
        vm.assume(nonFactory != address(factory));

        AccountLogicMock badAccount = new AccountLogicMock(factory.latestAccountVersion() + 1, nonFactory);

        vm.prank(users.owner);
        vm.expectRevert(FactoryErrors.FactoryMismatch.selector);
        factory.setNewAccountInfo(address(registry), address(badAccount), Constants.ROOT, "");
    }

    function testFuzz_Revert_setNewAccountInfo_InvalidRegistryFactory(address nonFactory) public {
        vm.assume(nonFactory != address(factory));

        AccountLogicMock account_ = new AccountLogicMock(factory.latestAccountVersion() + 1, address(factory));
        RegistryL2 badRegistry = new RegistryL2(users.owner, nonFactory, address(sequencerUptimeOracle));

        vm.prank(users.owner);
        vm.expectRevert(FactoryErrors.FactoryMismatch.selector);
        factory.setNewAccountInfo(address(badRegistry), address(account_), Constants.ROOT, "");
    }

    function testFuzz_Revert_setNewAccountInfo_NonContractRegistry(address registry_, bytes32 versionRoot) public {
        // Given: A Registry without code.
        vm.assume(registry_.code.length == 0);
        vm.assume(!isPrecompile(registry_));
        vm.assume(versionRoot != bytes32(0));
        accountVarVersion.setAccountVersion(factory.latestAccountVersion() + 1);

        // When: The owner sets a new Account version with the Registry.
        // Then: It reverts.
        vm.prank(users.owner);
        vm.expectRevert(bytes(""));
        factory.setNewAccountInfo(registry_, address(accountVarVersion), versionRoot, "");
    }

    function testFuzz_Success_setNewAccountInfo_FirstVersion(bytes32 versionRoot, bytes calldata data) public {
        // Given: A Factory without Account versions.
        vm.assume(versionRoot != bytes32(0));
        Factory factory_ = new Factory(users.owner);
        accountVarVersion.setFactory(address(factory_));
        registry2 = new RegistryL2Extension(users.owner, address(factory_), address(sequencerUptimeOracle));

        // When: The owner sets the first Account version.
        // Then: The correct event is emitted.
        vm.prank(users.owner);
        vm.expectEmit(address(factory_));
        emit Factory.AccountVersionAdded(1, address(registry2), address(accountVarVersion));
        factory_.setNewAccountInfo(address(registry2), address(accountVarVersion), versionRoot, data);

        // And: The version is stored.
        assertEq(factory_.latestAccountVersion(), 1);
        assertEq(factory_.versionRoot(), versionRoot);
        (address registry_, address implementation, bytes memory data_) = factory_.versionInformation(1);
        assertEq(registry_, address(registry2));
        assertEq(implementation, address(accountVarVersion));
        assertEq(data_, data);
    }

    function testFuzz_Success_setNewAccountInfo(address logic, bytes calldata data) public {
        vm.assume(!isPrecompile(logic));
        vm.assume(logic != address(factory));
        vm.assume(logic != address(registry));
        vm.assume(logic != address(vm));
        vm.assume(logic != address(accountV5Logic));
        vm.assume(logic != address(account));
        vm.assume(logic != address(sequencerUptimeOracle));
        vm.assume(logic != address(accountVarVersion));
        vm.assume(logic != address(0));

        uint256 latestAccountVersionPre = factory.latestAccountVersion();
        bytes memory code = address(accountVarVersion).code;
        vm.etch(logic, code);
        AccountVariableVersion(logic).setAccountVersion(latestAccountVersionPre + 1);
        AccountVariableVersion(logic).setFactory(address(factory));

        vm.prank(users.owner);
        registry2 = new RegistryL2Extension(users.owner, address(factory), address(sequencerUptimeOracle));
        vm.assume(logic != address(registry2));

        vm.startPrank(users.owner);
        vm.expectEmit(true, true, true, true);
        // forge-lint: disable-next-item(unsafe-typecast)
        emit Factory.AccountVersionAdded(uint16(latestAccountVersionPre + 1), address(registry2), logic);
        factory.setNewAccountInfo(address(registry2), logic, Constants.ROOT, data);
        vm.stopPrank();

        assertEq(factory.versionRoot(), Constants.ROOT);
        (address registry_, address addresslogic_, bytes memory data_) =
            factory.versionInformation(latestAccountVersionPre + 1);
        assertEq(registry_, address(registry2));
        assertEq(addresslogic_, logic);
        assertEq(data_, data);
        assertEq(factory.latestAccountVersion(), latestAccountVersionPre + 1);
    }
}
