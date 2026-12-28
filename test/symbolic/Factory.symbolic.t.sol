/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { BaseGuardian } from "../../src/guardians/BaseGuardian.sol";
import { CalleeMock } from "./accounts/CalleeMock.sol";
import { CreateProxyLib } from "../../src/libraries/CreateProxyLib.sol";
import { ERC721, ERC721TokenReceiver } from "../../lib/solmate/src/tokens/ERC721.sol";
import { ExternalCalls_Symbolic_Test } from "./accounts/ExternalCalls.symbolic.t.sol";
import { Factory } from "../../src/Factory.sol";
import { FactoryErrors, GuardianErrors } from "../../src/libraries/Errors.sol";
import { FactoryGuardian } from "../../src/guardians/FactoryGuardian.sol";
import { IAccount } from "../../src/interfaces/IAccount.sol";
import { IRegistry } from "../../src/interfaces/IRegistry.sol";
import { Owned } from "../../lib/solmate/src/auth/Owned.sol";
import { stdError } from "../../lib/forge-std/src/StdError.sol";
import { Vm } from "../../lib/forge-std/src/Vm.sol";

/**
 * @notice Symbolic tests for the contract "Factory".
 */
/// forge-config: default.symbolic.max_depth = 100000
contract Factory_Symbolic_Test is ExternalCalls_Symbolic_Test {
    /* //////////////////////////////////////////////////////////////
                                CONSTANTS
    ////////////////////////////////////////////////////////////// */

    bytes32 internal constant OWNER_SLOT = bytes32(uint256(6));
    bytes32 internal constant GUARDIAN_SLOT = bytes32(uint256(7));
    bytes32 internal constant BASE_URI_SLOT = bytes32(uint256(8));
    bytes32 internal constant VERSION_ROOT_SLOT = bytes32(uint256(9));
    bytes32 internal constant ALL_ACCOUNTS_SLOT = bytes32(uint256(10));
    bytes32 internal constant IMPLEMENTATION_SLOT = bytes32(uint256(keccak256("eip1967.proxy.implementation")) - 1);

    /* //////////////////////////////////////////////////////////////
                                 STRUCTS
    ////////////////////////////////////////////////////////////// */

    struct State {
        address owner;
        address guardian;
        uint96 pauseTimestamp;
        bool createPaused;
        uint88 latestAccountVersion;
    }

    struct Creation {
        address caller;
        uint32 userSalt;
        uint256 accountVersion;
        address creditor;
        uint256 accountsLength;
        uint256 balance;
        bool blocked;
        address registry;
    }

    struct NewVersion {
        bool withImplementation;
        bytes32 versionRoot;
        uint256 accountVersion;
        address implementationFactory;
        address registryFactory;
    }

    struct Upgrade {
        address owner;
        address caller;
        uint256 id;
        uint256 version;
        bool blocked;
        uint256 currentVersion;
        bytes32 versionRoot;
        bool isVersionRoot;
        address registry;
        address implementation;
        bytes32 data;
    }

    struct Transfer {
        uint256 id;
        uint256 accountsLength;
        address owner;
        address approved;
        bool isApprovedForAll;
        uint256 balanceFrom;
        uint256 balanceTo;
        address caller;
        address from;
        address to;
        bool toReceiver;
        bytes4 received;
    }

    /* //////////////////////////////////////////////////////////////
                             TEST CONTRACTS
    ////////////////////////////////////////////////////////////// */

    address internal account;
    Factory internal factory;
    address internal implementation;
    address internal receiver;
    address internal registry;

    /* //////////////////////////////////////////////////////////////
                                  SETUP
    ////////////////////////////////////////////////////////////// */

    function setUp() public override {
        super.setUp();
        account = address(new CalleeMock(address(calls)));
        implementation = address(new CalleeMock(address(calls)));
        receiver = address(new CalleeMock(address(calls)));
        registry = address(new CalleeMock(address(calls)));
        factory = new Factory(address(this));
    }

    /* //////////////////////////////////////////////////////////////
                              HELPER FUNCTIONS
    ////////////////////////////////////////////////////////////// */

    function ownerOfSlot(uint256 id) internal pure returns (bytes32 slot) {
        slot = keccak256(abi.encode(id, 2));
    }

    function balanceOfSlot(address owner) internal pure returns (bytes32 slot) {
        slot = keccak256(abi.encode(owner, 3));
    }

    function getApprovedSlot(uint256 id) internal pure returns (bytes32 slot) {
        slot = keccak256(abi.encode(id, 4));
    }

    function isApprovedForAllSlot(address owner, address operator) internal pure returns (bytes32 slot) {
        slot = keccak256(abi.encode(operator, keccak256(abi.encode(owner, 5))));
    }

    function allAccountsSlot(uint256 index) internal pure returns (bytes32 slot) {
        unchecked {
            slot = addToSlot(keccak256(abi.encode(ALL_ACCOUNTS_SLOT)), index);
        }
    }

    function accountVersionBlockedSlot(uint256 version) internal pure returns (bytes32 slot) {
        slot = keccak256(abi.encode(version, 11));
    }

    function accountIndexSlot(address account_) internal pure returns (bytes32 slot) {
        slot = keccak256(abi.encode(account_, 12));
    }

    function versionInformationSlot(uint256 version, uint256 field) internal pure returns (bytes32 slot) {
        unchecked {
            slot = addToSlot(keccak256(abi.encode(version, 13)), field);
        }
    }

    function guardianWord(State memory state) internal pure returns (bytes32 word) {
        word = bytes32(
            uint256(state.latestAccountVersion) << 168 | uint256(toWord(state.createPaused)) << 160
                | uint256(uint160(state.guardian))
        );
    }

    function setState(State memory state) internal {
        // Stages any owner, guardian, pause state and latest version.
        vm.store(
            address(factory), OWNER_SLOT, bytes32(uint256(state.pauseTimestamp) << 160 | uint256(uint160(state.owner)))
        );
        vm.store(address(factory), GUARDIAN_SLOT, guardianWord(state));
    }

    function assertState(State memory state) internal view {
        assertEq(
            vm.load(address(factory), OWNER_SLOT),
            bytes32(uint256(state.pauseTimestamp) << 160 | uint256(uint160(state.owner)))
        );
        assertEq(vm.load(address(factory), GUARDIAN_SLOT), guardianWord(state));
    }

    function setTransfer(Transfer memory transfer) internal {
        // Stages an account with an id of at most two, any number of accounts and approvals.
        vm.assume(transfer.id <= 2 && transfer.accountsLength <= type(uint64).max);
        uint256 id;
        while (id < transfer.id) ++id;
        transfer.id = id;
        vm.store(address(factory), ALL_ACCOUNTS_SLOT, bytes32(transfer.accountsLength));
        if (id > 0) vm.store(address(factory), allAccountsSlot(id - 1), toWord(account));
        vm.store(address(factory), accountIndexSlot(account), bytes32(id));
        vm.store(address(factory), ownerOfSlot(id), toWord(transfer.owner));
        vm.store(address(factory), getApprovedSlot(id), toWord(transfer.approved));
        vm.store(
            address(factory), isApprovedForAllSlot(transfer.from, transfer.caller), toWord(transfer.isApprovedForAll)
        );
        vm.store(address(factory), balanceOfSlot(transfer.from), bytes32(transfer.balanceFrom));
        vm.store(address(factory), balanceOfSlot(transfer.to), bytes32(transfer.balanceTo));
        transfer.balanceFrom = uint256(vm.load(address(factory), balanceOfSlot(transfer.from)));
    }

    function setRecipient(Transfer memory transfer) internal view {
        // Stages a recipient that is a contract, an address without code or the account itself.
        if (transfer.toReceiver) transfer.to = receiver;
        else vm.assume(transfer.to.code.length == 0 || transfer.to == account);
    }

    function setUpgrade(uint256 version, uint256 currentVersion) internal {
        vm.store(address(factory), accountIndexSlot(account), bytes32(uint256(1)));
        vm.store(address(factory), ownerOfSlot(1), toWord(address(this)));
        vm.store(address(factory), accountVersionBlockedSlot(version), 0);
        vm.store(address(factory), versionInformationSlot(version, 0), toWord(registry));
        vm.store(address(factory), versionInformationSlot(version, 1), toWord(implementation));
        vm.store(address(factory), versionInformationSlot(version, 2), 0);
        Revert memory answer;
        for (uint256 callsLength; callsLength < 2; ++callsLength) {
            addViewAnswer(
                account, abi.encodeCall(IAccount.ACCOUNT_VERSION, ()), callsLength, answer, abi.encode(currentVersion)
            );
            addAnswer(answer, "");
        }
    }

    function toProofs(bytes32[2] memory path, uint256 length) internal pure returns (bytes32[] memory proofs) {
        proofs = new bytes32[](length);
        for (uint256 i; i < length; ++i) {
            proofs[i] = path[i];
        }
    }

    function toNode(bytes32 leaf, bytes32 sibling) internal pure returns (bytes32) {
        if (leaf > sibling) return keccak256(abi.encode(sibling, leaf));
        return keccak256(abi.encode(leaf, sibling));
    }

    function upgradeAccountVersion(uint256 version, bytes32 versionRoot, bytes32[] memory proofs)
        internal
        returns (bool success, bytes memory result)
    {
        vm.store(address(factory), VERSION_ROOT_SLOT, versionRoot);
        (success, result) =
            address(factory).call(abi.encodeCall(Factory.upgradeAccountVersion, (account, version, proofs)));
    }

    function assertTransfer(Transfer memory transfer) internal view {
        assertEq(vm.load(address(factory), ownerOfSlot(transfer.id)), toWord(transfer.to));
        assertEq(vm.load(address(factory), getApprovedSlot(transfer.id)), 0);
        unchecked {
            if (transfer.from != transfer.to) {
                --transfer.balanceFrom;
                ++transfer.balanceTo;
            }
        }
        assertEq(uint256(vm.load(address(factory), balanceOfSlot(transfer.from))), transfer.balanceFrom);
        assertEq(uint256(vm.load(address(factory), balanceOfSlot(transfer.to))), transfer.balanceTo);
        bytes32[] memory slots = new bytes32[](4);
        slots[0] = ownerOfSlot(transfer.id);
        slots[1] = getApprovedSlot(transfer.id);
        slots[2] = balanceOfSlot(transfer.from);
        slots[3] = balanceOfSlot(transfer.to);
        assertWritesOnly(address(factory), slots);

        Vm.Log[] memory logs = vm.getRecordedLogs();
        assertEq(logs.length, 1);
        assertEq(logs[0].topics.length, 4);
        assertEq(logs[0].topics[0], ERC721.Transfer.selector);
        assertEq(logs[0].topics[1], toWord(transfer.from));
        assertEq(logs[0].topics[2], toWord(transfer.to));
        assertEq(uint256(logs[0].topics[3]), transfer.id);
    }

    function assertWritesOnly(bytes32 slot) internal view {
        bytes32[] memory slots = new bytes32[](1);
        slots[0] = slot;
        assertWritesOnly(address(factory), slots);
    }

    function assertSafeTransferFrom(
        Transfer memory transfer,
        Revert[3] memory answers,
        bytes memory call_,
        bool byAccount,
        bytes memory data
    ) internal {
        addAnswer(answers[0], "");
        addAnswer(answers[1], "");
        addAnswer(answers[2], abi.encode(transfer.received));

        vm.record();
        vm.recordLogs();
        vm.prank(transfer.caller);
        (bool success, bytes memory result) = address(factory).call(call_);

        bytes memory expected;
        if (byAccount && transfer.to == account) {
            expected = abi.encodeWithSelector(FactoryErrors.InvalidRecipient.selector);
        } else if (transfer.id == 0) {
            expected = stdError.arithmeticError;
        } else if (transfer.id > transfer.accountsLength) {
            expected = stdError.indexOOBError;
        } else if (transfer.to == account) {
            expected = abi.encodeWithSelector(FactoryErrors.InvalidRecipient.selector);
        } else if (answers[0].reverts) {
            expected = abi.encode(answers[0].reason);
        } else if (answers[1].reverts) {
            expected = abi.encode(answers[1].reason);
        } else if (transfer.from != transfer.owner) {
            expected = toError("WRONG_FROM");
        } else if (transfer.to == address(0)) {
            expected = toError("INVALID_RECIPIENT");
        } else if (
            transfer.caller != transfer.from && !transfer.isApprovedForAll && transfer.caller != transfer.approved
        ) {
            expected = toError("NOT_AUTHORIZED");
        } else if (transfer.toReceiver && answers[2].reverts) {
            expected = abi.encode(answers[2].reason);
        } else if (transfer.toReceiver && transfer.received != ERC721TokenReceiver.onERC721Received.selector) {
            expected = toError("UNSAFE_RECIPIENT");
        }
        assertEq(success, expected.length == 0);
        if (!success) {
            assertEq(keccak256(result), keccak256(expected));
            return;
        }

        assertEq(calls.callsLength(), transfer.toReceiver ? 3 : 2);
        assertCall(0, account, 0, abi.encodeCall(IAccount.transferOwnership, (transfer.to)));
        assertCall(1, account, 0, abi.encodeCall(IAccount.transferOwnership, (transfer.to)));
        if (transfer.toReceiver) {
            assertCall(
                2,
                receiver,
                0,
                abi.encodeCall(
                    ERC721TokenReceiver.onERC721Received, (transfer.caller, transfer.from, transfer.id, data)
                )
            );
        }
        assertTransfer(transfer);
    }

    /* //////////////////////////////////////////////////////////////
                                  TESTS
    ////////////////////////////////////////////////////////////// */

    function prove_constructor_SetsTheOwnerAndTheNames(address owner) public {
        // Given: Any owner.
        // When: Deploying the factory.
        Factory deployed;
        try new Factory(owner) returns (Factory factory_) {
            deployed = factory_;
        } catch { }

        // Then: The owner and the names are set.
        assertTrue(address(deployed) != address(0));
        assertEq(vm.load(address(deployed), OWNER_SLOT), toWord(owner));
        assertEq(deployed.name(), "Arcadia Account");
        assertEq(deployed.symbol(), "ARCADIA");

        // And: There is no guardian, version or account.
        assertEq(vm.load(address(deployed), GUARDIAN_SLOT), 0);
        assertEq(vm.load(address(deployed), BASE_URI_SLOT), 0);
        assertEq(vm.load(address(deployed), VERSION_ROOT_SLOT), 0);
        assertEq(vm.load(address(deployed), ALL_ACCOUNTS_SLOT), 0);
    }

    function prove_createAccount_RevertsAtItsFirstFailingCheckAndAddsTheAccount(
        State memory state,
        Creation memory creation,
        Revert memory answer
    ) public {
        // Given: Any state with at most two accounts, and any version.
        vm.assume(creation.accountsLength <= 2 && (state.latestAccountVersion > 0 || creation.accountVersion > 0));
        setState(state);
        uint256 id = 1;
        while (id <= creation.accountsLength) ++id;
        uint256 version = creation.accountVersion;
        if (version == 0) version = state.latestAccountVersion;
        vm.store(address(factory), accountVersionBlockedSlot(version), toWord(creation.blocked));
        vm.store(address(factory), versionInformationSlot(version, 0), toWord(creation.registry));
        vm.store(address(factory), versionInformationSlot(version, 1), toWord(implementation));
        vm.store(address(factory), ALL_ACCOUNTS_SLOT, bytes32(id - 1));
        vm.store(address(factory), balanceOfSlot(creation.caller), bytes32(creation.balance));
        addAnswer(answer, "");

        // When: Any caller creates an account.
        vm.record();
        vm.recordLogs();
        vm.prank(creation.caller);
        (bool success, bytes memory result) = address(factory)
            .call(
                abi.encodeCall(Factory.createAccount, (creation.userSalt, creation.accountVersion, creation.creditor))
            );

        // Then: It reverts at its first failing check.
        bytes memory expected;
        if (state.createPaused) {
            expected = abi.encodeWithSelector(GuardianErrors.FunctionIsPaused.selector);
        } else if (version > state.latestAccountVersion) {
            expected = abi.encodeWithSelector(FactoryErrors.InvalidAccountVersion.selector);
        } else if (creation.blocked) {
            expected = abi.encodeWithSelector(FactoryErrors.AccountVersionBlocked.selector);
        } else if (creation.caller == address(0)) {
            expected = toError("INVALID_RECIPIENT");
        } else if (answer.reverts) {
            expected = abi.encode(answer.reason);
        }
        assertEq(success, expected.length == 0);
        if (!success) {
            assertEq(keccak256(result), keccak256(expected));
            return;
        }

        // And: Else the account is a proxy of the version, initialised for the caller.
        address created = abi.decode(result, (address));
        assertEq(vm.load(created, IMPLEMENTATION_SLOT), toWord(implementation));
        assertEq(calls.callsLength(), 1);
        assertCall(
            0, created, 0, abi.encodeCall(IAccount.initialize, (creation.caller, creation.registry, creation.creditor))
        );

        // And: The account and its NFT have the next id, and the caller owns the NFT.
        assertEq(uint256(vm.load(address(factory), ALL_ACCOUNTS_SLOT)), id);
        assertEq(vm.load(address(factory), allAccountsSlot(id - 1)), toWord(created));
        assertEq(uint256(vm.load(address(factory), accountIndexSlot(created))), id);
        assertEq(vm.load(address(factory), ownerOfSlot(id)), toWord(creation.caller));
        unchecked {
            assertEq(uint256(vm.load(address(factory), balanceOfSlot(creation.caller))), creation.balance + 1);
        }
        bytes32[] memory slots = new bytes32[](5);
        slots[0] = ALL_ACCOUNTS_SLOT;
        slots[1] = allAccountsSlot(id - 1);
        slots[2] = accountIndexSlot(created);
        slots[3] = ownerOfSlot(id);
        slots[4] = balanceOfSlot(creation.caller);
        assertWritesOnly(address(factory), slots);

        // And: The transfer and the version are the last two events.
        Vm.Log[] memory logs = vm.getRecordedLogs();
        uint256 length = logs.length;
        assertEq(logs[length - 2].emitter, address(factory));
        assertEq(logs[length - 2].topics[0], ERC721.Transfer.selector);
        assertEq(logs[length - 2].topics[1], 0);
        assertEq(logs[length - 2].topics[2], toWord(creation.caller));
        assertEq(uint256(logs[length - 2].topics[3]), id);
        assertEq(logs[length - 1].emitter, address(factory));
        assertEq(logs[length - 1].topics[0], Factory.AccountUpgraded.selector);
        assertEq(logs[length - 1].topics[1], toWord(created));
        assertEq(uint256(logs[length - 1].topics[2]), version);
    }

    function prove_createAccount_DeploysAtTheAddressOfGetAccountAddress(
        address origin,
        uint32 userSalt,
        address versionRegistry
    ) public {
        for (uint256 accountVersion; accountVersion <= 1; ++accountVersion) {
            // Given: A factory with two versions.
            vm.store(address(factory), GUARDIAN_SLOT, bytes32(uint256(2) << 168));
            uint256 version = accountVersion == 0 ? 2 : accountVersion;
            vm.store(address(factory), versionInformationSlot(version, 0), toWord(versionRegistry));
            vm.store(
                address(factory),
                versionInformationSlot(version, 1),
                toWord(accountVersion == 1 ? account : implementation)
            );
            Revert memory answer;
            addAnswer(answer, "");
            address expected = factory.getAccountAddress(origin, userSalt, accountVersion);

            // When: Creating an account of a version, or of the latest, with any origin.
            vm.prank(receiver, origin);
            address created = factory.createAccount(userSalt, accountVersion, address(0));

            // Then: Its address is the one of the view for the origin.
            assertEq(created, expected);
        }
    }

    function prove_createAccount_RevertsForASaltThatIsUsed(uint32 userSalt, address caller, address origin) public {
        // Given: An account of the latest version, created with any salt and origin.
        vm.store(address(factory), GUARDIAN_SLOT, bytes32(uint256(1) << 168));
        vm.store(address(factory), versionInformationSlot(1, 1), toWord(implementation));
        Revert memory answer;
        addAnswer(answer, "");
        vm.prank(receiver, origin);
        factory.createAccount(userSalt, 1, address(0));

        // When: Any caller creates another with the same salt and origin.
        vm.prank(caller, origin);
        (bool success, bytes memory result) =
            address(factory).call(abi.encodeCall(Factory.createAccount, (userSalt, 0, address(0))));

        // Then: It reverts.
        assertFalse(success);
        assertEq(result, abi.encodeWithSelector(CreateProxyLib.ProxyCreationFailed.selector));
    }

    function prove_createAccount_WithoutAnyVersionAddsAnAccountWithoutImplementation(address caller, uint32 userSalt)
        public
    {
        // Given: A factory without any version.
        vm.assume(caller != address(0));

        // When: Any caller creates an account of the latest version.
        vm.prank(caller);
        address created = factory.createAccount(userSalt, 0, address(0));

        // Then: It has no implementation.
        assertEq(vm.load(created, IMPLEMENTATION_SLOT), 0);
        assertEq(factory.ownerOfAccount(created), caller);
    }

    function prove_getAccountAddress_IsTheCreate2AddressOfTheVersion(
        State memory state,
        address user,
        uint32 userSalt,
        uint256 accountVersion,
        address versionImplementation
    ) public {
        // Given: Any implementation of any version.
        setState(state);
        uint256 version = accountVersion == 0 ? state.latestAccountVersion : accountVersion;
        vm.store(address(factory), versionInformationSlot(version, 1), toWord(versionImplementation));

        // When: Getting the address of the account of a user.
        address expected = factory.getAccountAddress(user, userSalt, accountVersion);

        // Then: It is the CREATE2 address of the proxy, for the salt of the user and the origin.
        bytes32 initCodeHash = keccak256(abi.encodePacked(CreateProxyLib.PROXY_BYTECODE, versionImplementation));
        bytes32 salt = keccak256(abi.encodePacked(userSalt, uint32(uint160(user))));
        assertEq(
            expected,
            address(uint160(uint256(keccak256(abi.encodePacked(bytes1(0xff), address(factory), salt, initCodeHash)))))
        );
    }

    function prove_isAccount_ownerOfAccount_allAccounts_accountIndex_ReadTheirWords(
        address account_,
        uint256 index,
        address owner,
        uint256 accountsLength
    ) public {
        // Given: Any index and owner of any address, and any number of accounts.
        vm.store(address(factory), ALL_ACCOUNTS_SLOT, bytes32(accountsLength));
        vm.store(address(factory), allAccountsSlot(3), toWord(account_));
        vm.store(address(factory), accountIndexSlot(account_), bytes32(index));
        vm.store(address(factory), ownerOfSlot(index), toWord(owner));

        // When: Reading them.
        (bool success, bytes memory result) =
            address(factory).staticcall(abi.encodeWithSignature("allAccounts(uint256)", 3));

        // Then: An address is an account when its index is above zero.
        assertEq(factory.isAccount(account_), index > 0);
        assertEq(factory.accountIndex(account_), index);
        assertEq(factory.ownerOfAccount(account_), owner);

        // And: An account is listed below the number of accounts.
        assertEq(factory.allAccountsLength(), accountsLength);
        assertEq(success, accountsLength > 3);
        if (success) assertEq(abi.decode(result, (address)), account_);
        else assertEq(result, "");
    }

    function prove_owner_guardian_createPaused_pauseTimestamp_latestAccountVersion_versionRoot_ReadTheirWords(
        State memory state,
        bytes32 versionRoot,
        uint256 version,
        uint256 blockedWord,
        address[2] memory information
    ) public {
        // Given: Any state.
        setState(state);
        vm.store(address(factory), VERSION_ROOT_SLOT, versionRoot);
        vm.store(address(factory), accountVersionBlockedSlot(version), bytes32(blockedWord));
        vm.store(address(factory), versionInformationSlot(version, 0), toWord(information[0]));
        vm.store(address(factory), versionInformationSlot(version, 1), toWord(information[1]));
        vm.store(address(factory), versionInformationSlot(version, 2), 0);

        // When: Reading it.
        (address registry_, address implementation_, bytes memory data) = factory.versionInformation(version);

        // Then: Every value is its own part of its own word.
        assertEq(factory.owner(), state.owner);
        assertEq(factory.guardian(), state.guardian);
        assertEq(factory.createPaused(), state.createPaused);
        assertEq(factory.pauseTimestamp(), state.pauseTimestamp);
        assertEq(factory.latestAccountVersion(), state.latestAccountVersion);
        assertEq(factory.versionRoot(), versionRoot);
        assertEq(factory.accountVersionBlocked(version), blockedWord % 256 != 0);
        assertEq(registry_, information[0]);
        assertEq(implementation_, information[1]);
        assertEq(data.length, 0);
    }

    function prove_transferFrom_RevertsAtItsFirstFailingCheckAndMovesTheAccountAndItsNft(
        Transfer memory transfer,
        Revert memory answer
    ) public {
        // Given: Any owner, approvals, caller, sender and recipient of an account.
        setTransfer(transfer);
        addAnswer(answer, "");

        // When: The caller transfers the account.
        vm.record();
        vm.recordLogs();
        vm.prank(transfer.caller);
        (bool success, bytes memory result) = address(factory)
            .call(
                abi.encodeWithSignature(
                    "transferFrom(address,address,uint256)", transfer.from, transfer.to, transfer.id
                )
            );

        // Then: It reverts at its first failing check.
        bytes memory expected;
        if (transfer.id == 0) {
            expected = stdError.arithmeticError;
        } else if (transfer.id > transfer.accountsLength) {
            expected = stdError.indexOOBError;
        } else if (transfer.to == account) {
            expected = abi.encodeWithSelector(FactoryErrors.InvalidRecipient.selector);
        } else if (answer.reverts) {
            expected = abi.encode(answer.reason);
        } else if (transfer.from != transfer.owner) {
            expected = toError("WRONG_FROM");
        } else if (transfer.to == address(0)) {
            expected = toError("INVALID_RECIPIENT");
        } else if (
            transfer.caller != transfer.from && !transfer.isApprovedForAll && transfer.caller != transfer.approved
        ) {
            expected = toError("NOT_AUTHORIZED");
        }
        assertEq(success, expected.length == 0);
        if (!success) {
            assertEq(keccak256(result), keccak256(expected));
            return;
        }

        // And: Else the account and its NFT get the recipient as owner, and nothing else changes.
        assertEq(calls.callsLength(), 1);
        assertCall(0, account, 0, abi.encodeCall(IAccount.transferOwnership, (transfer.to)));
        assertTransfer(transfer);
    }

    function prove_safeTransferFrom_ById_RevertsAtItsFirstFailingCheckAndMovesTheAccountAndItsNft(
        Transfer memory transfer,
        Revert[3] memory answers
    ) public {
        // Given: Any owner, approvals, caller, sender and recipient of an account.
        setRecipient(transfer);
        setTransfer(transfer);

        // When: The caller transfers the account by its id.
        // Then: It reverts at its first failing check, else the account and its NFT move.
        bytes memory call_ = abi.encodeWithSignature(
            "safeTransferFrom(address,address,uint256)", transfer.from, transfer.to, transfer.id
        );
        assertSafeTransferFrom(transfer, answers, call_, false, "");
    }

    function prove_safeTransferFrom_ByIdWithData_RevertsAtItsFirstFailingCheckAndMovesTheAccountAndItsNft(
        Transfer memory transfer,
        Revert[3] memory answers,
        bytes32 data
    ) public {
        // Given: Any owner, approvals, caller, sender and recipient of an account.
        setRecipient(transfer);
        setTransfer(transfer);

        // When: The caller transfers the account by its id, with data for the recipient.
        // Then: It reverts at its first failing check, else the account and its NFT move.
        bytes memory call_ = abi.encodeWithSignature(
            "safeTransferFrom(address,address,uint256,bytes)",
            transfer.from,
            transfer.to,
            transfer.id,
            abi.encodePacked(data)
        );
        assertSafeTransferFrom(transfer, answers, call_, false, abi.encodePacked(data));
    }

    function prove_safeTransferFrom_ByAccount_RevertsAtItsFirstFailingCheckAndMovesTheAccountAndItsNft(
        Transfer memory transfer,
        Revert[3] memory answers
    ) public {
        // Given: Any owner, approvals, caller, sender and recipient of an account.
        setRecipient(transfer);
        setTransfer(transfer);

        // When: The caller transfers the account by its address.
        // Then: It reverts at its first failing check, else the account and its NFT move.
        bytes memory call_ =
            abi.encodeWithSignature("safeTransferFrom(address,address,address)", transfer.from, transfer.to, account);
        assertSafeTransferFrom(transfer, answers, call_, true, "");
    }

    function prove_safeTransferAccount_RevertsAtItsFirstFailingCheckAndMovesTheNftOfTheCaller(
        Transfer memory transfer,
        Revert memory answer
    ) public {
        // Given: Any owner, approvals and recipient, and a caller with any id.
        setRecipient(transfer);
        transfer.from = transfer.owner;
        setTransfer(transfer);
        vm.store(address(factory), accountIndexSlot(transfer.caller), bytes32(transfer.id));
        addAnswer(answer, abi.encode(transfer.received));

        // When: The caller transfers its NFT.
        vm.record();
        vm.recordLogs();
        vm.prank(transfer.caller);
        (bool success, bytes memory result) =
            address(factory).call(abi.encodeCall(Factory.safeTransferAccount, (transfer.to)));

        // Then: It reverts at its first failing check.
        bytes memory expected;
        if (transfer.to == address(0) || transfer.to == transfer.caller) {
            expected = abi.encodeWithSelector(FactoryErrors.InvalidRecipient.selector);
        } else if (transfer.id == 0) {
            expected = abi.encodeWithSelector(FactoryErrors.OnlyAccount.selector);
        } else if ((transfer.toReceiver || transfer.to == account) && answer.reverts) {
            expected = abi.encode(answer.reason);
        } else if (
            (transfer.toReceiver || transfer.to == account)
                && transfer.received != ERC721TokenReceiver.onERC721Received.selector
        ) {
            expected = abi.encodeWithSelector(FactoryErrors.UnsafeRecipient.selector);
        }
        assertEq(success, expected.length == 0);
        if (!success) {
            assertEq(keccak256(result), keccak256(expected));
            return;
        }

        // And: Else a recipient with code is called, and the NFT moves.
        bool toContract = transfer.toReceiver || transfer.to == account;
        assertEq(calls.callsLength(), toContract ? 1 : 0);
        if (toContract) {
            assertCall(
                0,
                transfer.to,
                0,
                abi.encodeCall(ERC721TokenReceiver.onERC721Received, (transfer.caller, transfer.owner, transfer.id, ""))
            );
        }
        assertTransfer(transfer);
    }

    function prove_blockAccountVersion_BlocksAnExistingVersionForTheOwner(
        State memory state,
        address caller,
        uint256 version,
        bool blocked
    ) public {
        // Given: Any state, and any flag of the version.
        setState(state);
        vm.store(address(factory), accountVersionBlockedSlot(version), toWord(blocked));

        // When: Any caller blocks the version.
        vm.record();
        vm.recordLogs();
        vm.prank(caller);
        (bool success, bytes memory result) =
            address(factory).call(abi.encodeCall(Factory.blockAccountVersion, (version)));

        // Then: It reverts at its first failing check.
        assertEq(success, caller == state.owner && version != 0 && version <= state.latestAccountVersion);
        if (caller != state.owner) assertEq(result, toError("UNAUTHORIZED"));
        else if (!success) assertEq(result, abi.encodeWithSelector(FactoryErrors.InvalidAccountVersion.selector));

        // And: Else only its flag is set, and a blocked version stays blocked.
        assertEq(uint256(vm.load(address(factory), accountVersionBlockedSlot(version))), success || blocked ? 1 : 0);
        if (!success) return;
        assertWritesOnly(accountVersionBlockedSlot(version));

        // And: The version is emitted.
        Vm.Log[] memory logs = vm.getRecordedLogs();
        assertEq(logs.length, 1);
        assertEq(logs[0].topics[0], Factory.AccountVersionBlocked.selector);
        assertEq(keccak256(logs[0].data), keccak256(abi.encode(version)));
    }

    function prove_upgradeAccountVersion_RevertsAtItsFirstFailingCheckAndForwardsTheVersion(
        Upgrade memory upgrade,
        Revert[2] memory answers
    ) public {
        // Given: An account with any owner and version, and any root and new version.
        bytes32 leaf = keccak256(abi.encode(upgrade.currentVersion, upgrade.version));
        if (upgrade.isVersionRoot) upgrade.versionRoot = leaf;
        else vm.assume(upgrade.versionRoot != leaf);
        vm.store(address(factory), accountIndexSlot(account), bytes32(upgrade.id));
        vm.store(address(factory), ownerOfSlot(upgrade.id), toWord(upgrade.owner));
        vm.store(address(factory), accountVersionBlockedSlot(upgrade.version), toWord(upgrade.blocked));
        vm.store(address(factory), VERSION_ROOT_SLOT, upgrade.versionRoot);
        vm.store(address(factory), versionInformationSlot(upgrade.version, 0), toWord(upgrade.registry));
        vm.store(address(factory), versionInformationSlot(upgrade.version, 1), toWord(upgrade.implementation));
        bytes32 slot = versionInformationSlot(upgrade.version, 2);
        vm.store(address(factory), slot, bytes32(uint256(65)));
        vm.store(address(factory), keccak256(abi.encode(slot)), upgrade.data);
        addViewAnswer(
            account, abi.encodeCall(IAccount.ACCOUNT_VERSION, ()), 0, answers[0], abi.encode(upgrade.currentVersion)
        );
        addAnswer(answers[1], "");

        // When: Any caller upgrades the account.
        vm.record();
        vm.recordLogs();
        vm.prank(upgrade.caller);
        (bool success, bytes memory result) = address(factory)
            .call(abi.encodeCall(Factory.upgradeAccountVersion, (account, upgrade.version, new bytes32[](0))));

        // Then: It reverts at its first failing check.
        bytes memory expected;
        if (upgrade.caller != upgrade.owner) {
            expected = abi.encodeWithSelector(FactoryErrors.OnlyAccountOwner.selector);
        } else if (upgrade.blocked) {
            expected = abi.encodeWithSelector(FactoryErrors.AccountVersionBlocked.selector);
        } else if (answers[0].reverts) {
            expected = abi.encode(answers[0].reason);
        } else if (!upgrade.isVersionRoot) {
            expected = abi.encodeWithSelector(FactoryErrors.InvalidUpgrade.selector);
        } else if (answers[1].reverts) {
            expected = abi.encode(answers[1].reason);
        }
        assertEq(success, expected.length == 0);
        if (!success) {
            assertEq(keccak256(result), keccak256(expected));
            return;
        }

        // And: Else the account gets the information of the version, and nothing is written.
        assertEq(calls.callsLength(), 1);
        assertCall(
            0,
            account,
            0,
            abi.encodeCall(
                IAccount.upgradeAccount,
                (upgrade.implementation, upgrade.registry, upgrade.version, abi.encodePacked(upgrade.data))
            )
        );
        (, bytes32[] memory writes) = vm.accesses(address(factory));
        assertEq(writes.length, 0);

        // And: The version is emitted.
        Vm.Log[] memory logs = vm.getRecordedLogs();
        assertEq(logs.length, 1);
        assertEq(logs[0].topics[0], Factory.AccountUpgraded.selector);
        assertEq(logs[0].topics[1], toWord(account));
        assertEq(uint256(logs[0].topics[2]), uint88(upgrade.version));
    }

    function prove_upgradeAccountVersion_AcceptsTheRootOfAPathOfOneNode(
        uint256 version,
        uint256 currentVersion,
        bytes32[2] memory path
    ) public {
        // Given: An account of the caller, and any path of one node.
        setUpgrade(version, currentVersion);

        // When: The version root is the hash of the sorted pairs up to the root.
        bytes32 versionRoot = toNode(keccak256(abi.encode(currentVersion, version)), path[0]);
        (bool success,) = upgradeAccountVersion(version, versionRoot, toProofs(path, 1));

        // Then: The account is upgraded.
        assertTrue(success);
    }

    function prove_upgradeAccountVersion_AcceptsTheRootOfAPathOfTwoNodes(
        uint256 version,
        uint256 currentVersion,
        bytes32[2] memory path
    ) public {
        // Given: An account of the caller, and any path of two nodes, the first the highest word.
        setUpgrade(version, currentVersion);
        path[0] = bytes32(type(uint256).max);

        // When: The version root is the hash of the sorted pairs up to the root.
        bytes32 versionRoot = toNode(keccak256(abi.encode(currentVersion, version)), path[0]);
        versionRoot = toNode(versionRoot, path[1]);
        (bool success,) = upgradeAccountVersion(version, versionRoot, toProofs(path, 2));

        // Then: The account is upgraded.
        assertTrue(success);
    }

    function prove_upgradeAccountVersion_AcceptsOneVersionRootForAPathOfOneNode(
        uint256 version,
        uint256 currentVersion,
        bytes32[2] memory path,
        bytes32[2] memory versionRoots
    ) public {
        // Given: An account of the caller, any path of one node, and two version roots.
        setUpgrade(version, currentVersion);
        vm.assume(versionRoots[0] != versionRoots[1]);
        bytes32[] memory proofs = toProofs(path, 1);

        // When: The caller upgrades the account with the same path under both.
        (bool success0, bytes memory result0) = upgradeAccountVersion(version, versionRoots[0], proofs);
        (bool success1, bytes memory result1) = upgradeAccountVersion(version, versionRoots[1], proofs);

        // Then: At least one reverts.
        assertFalse(success0 && success1);
        if (!success0) assertEq(result0, abi.encodeWithSelector(FactoryErrors.InvalidUpgrade.selector));
        if (!success1) assertEq(result1, abi.encodeWithSelector(FactoryErrors.InvalidUpgrade.selector));
    }

    function prove_upgradeAccountVersion_AcceptsOneVersionRootForAPathOfTwoNodes(
        uint256 version,
        uint256 currentVersion,
        bytes32[2] memory path,
        bytes32[2] memory versionRoots
    ) public {
        // Given: An account of the caller, any path of two nodes, and two version roots.
        setUpgrade(version, currentVersion);
        vm.assume(versionRoots[0] != versionRoots[1]);
        bytes32[] memory proofs = toProofs(path, 2);

        // When: The caller upgrades the account with the same path under both.
        (bool success0, bytes memory result0) = upgradeAccountVersion(version, versionRoots[0], proofs);
        (bool success1, bytes memory result1) = upgradeAccountVersion(version, versionRoots[1], proofs);

        // Then: At least one reverts.
        assertFalse(success0 && success1);
        if (!success0) assertEq(result0, abi.encodeWithSelector(FactoryErrors.InvalidUpgrade.selector));
        if (!success1) assertEq(result1, abi.encodeWithSelector(FactoryErrors.InvalidUpgrade.selector));
    }

    function prove_setNewAccountInfo_RevertsAtItsFirstFailingCheckAndAddsTheNextVersion(
        State memory state,
        address caller,
        bytes32 versionRoot,
        NewVersion memory newVersion,
        bytes32 data,
        Revert[3] memory answers
    ) public {
        // Given: Any state, and any answers of the implementation and the registry.
        setState(state);
        vm.store(address(factory), VERSION_ROOT_SLOT, versionRoot);
        uint256 version;
        unchecked {
            version = uint88(state.latestAccountVersion + 1);
        }
        vm.store(address(factory), versionInformationSlot(version, 2), 0);
        address implementation_ = newVersion.withImplementation ? implementation : address(0);
        bytes memory result = abi.encode(newVersion.accountVersion);
        addViewAnswer(implementation, abi.encodeCall(IAccount.ACCOUNT_VERSION, ()), 0, answers[0], result);
        result = abi.encode(newVersion.implementationFactory);
        addViewAnswer(implementation, abi.encodeCall(IAccount.FACTORY, ()), 0, answers[1], result);
        result = abi.encode(newVersion.registryFactory);
        addViewAnswer(registry, abi.encodeCall(IRegistry.FACTORY, ()), 0, answers[2], result);

        // When: Any caller sets the information of a new version.
        vm.record();
        vm.recordLogs();
        vm.prank(caller);
        bool success;
        (success, result) = address(factory)
            .call(
                abi.encodeCall(
                    Factory.setNewAccountInfo,
                    (registry, implementation_, newVersion.versionRoot, abi.encodePacked(data))
                )
            );

        // Then: It reverts at its first failing check.
        bytes memory expected;
        if (caller != state.owner) {
            expected = toError("UNAUTHORIZED");
        } else if (newVersion.versionRoot == 0) {
            expected = abi.encodeWithSelector(FactoryErrors.VersionRootIsZero.selector);
        } else if (!newVersion.withImplementation) {
            expected = abi.encodeWithSelector(FactoryErrors.ImplIsZero.selector);
        } else if (answers[0].reverts) {
            expected = abi.encode(answers[0].reason);
        } else if (newVersion.accountVersion != version) {
            expected = abi.encodeWithSelector(FactoryErrors.VersionMismatch.selector);
        } else if (answers[1].reverts) {
            expected = abi.encode(answers[1].reason);
        } else if (newVersion.implementationFactory != address(factory)) {
            expected = abi.encodeWithSelector(FactoryErrors.FactoryMismatch.selector);
        } else if (answers[2].reverts) {
            expected = abi.encode(answers[2].reason);
        } else if (newVersion.registryFactory != address(factory)) {
            expected = abi.encodeWithSelector(FactoryErrors.FactoryMismatch.selector);
        }
        assertEq(success, expected.length == 0);
        if (!success) {
            assertEq(keccak256(result), keccak256(expected));
            return;
        }

        // And: Else the next version has the new information, and the version root is replaced.
        state.latestAccountVersion = uint88(version);
        assertState(state);
        assertEq(vm.load(address(factory), VERSION_ROOT_SLOT), newVersion.versionRoot);
        assertEq(vm.load(address(factory), versionInformationSlot(version, 0)), toWord(registry));
        assertEq(vm.load(address(factory), versionInformationSlot(version, 1)), toWord(implementation));
        (,, bytes memory versionData) = factory.versionInformation(version);
        assertEq(keccak256(versionData), keccak256(abi.encodePacked(data)));
        bytes32[] memory slots = new bytes32[](6);
        slots[0] = GUARDIAN_SLOT;
        slots[1] = VERSION_ROOT_SLOT;
        slots[2] = versionInformationSlot(version, 0);
        slots[3] = versionInformationSlot(version, 1);
        slots[4] = versionInformationSlot(version, 2);
        slots[5] = keccak256(abi.encode(slots[4]));
        assertWritesOnly(address(factory), slots);

        // And: The version is emitted.
        Vm.Log[] memory logs = vm.getRecordedLogs();
        assertEq(logs.length, 1);
        assertEq(logs[0].topics[0], Factory.AccountVersionAdded.selector);
        assertEq(uint256(logs[0].topics[1]), version);
        assertEq(logs[0].topics[2], toWord(registry));
        assertEq(logs[0].topics[3], toWord(implementation));
    }

    function prove_setBaseURI_StoresTheBaseURIForTheOwner(State memory state, address caller, bytes32[2] memory words)
        public
    {
        for (uint256 length; length <= 64; length += 32) {
            // Given: Any owner, and a base URI of any characters.
            setState(state);
            bytes memory newBaseURI = new bytes(length);
            for (uint256 i; i < length / 32; ++i) {
                bytes32 word = words[i];
                assembly ("memory-safe") {
                    mstore(add(add(newBaseURI, 32), mul(i, 32)), word)
                }
            }

            // When: Any caller sets it.
            bytes32 oldHash = keccak256(bytes(factory.baseURI()));
            vm.record();
            vm.prank(caller);
            (bool success, bytes memory result) =
                address(factory).call(abi.encodeCall(Factory.setBaseURI, (string(newBaseURI))));

            // Then: It reverts unless the owner calls.
            assertEq(success, caller == state.owner);
            if (!success) assertEq(result, toError("UNAUTHORIZED"));

            // And: Else it is the base URI.
            assertEq(keccak256(bytes(factory.baseURI())), success ? keccak256(newBaseURI) : oldHash);
            assertState(state);

            // And: Nothing else is written.
            bytes32[] memory slots = new bytes32[](3);
            slots[0] = BASE_URI_SLOT;
            slots[1] = keccak256(abi.encode(BASE_URI_SLOT));
            slots[2] = addToSlot(slots[1], 1);
            assertWritesOnly(address(factory), slots);
        }
    }

    function prove_tokenURI_IsTheBaseURIAndTheDecimalsOfTheId(uint256[3] memory digits, bytes32 baseURI) public {
        // Given: A base URI of any 32 characters, and any id below 1000.
        factory.setBaseURI(string(abi.encodePacked(baseURI)));
        uint256[3] memory digits_;
        for (uint256 i; i < 3; ++i) {
            while (digits_[i] < digits[i] && digits_[i] < 9) ++digits_[i];
        }

        // When: Getting the URI of the id.
        uint256 id = 100 * digits_[0] + 10 * digits_[1] + digits_[2];
        (bool success, bytes memory result) = address(factory).staticcall(abi.encodeCall(Factory.tokenURI, (id)));

        // Then: It is the base URI with the decimals of the id, without leading zeros.
        bytes memory decimals = abi.encodePacked(uint8(48 + digits_[2]));
        if (digits_[0] + digits_[1] > 0) decimals = abi.encodePacked(uint8(48 + digits_[1]), decimals);
        if (digits_[0] > 0) decimals = abi.encodePacked(uint8(48 + digits_[0]), decimals);
        assertTrue(success);
        assertEq(keccak256(result), keccak256(abi.encode(abi.encodePacked(baseURI, decimals))));
    }

    function prove_tokenURI_IsEmptyWithoutABaseURI(uint256 tokenId) public view {
        // Given: A factory without a base URI.
        // When: Getting the URI of any id.
        (bool success, bytes memory result) = address(factory).staticcall(abi.encodeCall(Factory.tokenURI, (tokenId)));

        // Then: It is empty.
        assertTrue(success);
        assertEq(keccak256(result), keccak256(abi.encode("")));
    }

    function prove_ownerOf_balanceOf_getApproved_isApprovedForAll_ReadTheirWords(
        uint256 id,
        address[3] memory accounts,
        uint256 balance,
        bool isApprovedForAll
    ) public {
        // Given: Any owner, approvals and balance.
        vm.store(address(factory), ownerOfSlot(id), toWord(accounts[0]));
        vm.store(address(factory), getApprovedSlot(id), toWord(accounts[1]));
        vm.store(address(factory), balanceOfSlot(accounts[0]), bytes32(balance));
        vm.store(address(factory), isApprovedForAllSlot(accounts[0], accounts[2]), toWord(isApprovedForAll));

        // When: Reading the owner and the balance.
        (bool ownerSuccess, bytes memory owner) = address(factory).staticcall(abi.encodeCall(ERC721.ownerOf, (id)));
        (bool balanceSuccess, bytes memory balance_) =
            address(factory).staticcall(abi.encodeCall(ERC721.balanceOf, (accounts[0])));

        // Then: They revert for an account that is not minted, and for the zero address.
        assertEq(ownerSuccess, accounts[0] != address(0));
        assertEq(balanceSuccess, accounts[0] != address(0));
        if (!ownerSuccess) {
            assertEq(owner, toError("NOT_MINTED"));
            assertEq(balance_, toError("ZERO_ADDRESS"));
        } else {
            assertEq(abi.decode(owner, (address)), accounts[0]);
            assertEq(abi.decode(balance_, (uint256)), balance);
        }

        // And: The approvals are the stored ones.
        assertEq(factory.getApproved(id), accounts[1]);
        assertEq(factory.isApprovedForAll(accounts[0], accounts[2]), isApprovedForAll);
    }

    function prove_approve_ApprovesForTheOwnerOrItsOperator(Transfer memory transfer, address spender) public {
        // Given: Any owner and approvals of an account.
        transfer.from = transfer.owner;
        setTransfer(transfer);

        // When: Any caller approves a spender.
        vm.record();
        vm.recordLogs();
        vm.prank(transfer.caller);
        (bool success, bytes memory result) =
            address(factory).call(abi.encodeCall(ERC721.approve, (spender, transfer.id)));

        // Then: It reverts unless the owner or its operator calls.
        assertEq(success, transfer.caller == transfer.owner || transfer.isApprovedForAll);
        if (!success) {
            assertEq(result, toError("NOT_AUTHORIZED"));
            return;
        }

        // And: Else only the approved address of the account is written.
        assertEq(vm.load(address(factory), getApprovedSlot(transfer.id)), toWord(spender));
        assertWritesOnly(getApprovedSlot(transfer.id));

        // And: The approval is emitted.
        Vm.Log[] memory logs = vm.getRecordedLogs();
        assertEq(logs.length, 1);
        assertEq(logs[0].topics[0], ERC721.Approval.selector);
        assertEq(logs[0].topics[1], toWord(transfer.owner));
        assertEq(logs[0].topics[2], toWord(spender));
        assertEq(uint256(logs[0].topics[3]), transfer.id);
    }

    function prove_setApprovalForAll_WritesOnlyTheOperatorOfTheCaller(
        address caller,
        address operator,
        bool approved,
        bool newApproved
    ) public {
        // Given: Any approval of an operator.
        bytes32 slot = isApprovedForAllSlot(caller, operator);
        vm.store(address(factory), slot, toWord(approved));

        // When: Any caller sets the approval.
        vm.record();
        vm.recordLogs();
        vm.prank(caller);
        factory.setApprovalForAll(operator, newApproved);

        // Then: Only the approval of its own operator is written.
        assertEq(uint256(vm.load(address(factory), slot)), newApproved ? 1 : 0);
        assertWritesOnly(slot);

        // And: The approval is emitted.
        Vm.Log[] memory logs = vm.getRecordedLogs();
        assertEq(logs.length, 1);
        assertLog(logs[0], address(factory), ERC721.ApprovalForAll.selector, caller, operator, abi.encode(newApproved));
    }

    function prove_supportsInterface_IsTrueForErc165AndErc721AndItsMetadata(bytes4 interfaceId) public view {
        // Given: Any interface.
        // When: Checking if it is supported.
        bool supported = factory.supportsInterface(interfaceId);

        // Then: It is for the interfaces of ERC165, ERC721 and the metadata of ERC721.
        assertEq(
            supported,
            interfaceId == bytes4(0x01ffc9a7) || interfaceId == bytes4(0x80ac58cd) || interfaceId == bytes4(0x5b5e139f)
        );
    }

    function prove_changeGuardian_WritesOnlyTheGuardianForTheOwner(
        State memory state,
        address caller,
        address newGuardian
    ) public {
        // Given: Any state.
        setState(state);

        // When: Any caller changes the guardian.
        vm.record();
        vm.recordLogs();
        vm.prank(caller);
        (bool success, bytes memory result) =
            address(factory).call(abi.encodeCall(BaseGuardian.changeGuardian, (newGuardian)));

        // Then: It reverts unless the owner calls.
        assertEq(success, caller == state.owner);
        if (!success) assertEq(result, toError("UNAUTHORIZED"));

        // And: Else only the guardian is written.
        if (success) state.guardian = newGuardian;
        assertState(state);
        if (!success) return;
        assertWritesOnly(GUARDIAN_SLOT);

        // And: The change is emitted.
        Vm.Log[] memory logs = vm.getRecordedLogs();
        assertEq(logs.length, 1);
        assertLog(logs[0], address(factory), BaseGuardian.GuardianChanged.selector, caller, newGuardian, "");
    }

    function prove_pause_PausesTheCreationForTheGuardian(State memory state, address caller) public {
        // Given: Any state.
        setState(state);

        // When: Any caller pauses.
        vm.record();
        vm.recordLogs();
        vm.prank(caller);
        (bool success, bytes memory result) = address(factory).call(abi.encodeCall(BaseGuardian.pause, ()));

        // Then: It reverts unless the guardian calls.
        assertEq(success, caller == state.guardian);
        if (!success) assertEq(result, abi.encodeWithSelector(GuardianErrors.OnlyGuardian.selector));

        // And: Else only the pause flag is set.
        if (success) state.createPaused = true;
        assertState(state);
        if (!success) return;
        assertWritesOnly(GUARDIAN_SLOT);

        // And: The flag is emitted.
        Vm.Log[] memory logs = vm.getRecordedLogs();
        assertEq(logs.length, 1);
        assertEq(logs[0].topics[0], FactoryGuardian.PauseFlagsUpdated.selector);
        assertEq(keccak256(logs[0].data), keccak256(abi.encode(true)));
    }

    function prove_unpause_OnlyClearsThePauseFlagForTheOwner(State memory state, address caller, bool createPaused)
        public
    {
        // Given: Any state.
        setState(state);

        // When: Any caller unpauses.
        vm.record();
        vm.recordLogs();
        vm.prank(caller);
        (bool success, bytes memory result) =
            address(factory).call(abi.encodeWithSignature("unpause(bool)", createPaused));

        // Then: It reverts unless the owner calls.
        assertEq(success, caller == state.owner);
        if (!success) assertEq(result, toError("UNAUTHORIZED"));

        // And: Else the creation stays paused only when it was and the argument is true.
        if (success && !createPaused) state.createPaused = false;
        assertState(state);
        if (!success) return;
        assertWritesOnly(GUARDIAN_SLOT);

        // And: The flag is emitted.
        Vm.Log[] memory logs = vm.getRecordedLogs();
        assertEq(logs.length, 1);
        assertEq(logs[0].topics[0], FactoryGuardian.PauseFlagsUpdated.selector);
        assertEq(keccak256(logs[0].data), keccak256(abi.encode(state.createPaused)));
    }

    function prove_unpause_WithoutArgumentAlwaysReverts(State memory state, address caller) public {
        // Given: Any state.
        setState(state);

        // When: Any caller unpauses without an argument.
        vm.prank(caller);
        (bool success, bytes memory result) = address(factory).call(abi.encodeWithSignature("unpause()"));

        // Then: It reverts.
        assertFalse(success);
        assertEq(result, abi.encodeWithSelector(FactoryGuardian.FunctionNotImplemented.selector));
    }

    function prove_transferOwnership_WritesOnlyTheOwnerForTheOwner(State memory state, address caller, address newOwner)
        public
    {
        // Given: Any state.
        setState(state);

        // When: Any caller transfers the ownership.
        vm.record();
        vm.recordLogs();
        vm.prank(caller);
        (bool success, bytes memory result) = address(factory).call(abi.encodeCall(Owned.transferOwnership, (newOwner)));

        // Then: It reverts unless the owner calls.
        assertEq(success, caller == state.owner);
        if (!success) assertEq(result, toError("UNAUTHORIZED"));

        // And: Else only the owner is written.
        if (success) state.owner = newOwner;
        assertState(state);
        if (!success) return;
        assertWritesOnly(OWNER_SLOT);

        // And: The new owner is emitted.
        Vm.Log[] memory logs = vm.getRecordedLogs();
        assertEq(logs.length, 1);
        assertLog(logs[0], address(factory), Owned.OwnershipTransferred.selector, caller, newOwner, "");
    }
}
