/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { ERC721, ERC721TokenReceiver } from "../../../../lib/solmate/src/tokens/ERC721.sol";
import { StakedPosition_Symbolic_Test } from "./StakedPosition.symbolic.t.sol";
import { StepCalleeMock } from "../Metadex03Staker/StepCalleeMock.sol";
import { Vm } from "../../../../lib/forge-std/src/Vm.sol";

/**
 * @notice Symbolic tests for the ERC721 functions of the contract "StakedMetadex03AM".
 */
contract StakedMetadex03AMTransfers_Symbolic_Test is StakedPosition_Symbolic_Test {
    /* //////////////////////////////////////////////////////////////
                                CONSTANTS
    ////////////////////////////////////////////////////////////// */

    bytes32 internal constant BASE_URI_SLOT = bytes32(uint256(16));

    /* //////////////////////////////////////////////////////////////
                                 STRUCTS
    ////////////////////////////////////////////////////////////// */

    struct Transfer {
        uint256 id;
        address owner;
        address approved;
        bool isApprovedForAll;
        address from;
        address to;
        uint256 balanceFrom;
        uint256 balanceTo;
    }

    /* //////////////////////////////////////////////////////////////
                             TEST CONTRACTS
    ////////////////////////////////////////////////////////////// */

    address internal receiver;

    /* //////////////////////////////////////////////////////////////
                                  SETUP
    ////////////////////////////////////////////////////////////// */

    function setUp() public override {
        super.setUp();
        receiver = address(new StepCalleeMock(address(steps)));
        stakedAM = stakedAMOnLeaf;
    }

    /* //////////////////////////////////////////////////////////////
                              HELPER FUNCTIONS
    ////////////////////////////////////////////////////////////// */

    function operatorSlot(address owner, address operator) internal pure returns (bytes32 slot) {
        slot = keccak256(abi.encode(operator, keccak256(abi.encode(owner, IS_APPROVED_FOR_ALL_SLOT))));
    }

    function setTransfer(Transfer memory transfer) internal {
        // Stages any owner, approvals and balances of a position.
        address target = address(stakedAM);
        vm.store(target, mappingSlot(transfer.id, ownerOfSlot, 0), toWord(transfer.owner));
        vm.store(target, mappingSlot(transfer.id, getApprovedSlot, 0), toWord(transfer.approved));
        vm.store(target, operatorSlot(transfer.from, CALLER), toWord(transfer.isApprovedForAll));
        vm.store(target, mappingSlot(transfer.from, balanceOfSlot, 0), bytes32(transfer.balanceFrom));
        if (transfer.from == transfer.to) transfer.balanceTo = transfer.balanceFrom;
        vm.store(target, mappingSlot(transfer.to, balanceOfSlot, 0), bytes32(transfer.balanceTo));
    }

    function expectTransferFrom(Expected memory expected, Transfer memory transfer) internal pure {
        expectError(expected, transfer.from != transfer.owner, "WRONG_FROM");
        expectError(expected, transfer.to == address(0), "INVALID_RECIPIENT");
        expectError(
            expected,
            CALLER != transfer.from && !transfer.isApprovedForAll && CALLER != transfer.approved,
            "NOT_AUTHORIZED"
        );
    }

    function assertTransfer(Transfer memory transfer) internal view {
        address target = address(stakedAM);
        bytes32[] memory slots = new bytes32[](4);
        slots[0] = mappingSlot(transfer.id, ownerOfSlot, 0);
        slots[1] = mappingSlot(transfer.id, getApprovedSlot, 0);
        slots[2] = mappingSlot(transfer.from, balanceOfSlot, 0);
        slots[3] = mappingSlot(transfer.to, balanceOfSlot, 0);
        unchecked {
            if (transfer.from != transfer.to) {
                --transfer.balanceFrom;
                ++transfer.balanceTo;
            }
        }
        assertEq(vm.load(target, slots[0]), toWord(transfer.to));
        assertEq(vm.load(target, slots[1]), 0);
        assertEq(uint256(vm.load(target, slots[2])), transfer.balanceFrom);
        assertEq(uint256(vm.load(target, slots[3])), transfer.balanceTo);
        assertWritesOnly(target, slots);

        Vm.Log[] memory logs = vm.getRecordedLogs();
        assertEq(logs.length, 1);
        assertLog(logs[0], ERC721.Transfer.selector, toWord(transfer.from), toWord(transfer.to), bytes32(transfer.id));
    }

    function assertSafeTransferFrom(
        Transfer memory transfer,
        bool toReceiver,
        bytes32 answer,
        FailingCall memory failingCall,
        bytes memory data,
        bool hasData
    ) internal {
        if (toReceiver) transfer.to = receiver;
        else vm.assume(transfer.to.code.length == 0);
        setTransfer(transfer);
        Expected memory expected;
        expected.failingCall = failingCall;
        expectTransferFrom(expected, transfer);
        if (toReceiver) {
            expectView(
                expected,
                receiver,
                abi.encodeCall(ERC721TokenReceiver.onERC721Received, (CALLER, transfer.from, transfer.id, data)),
                answer
            );
            if (uint256(answer) << 32 != 0) expectRevert(expected, "");
            expectError(expected, answer != bytes32(ERC721TokenReceiver.onERC721Received.selector), "UNSAFE_RECIPIENT");
        }
        bytes memory call_ = hasData
            ? abi.encodeWithSignature(
                "safeTransferFrom(address,address,uint256,bytes)", transfer.from, transfer.to, transfer.id, data
            )
            : abi.encodeWithSignature(
                "safeTransferFrom(address,address,uint256)", transfer.from, transfer.to, transfer.id
            );

        vm.record();
        vm.recordLogs();
        vm.prank(CALLER);
        (bool success, bytes memory result) = address(stakedAM).call(call_);

        assertExpected(expected, success, result);
        if (success) assertTransfer(transfer);
    }

    /* //////////////////////////////////////////////////////////////
                                  TESTS
    ////////////////////////////////////////////////////////////// */

    function prove_ownerOf_balanceOf_getApproved_isApprovedForAll_ReadTheirWords(
        uint256 id,
        address owner,
        address approved,
        address operator,
        uint256 balance,
        bool isApprovedForAll
    ) public {
        // Given: Any owner, approvals and number of positions.
        address target = address(stakedAM);
        vm.store(target, mappingSlot(id, ownerOfSlot, 0), toWord(owner));
        vm.store(target, mappingSlot(id, getApprovedSlot, 0), toWord(approved));
        vm.store(target, mappingSlot(owner, balanceOfSlot, 0), bytes32(balance));
        vm.store(target, operatorSlot(owner, operator), toWord(isApprovedForAll));

        // When: Reading the owner and the number of positions.
        (bool success, bytes memory result) = target.staticcall(abi.encodeCall(ERC721.ownerOf, (id)));
        (bool balanceSuccess, bytes memory balanceResult) = target.staticcall(abi.encodeCall(ERC721.balanceOf, (owner)));

        // Then: They revert for a position that is not minted, and for the zero address.
        Expected memory expected;
        expectError(expected, owner == address(0), "NOT_MINTED");
        assertExpected(expected, success, result);
        Expected memory balanceExpected;
        expectError(balanceExpected, owner == address(0), "ZERO_ADDRESS");
        assertExpected(balanceExpected, balanceSuccess, balanceResult);
        if (success) {
            assertEq(abi.decode(result, (address)), owner);
            assertEq(abi.decode(balanceResult, (uint256)), balance);
        }

        // And: The approvals are the stored ones.
        assertEq(stakedAM.getApproved(id), approved);
        assertEq(stakedAM.isApprovedForAll(owner, operator), isApprovedForAll);
    }

    function prove_approve_ApprovesForTheOwnerOrItsOperator(Transfer memory transfer, address spender) public {
        // Given: Any owner and approvals of a position.
        transfer.from = transfer.owner;
        setTransfer(transfer);
        Expected memory expected;
        expectError(expected, CALLER != transfer.owner && !transfer.isApprovedForAll, "NOT_AUTHORIZED");

        // When: The caller approves a spender.
        vm.record();
        vm.recordLogs();
        vm.prank(CALLER);
        (bool success, bytes memory result) =
            address(stakedAM).call(abi.encodeCall(ERC721.approve, (spender, transfer.id)));

        // Then: It reverts unless the owner or its operator calls.
        assertExpected(expected, success, result);
        if (!success) return;

        // And: Else only the approved address of the position is written, and emitted.
        bytes32 slot = mappingSlot(transfer.id, getApprovedSlot, 0);
        assertEq(vm.load(address(stakedAM), slot), toWord(spender));
        assertWritesOnly(slot);
        Vm.Log[] memory logs = vm.getRecordedLogs();
        assertEq(logs.length, 1);
        assertLog(logs[0], ERC721.Approval.selector, toWord(transfer.owner), toWord(spender), bytes32(transfer.id));
    }

    function prove_setApprovalForAll_WritesOnlyTheOperatorOfTheCaller(address operator, bool approved, bool newApproved)
        public
    {
        // Given: Any approval of an operator.
        bytes32 slot = operatorSlot(CALLER, operator);
        vm.store(address(stakedAM), slot, toWord(approved));

        // When: The caller sets the approval.
        vm.record();
        vm.recordLogs();
        vm.prank(CALLER);
        (bool success, bytes memory result) =
            address(stakedAM).call(abi.encodeCall(ERC721.setApprovalForAll, (operator, newApproved)));

        // Then: Only the approval of its own operator is written, and emitted.
        assertTrue(success);
        assertEq(result.length, 0);
        assertEq(vm.load(address(stakedAM), slot), toWord(newApproved));
        assertWritesOnly(slot);
        Vm.Log[] memory logs = vm.getRecordedLogs();
        assertEq(logs.length, 1);
        assertLog(logs[0], ERC721.ApprovalForAll.selector, toWord(CALLER), toWord(operator), abi.encode(newApproved));
    }

    function prove_supportsInterface_IsTrueForErc165AndErc721AndItsMetadata(bytes4 interfaceId) public view {
        // Given: Any interface.
        // When: Asking if it is supported.
        bool supported = stakedAM.supportsInterface(interfaceId);

        // Then: It is for the interfaces of ERC165, ERC721 and the metadata of ERC721.
        assertEq(
            supported,
            interfaceId == bytes4(0x01ffc9a7) || interfaceId == bytes4(0x80ac58cd) || interfaceId == bytes4(0x5b5e139f)
        );
    }

    function prove_transferFrom_RevertsAtItsFirstFailingCheckAndMovesThePosition(Transfer memory transfer) public {
        // Given: Any owner, approvals, sender and recipient of a position.
        setTransfer(transfer);
        Expected memory expected;
        expectTransferFrom(expected, transfer);

        // When: The caller transfers the position.
        vm.record();
        vm.recordLogs();
        vm.prank(CALLER);
        (bool success, bytes memory result) =
            address(stakedAM).call(abi.encodeCall(ERC721.transferFrom, (transfer.from, transfer.to, transfer.id)));

        // Then: It reverts at its first failing check, else the position moves without a call.
        assertExpected(expected, success, result);
        if (success) assertTransfer(transfer);
    }

    function prove_safeTransferFrom_RevertsAtItsFirstFailingCheckAndMovesThePosition(
        Transfer memory transfer,
        bool toReceiver,
        bytes32 answer,
        FailingCall memory failingCall
    ) public {
        // Given: Any owner, approvals, sender and recipient of a position.
        // When: The caller transfers the position.
        // Then: It reverts at its first failing check or with the recipient, else it moves.
        assertSafeTransferFrom(transfer, toReceiver, answer, failingCall, "", false);
    }

    function prove_safeTransferFrom_WithData_RevertsAtItsFirstFailingCheckAndMovesThePosition(
        Transfer memory transfer,
        bool toReceiver,
        bytes32 answer,
        bytes32 data,
        FailingCall memory failingCall
    ) public {
        // Given: Any owner, approvals, sender and recipient of a position, and any word of data.
        // When: The caller transfers the position with the data.
        // Then: It reverts at its first failing check or with the recipient, else it moves.
        assertSafeTransferFrom(transfer, toReceiver, answer, failingCall, abi.encode(data), true);
    }

    function prove_setBaseURI_StoresTheBaseURIForTheOwner(address owner, bytes32[2] memory words) public {
        for (uint256 length; length <= 64; length += 32) {
            // Given: Any owner, and a base URI of up to two words of any characters.
            vm.store(address(stakedAM), ownerSlot, toWord(owner));
            bytes memory newBaseURI = new bytes(length);
            for (uint256 i; i < length / 32; ++i) {
                bytes32 word = words[i];
                assembly ("memory-safe") {
                    mstore(add(add(newBaseURI, 32), mul(i, 32)), word)
                }
            }
            bytes32 oldHash = keccak256(bytes(stakedAM.baseURI()));

            // When: The caller sets it.
            vm.record();
            vm.prank(CALLER);
            (bool success, bytes memory result) =
                address(stakedAM).call(abi.encodeCall(stakedAM.setBaseURI, (string(newBaseURI))));

            // Then: It reverts unless the owner calls.
            Expected memory expected;
            expectError(expected, CALLER != owner, "UNAUTHORIZED");
            assertExpected(expected, success, result);

            // And: Else it is the base URI, and nothing else is written.
            assertEq(keccak256(bytes(stakedAM.baseURI())), success ? keccak256(newBaseURI) : oldHash);
            bytes32[] memory slots = new bytes32[](3);
            slots[0] = BASE_URI_SLOT;
            slots[1] = keccak256(abi.encode(BASE_URI_SLOT));
            slots[2] = addToSlot(slots[1], 1);
            assertWritesOnly(address(stakedAM), slots);
        }
    }

    function prove_tokenURI_IsTheBaseURIAndTheDecimalsOfTheId(uint256[3] memory digits, bytes32 baseURI) public {
        // Given: A base URI of any word of characters, and any id below 1000.
        stakedAM.setBaseURI(string(abi.encodePacked(baseURI)));
        uint256[3] memory digits_;
        for (uint256 i; i < 3; ++i) {
            vm.assume(digits[i] < 10);
            while (digits_[i] < digits[i]) ++digits_[i];
        }

        // When: Getting the URI of the id.
        string memory tokenURI = stakedAM.tokenURI(100 * digits_[0] + 10 * digits_[1] + digits_[2]);

        // Then: It is the base URI with the decimals of the id, without leading zeros.
        bytes memory decimals = abi.encodePacked(uint8(48 + digits_[2]));
        if (digits_[0] + digits_[1] > 0) decimals = abi.encodePacked(uint8(48 + digits_[1]), decimals);
        if (digits_[0] > 0) decimals = abi.encodePacked(uint8(48 + digits_[0]), decimals);
        assertEq(keccak256(bytes(tokenURI)), keccak256(abi.encodePacked(baseURI, decimals)));
    }

    function prove_tokenURI_IsEmptyWithoutABaseURI(uint256 id) public view {
        // Given: A module without a base URI.
        // When: Getting the URI of any id.
        string memory tokenURI = stakedAM.tokenURI(id);

        // Then: It is empty.
        assertEq(bytes(tokenURI).length, 0);
    }
}
