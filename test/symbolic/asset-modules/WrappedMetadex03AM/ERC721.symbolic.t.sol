/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { CalleeMock } from "../../accounts/CalleeMock.sol";
import { ERC721, ERC721TokenReceiver } from "../../../../lib/solmate/src/tokens/ERC721.sol";
import { ExternalCalls_Symbolic_Test } from "../../accounts/ExternalCalls.symbolic.t.sol";
import { ExternalCallsMock } from "../../accounts/ExternalCallsMock.sol";
import { Vm } from "../../../../lib/forge-std/src/Vm.sol";
import { WrappedAerodromeAM } from "../../../../src/asset-modules/Aerodrome-Finance/WrappedAerodromeAM.sol";

/**
 * @notice Common logic and symbolic tests of the asset modules that mint their positions as an ERC721.
 */
abstract contract ERC721_Symbolic_Test is ExternalCalls_Symbolic_Test {
    /* //////////////////////////////////////////////////////////////
                                 STRUCTS
    ////////////////////////////////////////////////////////////// */

    struct Transfer {
        uint256 id;
        address owner;
        address approved;
        bool isApprovedForAll;
        uint256 balanceFrom;
        uint256 balanceTo;
        address caller;
        address from;
        address to;
        bool toReceiver;
        bytes32 received;
    }

    /* //////////////////////////////////////////////////////////////
                             TEST CONTRACTS
    ////////////////////////////////////////////////////////////// */

    ERC721 internal positions;
    address internal receiver;

    /* //////////////////////////////////////////////////////////////
                                VARIABLES
    ////////////////////////////////////////////////////////////// */

    uint256 internal balanceOfMappingSlot = 8;
    bytes32 internal baseUriSlot = bytes32(uint256(13));
    uint256 internal getApprovedMappingSlot = 9;
    uint256 internal isApprovedForAllMappingSlot = 10;
    uint256 internal ownerOfMappingSlot = 7;
    bytes32 internal ownerSlot = 0;

    /* //////////////////////////////////////////////////////////////
                                  SETUP
    ////////////////////////////////////////////////////////////// */

    function setUp() public virtual override {
        calls = ExternalCallsMock(deployCode("ExternalCallsMock.sol:ExternalCallsMock"));
        receiver = address(new CalleeMock(address(calls)));
    }

    /* //////////////////////////////////////////////////////////////
                              HELPER FUNCTIONS
    ////////////////////////////////////////////////////////////// */

    function balanceOfSlot(address owner) internal view returns (bytes32 slot) {
        slot = keccak256(abi.encode(owner, balanceOfMappingSlot));
    }

    function getApprovedSlot(uint256 id) internal view returns (bytes32 slot) {
        slot = keccak256(abi.encode(id, getApprovedMappingSlot));
    }

    function isApprovedForAllSlot(address owner, address operator) internal view returns (bytes32 slot) {
        slot = keccak256(abi.encode(operator, keccak256(abi.encode(owner, isApprovedForAllMappingSlot))));
    }

    function ownerOfSlot(uint256 id) internal view returns (bytes32 slot) {
        slot = keccak256(abi.encode(id, ownerOfMappingSlot));
    }

    function setTransfer(Transfer memory transfer) internal {
        // Stages any owner, approvals and balances of a position.
        vm.store(address(positions), ownerOfSlot(transfer.id), toWord(transfer.owner));
        vm.store(address(positions), getApprovedSlot(transfer.id), toWord(transfer.approved));
        vm.store(
            address(positions), isApprovedForAllSlot(transfer.from, transfer.caller), toWord(transfer.isApprovedForAll)
        );
        vm.store(address(positions), balanceOfSlot(transfer.from), bytes32(transfer.balanceFrom));
        vm.store(address(positions), balanceOfSlot(transfer.to), bytes32(transfer.balanceTo));
        transfer.balanceFrom = uint256(vm.load(address(positions), balanceOfSlot(transfer.from)));
    }

    function setRecipient(Transfer memory transfer) internal view {
        // Stages a recipient that is a contract, or an address without code.
        if (transfer.toReceiver) transfer.to = receiver;
        else vm.assume(transfer.to.code.length == 0);
    }

    function expectTransfer(Expected memory expected, Transfer memory transfer) internal pure {
        if (transfer.from != transfer.owner) {
            expectRevert(expected, toError("WRONG_FROM"));
        } else if (transfer.to == address(0)) {
            expectRevert(expected, toError("INVALID_RECIPIENT"));
        } else if (
            transfer.caller != transfer.from && !transfer.isApprovedForAll && transfer.caller != transfer.approved
        ) {
            expectRevert(expected, toError("NOT_AUTHORIZED"));
        }
    }

    function assertTransfer(Transfer memory transfer) internal view {
        assertEq(vm.load(address(positions), ownerOfSlot(transfer.id)), toWord(transfer.to));
        assertEq(vm.load(address(positions), getApprovedSlot(transfer.id)), 0);
        unchecked {
            if (transfer.from != transfer.to) {
                --transfer.balanceFrom;
                ++transfer.balanceTo;
            }
        }
        assertEq(uint256(vm.load(address(positions), balanceOfSlot(transfer.from))), transfer.balanceFrom);
        assertEq(uint256(vm.load(address(positions), balanceOfSlot(transfer.to))), transfer.balanceTo);
        bytes32[] memory slots = new bytes32[](4);
        slots[0] = ownerOfSlot(transfer.id);
        slots[1] = getApprovedSlot(transfer.id);
        slots[2] = balanceOfSlot(transfer.from);
        slots[3] = balanceOfSlot(transfer.to);
        assertWritesOnly(address(positions), slots);

        Vm.Log[] memory logs = vm.getRecordedLogs();
        assertEq(logs.length, 1);
        assertEq(logs[0].topics.length, 4);
        assertEq(logs[0].topics[0], ERC721.Transfer.selector);
        assertEq(logs[0].topics[1], toWord(transfer.from));
        assertEq(logs[0].topics[2], toWord(transfer.to));
        assertEq(uint256(logs[0].topics[3]), transfer.id);
    }

    function assertSafeTransferFrom(
        Transfer memory transfer,
        Revert memory answer,
        bytes memory call_,
        bytes memory data
    ) internal {
        Expected memory expected = newExpected();
        expectTransfer(expected, transfer);
        if (transfer.toReceiver) {
            expectCall(
                expected,
                receiver,
                abi.encodeCall(
                    ERC721TokenReceiver.onERC721Received, (transfer.caller, transfer.from, transfer.id, data)
                ),
                answer,
                abi.encode(transfer.received)
            );
            if (uint224(uint256(transfer.received)) != 0) expectRevert(expected, "");
            if (transfer.received != bytes32(ERC721TokenReceiver.onERC721Received.selector)) {
                expectRevert(expected, toError("UNSAFE_RECIPIENT"));
            }
        }

        vm.record();
        vm.recordLogs();
        vm.prank(transfer.caller);
        (bool success, bytes memory result) = address(positions).call(call_);

        assertExpected(expected, success, result);
        if (success) assertTransfer(transfer);
    }

    /* //////////////////////////////////////////////////////////////
                                  TESTS
    ////////////////////////////////////////////////////////////// */

    function prove_ownerOf_balanceOf_getApproved_isApprovedForAll_ReadTheirWords(
        uint256 id,
        address[3] memory accounts,
        uint256 balance,
        bool isApprovedForAll
    ) public {
        // Given: Any owner, approvals and balance.
        vm.store(address(positions), ownerOfSlot(id), toWord(accounts[0]));
        vm.store(address(positions), getApprovedSlot(id), toWord(accounts[1]));
        vm.store(address(positions), balanceOfSlot(accounts[0]), bytes32(balance));
        vm.store(address(positions), isApprovedForAllSlot(accounts[0], accounts[2]), toWord(isApprovedForAll));

        // When: Reading the owner and the balance.
        (bool ownerSuccess, bytes memory owner) = address(positions).staticcall(abi.encodeCall(ERC721.ownerOf, (id)));
        (bool balanceSuccess, bytes memory balance_) =
            address(positions).staticcall(abi.encodeCall(ERC721.balanceOf, (accounts[0])));

        // Then: They revert for a position that is not minted, and for the zero address.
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
        assertEq(positions.getApproved(id), accounts[1]);
        assertEq(positions.isApprovedForAll(accounts[0], accounts[2]), isApprovedForAll);
    }

    function prove_approve_ApprovesForTheOwnerOrItsOperator(Transfer memory transfer, address spender) public {
        // Given: Any owner and approvals of a position.
        transfer.from = transfer.owner;
        setTransfer(transfer);

        // When: Any caller approves a spender.
        vm.record();
        vm.recordLogs();
        vm.prank(transfer.caller);
        (bool success, bytes memory result) =
            address(positions).call(abi.encodeCall(ERC721.approve, (spender, transfer.id)));

        // Then: It reverts unless the owner or its operator calls.
        assertEq(success, transfer.caller == transfer.owner || transfer.isApprovedForAll);
        if (!success) {
            assertEq(result, toError("NOT_AUTHORIZED"));
            return;
        }

        // And: Else only the approved address of the position is written.
        assertEq(vm.load(address(positions), getApprovedSlot(transfer.id)), toWord(spender));
        bytes32[] memory slots = new bytes32[](1);
        slots[0] = getApprovedSlot(transfer.id);
        assertWritesOnly(address(positions), slots);

        // And: The approval is emitted.
        Vm.Log[] memory logs = vm.getRecordedLogs();
        assertEq(logs.length, 1);
        assertEq(logs[0].topics.length, 4);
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
        bytes32[] memory slots = new bytes32[](1);
        slots[0] = isApprovedForAllSlot(caller, operator);
        vm.store(address(positions), slots[0], toWord(approved));

        // When: Any caller sets the approval.
        vm.record();
        vm.recordLogs();
        vm.prank(caller);
        positions.setApprovalForAll(operator, newApproved);

        // Then: Only the approval of its own operator is written.
        assertEq(uint256(vm.load(address(positions), slots[0])), newApproved ? 1 : 0);
        assertWritesOnly(address(positions), slots);

        // And: The approval is emitted.
        Vm.Log[] memory logs = vm.getRecordedLogs();
        assertEq(logs.length, 1);
        assertLog(
            logs[0], address(positions), ERC721.ApprovalForAll.selector, caller, operator, abi.encode(newApproved)
        );
    }

    function prove_supportsInterface_IsTrueForErc165AndErc721AndItsMetadata(bytes4 interfaceId) public view {
        // Given: Any interface.
        // When: Checking if it is supported.
        bool supported = positions.supportsInterface(interfaceId);

        // Then: It is for the interfaces of ERC165, ERC721 and the metadata of ERC721.
        assertEq(
            supported,
            interfaceId == bytes4(0x01ffc9a7) || interfaceId == bytes4(0x80ac58cd) || interfaceId == bytes4(0x5b5e139f)
        );
    }

    function prove_transferFrom_RevertsAtItsFirstFailingCheckAndMovesThePosition(Transfer memory transfer) public {
        // Given: Any owner, approvals, caller, sender and recipient of a position.
        setTransfer(transfer);
        Expected memory expected = newExpected();
        expectTransfer(expected, transfer);

        // When: The caller transfers the position.
        vm.record();
        vm.recordLogs();
        vm.prank(transfer.caller);
        (bool success, bytes memory result) =
            address(positions).call(abi.encodeCall(ERC721.transferFrom, (transfer.from, transfer.to, transfer.id)));

        // Then: It reverts at its first failing check, else moves the position without a call.
        assertExpected(expected, success, result);
        if (success) assertTransfer(transfer);
    }

    function prove_safeTransferFrom_RevertsAtItsFirstFailingCheckAndMovesThePosition(
        Transfer memory transfer,
        Revert memory answer
    ) public {
        // Given: Any owner, approvals, caller, sender and recipient of a position.
        setRecipient(transfer);
        setTransfer(transfer);

        // When: The caller transfers the position.
        // Then: It reverts at its first failing check, else the position moves.
        bytes memory call_ = abi.encodeWithSignature(
            "safeTransferFrom(address,address,uint256)", transfer.from, transfer.to, transfer.id
        );
        assertSafeTransferFrom(transfer, answer, call_, "");
    }

    function prove_safeTransferFrom_WithData_RevertsAtItsFirstFailingCheckAndMovesThePosition(
        Transfer memory transfer,
        Revert memory answer,
        bytes32 data
    ) public {
        // Given: Any owner, approvals, caller, sender and recipient of a position.
        setRecipient(transfer);
        setTransfer(transfer);

        // When: The caller transfers the position with data for the recipient.
        // Then: It reverts at its first failing check, else the position moves.
        bytes memory call_ = abi.encodeWithSignature(
            "safeTransferFrom(address,address,uint256,bytes)",
            transfer.from,
            transfer.to,
            transfer.id,
            abi.encodePacked(data)
        );
        assertSafeTransferFrom(transfer, answer, call_, abi.encodePacked(data));
    }

    function prove_setBaseURI_StoresTheBaseURIForTheOwner(address owner, address caller, bytes32[2] memory words)
        public
    {
        for (uint256 length; length <= 64; length += 32) {
            // Given: Any owner, and a base URI of any characters.
            vm.store(address(positions), ownerSlot, toWord(owner));
            bytes memory newBaseURI = new bytes(length);
            for (uint256 i; i < length / 32; ++i) {
                bytes32 word = words[i];
                assembly ("memory-safe") {
                    mstore(add(add(newBaseURI, 32), mul(i, 32)), word)
                }
            }

            // When: Any caller sets it.
            bytes32 oldHash = keccak256(bytes(WrappedAerodromeAM(address(positions)).baseURI()));
            vm.record();
            vm.prank(caller);
            (bool success, bytes memory result) =
                address(positions).call(abi.encodeCall(WrappedAerodromeAM.setBaseURI, (string(newBaseURI))));

            // Then: It reverts unless the owner calls.
            assertEq(success, caller == owner);
            if (!success) assertEq(result, toError("UNAUTHORIZED"));

            // And: Else it is the base URI.
            assertEq(
                keccak256(bytes(WrappedAerodromeAM(address(positions)).baseURI())),
                success ? keccak256(newBaseURI) : oldHash
            );

            // And: Nothing else is written.
            bytes32[] memory slots = new bytes32[](3);
            slots[0] = baseUriSlot;
            slots[1] = keccak256(abi.encode(baseUriSlot));
            slots[2] = addToSlot(slots[1], 1);
            assertWritesOnly(address(positions), slots);
        }
    }

    function prove_tokenURI_IsTheBaseURIAndTheDecimalsOfTheId(uint256[3] memory digits, bytes32 baseURI) public {
        // Given: A base URI of any 32 characters, and any id below 1000.
        WrappedAerodromeAM(address(positions)).setBaseURI(string(abi.encodePacked(baseURI)));
        vm.assume(digits[0] < 10 && digits[1] < 10 && digits[2] < 10);
        uint256[3] memory digits_;
        for (uint256 i; i < 3; ++i) {
            while (digits_[i] < digits[i]) ++digits_[i];
        }

        // When: Getting the URI of the id.
        string memory tokenURI = positions.tokenURI(100 * digits_[0] + 10 * digits_[1] + digits_[2]);

        // Then: It is the base URI with the decimals of the id, without leading zeros.
        bytes memory decimals = abi.encodePacked(uint8(48 + digits_[2]));
        if (digits_[0] + digits_[1] > 0) decimals = abi.encodePacked(uint8(48 + digits_[1]), decimals);
        if (digits_[0] > 0) decimals = abi.encodePacked(uint8(48 + digits_[0]), decimals);
        assertEq(keccak256(bytes(tokenURI)), keccak256(abi.encodePacked(baseURI, decimals)));
    }

    function prove_tokenURI_IsEmptyWithoutABaseURI(uint256 id) public view {
        // Given: An asset module without a base URI.
        // When: Getting the URI of any id.
        string memory tokenURI = positions.tokenURI(id);

        // Then: It is empty.
        assertEq(bytes(tokenURI).length, 0);
    }
}
