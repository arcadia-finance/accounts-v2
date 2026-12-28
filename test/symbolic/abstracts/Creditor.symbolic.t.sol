/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { CallsMock } from "../registries/CallsMock.sol";
import { Creditor } from "../../../src/abstracts/Creditor.sol";
import { CreditorHarness } from "./CreditorHarness.sol";
import { Symbolic_Test } from "../Symbolic.t.sol";
import { Vm } from "../../../lib/forge-std/src/Vm.sol";

/**
 * @notice Symbolic tests for the contract "Creditor".
 */
contract Creditor_Symbolic_Test is Symbolic_Test {
    /* //////////////////////////////////////////////////////////////
                                CONSTANTS
    ////////////////////////////////////////////////////////////// */

    bytes32 internal constant CALLBACK_ACCOUNT_SLOT = bytes32(uint256(1));
    uint256 internal constant IS_VALID_VERSION_SLOT = 2;
    bytes32 internal constant RISK_MANAGER_SLOT = 0;

    /* //////////////////////////////////////////////////////////////
                             TEST CONTRACTS
    ////////////////////////////////////////////////////////////// */

    CallsMock internal calls;
    CreditorHarness internal creditor;

    /* //////////////////////////////////////////////////////////////
                                  SETUP
    ////////////////////////////////////////////////////////////// */

    function setUp() public {
        calls = new CallsMock();
        creditor = new CreditorHarness(address(this), calls);
    }

    /* //////////////////////////////////////////////////////////////
                              HELPER FUNCTIONS
    ////////////////////////////////////////////////////////////// */

    function toCallbackData(uint256 count, uint256[2] memory words) internal pure returns (bytes memory) {
        // Stages callback data of zero, one or two words.
        vm.assume(count <= 2);
        if (count == 0) return "";
        if (count == 1) return abi.encode(words[0]);
        return abi.encode(words);
    }

    /* //////////////////////////////////////////////////////////////
                                  TESTS
    ////////////////////////////////////////////////////////////// */

    function prove_constructor_SetsTheRiskManager(address riskManager) public {
        // Given: Any Risk Manager.
        // When: Deploying the Creditor.
        vm.recordLogs();
        CreditorHarness deployed = new CreditorHarness(riskManager, calls);

        // Then: It is stored, and nothing else.
        assertEq(vm.load(address(deployed), RISK_MANAGER_SLOT), toWord(riskManager));
        assertEq(vm.load(address(deployed), CALLBACK_ACCOUNT_SLOT), 0);

        // And: It is emitted.
        Vm.Log[] memory logs = vm.getRecordedLogs();
        assertEq(logs.length, 1);
        assertEq(logs[0].topics.length, 1);
        assertEq(logs[0].topics[0], Creditor.RiskManagerUpdated.selector);
        assertEq(keccak256(logs[0].data), keccak256(abi.encode(riskManager)));
    }

    function prove_riskManager_isValidVersion_ReadTheirWords(uint256 accountVersion, uint256[2] memory words) public {
        // Given: Any words of the Risk Manager and of the version.
        bytes32 versionSlot = keccak256(abi.encode(accountVersion, IS_VALID_VERSION_SLOT));
        vm.store(address(creditor), RISK_MANAGER_SLOT, bytes32(words[0]));
        vm.store(address(creditor), versionSlot, bytes32(words[1]));

        // When: Reading them.
        // Then: Each is its own part of its own word.
        assertEq(creditor.riskManager(), address(uint160(words[0])));
        assertEq(creditor.isValidVersion(accountVersion), uint8(words[1]) != 0);
    }

    function prove_setRiskManager_StoresTheRiskManager(
        address riskManager,
        bytes32 word,
        bytes32 otherSlot,
        bytes32 otherWord
    ) public {
        // Given: Any current Risk Manager, and any word in any other slot.
        vm.assume(otherSlot != RISK_MANAGER_SLOT);
        vm.store(address(creditor), RISK_MANAGER_SLOT, word);
        vm.store(address(creditor), otherSlot, otherWord);

        // When: Setting the Risk Manager.
        vm.recordLogs();
        creditor.setRiskManager(riskManager);

        // Then: It is stored, and nothing else.
        assertEq(creditor.riskManager(), riskManager);
        assertEq(vm.load(address(creditor), otherSlot), otherWord);

        // And: It is emitted.
        Vm.Log[] memory logs = vm.getRecordedLogs();
        assertEq(logs.length, 1);
        assertEq(logs[0].topics.length, 1);
        assertEq(logs[0].topics[0], Creditor.RiskManagerUpdated.selector);
        assertEq(keccak256(logs[0].data), keccak256(abi.encode(riskManager)));
    }

    function prove_setAccountVersion_StoresTheFlagOfTheVersion(
        uint256 accountVersion,
        bool isValid,
        bytes32 word,
        bytes32 otherSlot,
        bytes32 otherWord
    ) public {
        // Given: Any current flag of the version, and any word in any other slot.
        bytes32 versionSlot = keccak256(abi.encode(accountVersion, IS_VALID_VERSION_SLOT));
        vm.assume(otherSlot != versionSlot);
        vm.store(address(creditor), versionSlot, word);
        vm.store(address(creditor), otherSlot, otherWord);

        // When: Setting the flag of the version.
        vm.recordLogs();
        creditor.setAccountVersion(accountVersion, isValid);

        // Then: It is stored, and nothing else.
        assertEq(creditor.isValidVersion(accountVersion), isValid);
        assertEq(vm.load(address(creditor), otherSlot), otherWord);

        // And: It is emitted.
        Vm.Log[] memory logs = vm.getRecordedLogs();
        assertEq(logs.length, 1);
        assertEq(logs[0].topics.length, 2);
        assertEq(logs[0].topics[0], Creditor.ValidAccountVersionsUpdated.selector);
        assertEq(uint256(logs[0].topics[1]), accountVersion);
        assertEq(keccak256(logs[0].data), keccak256(abi.encode(isValid)));
    }

    function prove_flashActionCallback_RevertsForAnotherCallerThanTheCallbackAccount(
        address caller,
        bytes32 word,
        uint256 count,
        uint256[2] memory words
    ) public {
        // Given: Another caller than the Account that can call back.
        vm.assume(caller != address(uint160(uint256(word))));
        vm.store(address(creditor), CALLBACK_ACCOUNT_SLOT, word);
        bytes memory callbackData = toCallbackData(count, words);

        // When: It calls back with any data.
        vm.prank(caller);
        (bool success, bytes memory result) =
            address(creditor).call(abi.encodeCall(Creditor.flashActionCallback, (callbackData)));

        // Then: It reverts.
        assertFalse(success);
        assertEq(result, abi.encodeWithSelector(Creditor.Unauthorized.selector));
    }

    function prove_flashActionCallback_ResetsTheCallbackAccountAndCallsBackOnce(
        address account,
        uint256 count,
        uint256[2] memory words,
        CallsMock.Answer memory answer,
        bytes32 otherSlot,
        bytes32 otherWord
    ) public {
        // Given: Any Account that can call back, any answer, and any word in any other slot.
        vm.assume(otherSlot != CALLBACK_ACCOUNT_SLOT);
        vm.store(address(creditor), otherSlot, otherWord);
        vm.store(address(creditor), CALLBACK_ACCOUNT_SLOT, toWord(account));
        calls.addAnswer(answer);
        bytes memory callbackData = toCallbackData(count, words);

        // When: It calls back with any data.
        vm.prank(account);
        (bool success, bytes memory result) =
            address(creditor).call(abi.encodeCall(Creditor.flashActionCallback, (callbackData)));

        // Then: It reverts exactly when the callback does, with its reason.
        assertEq(success, !answer.reverts);
        assertEq(vm.load(address(creditor), otherSlot), otherWord);
        if (!success) {
            assertEq(keccak256(result), keccak256(abi.encode(answer.word0, answer.word1)));
            assertEq(vm.load(address(creditor), CALLBACK_ACCOUNT_SLOT), toWord(account));
            return;
        }

        // And: Else the Account is reset before the one callback with the Account and the data.
        assertEq(result.length, 0);
        assertEq(vm.load(address(creditor), CALLBACK_ACCOUNT_SLOT), 0);
        assertEq(calls.callsLength(), 1);
        (bytes32 dataHash, address callee) = calls.calls(0);
        assertEq(dataHash, keccak256(abi.encode(address(0), account, callbackData)));
        assertEq(callee, address(creditor));
    }
}
