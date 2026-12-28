/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { CalleeMock } from "../../accounts/CalleeMock.sol";
import { Emissions } from "../../../../src/asset-modules/Metadex03/libraries/Emissions.sol";
import { EmissionsHarness } from "./EmissionsHarness.sol";
import { ExternalCalls_Symbolic_Test } from "../../accounts/ExternalCalls.symbolic.t.sol";
import { IEmissionsHandler } from "../../../../src/asset-modules/Metadex03/interfaces/IEmissionsHandler.sol";
import {
    ILeafMessageOrchestrator
} from "../../../../src/asset-modules/Metadex03/interfaces/ILeafMessageOrchestrator.sol";
import { ILeafVoter } from "../../../../src/asset-modules/Metadex03/interfaces/ILeafVoter.sol";
import { IMinter } from "../../../../src/asset-modules/Metadex03/interfaces/IMinter.sol";
import { IRootLocalAdapter } from "../../../../src/asset-modules/Metadex03/interfaces/IRootLocalAdapter.sol";
import {
    IRootMessageOrchestrator
} from "../../../../src/asset-modules/Metadex03/interfaces/IRootMessageOrchestrator.sol";
import { IVoter } from "../../../../src/asset-modules/Metadex03/interfaces/IVoter.sol";

/**
 * @notice Symbolic tests for the library "Emissions".
 */
contract Emissions_Symbolic_Test is ExternalCalls_Symbolic_Test {
    /* //////////////////////////////////////////////////////////////
                             TEST CONTRACTS
    ////////////////////////////////////////////////////////////// */

    address internal adapter;
    address internal handler;
    EmissionsHarness internal harness;
    address internal leafVoter;
    address internal minter;
    address internal orchestrator;
    address internal rootMessageOrchestrator;
    address internal voter;

    /* //////////////////////////////////////////////////////////////
                                  SETUP
    ////////////////////////////////////////////////////////////// */

    function setUp() public override {
        super.setUp();
        adapter = address(new CalleeMock(address(calls)));
        handler = address(new CalleeMock(address(calls)));
        harness = new EmissionsHarness();
        leafVoter = address(new CalleeMock(address(calls)));
        minter = address(new CalleeMock(address(calls)));
        orchestrator = address(new CalleeMock(address(calls)));
        rootMessageOrchestrator = address(new CalleeMock(address(calls)));
        voter = address(new CalleeMock(address(calls)));
    }

    /* //////////////////////////////////////////////////////////////
                                  TESTS
    ////////////////////////////////////////////////////////////// */

    function prove_resolve_AWordOfTheHandlerIsTheTokenOfALeafChain(
        bytes32 word,
        uint256 length,
        bool reverts,
        Revert memory answer
    ) public {
        // Given: A handler that returns or reverts with any data of 1 to 64 bytes.
        vm.assume(length > 0 && length <= 64);
        uint256 length_;
        while (length_ < length) ++length_;
        bytes memory data = new bytes(length_);
        assembly ("memory-safe") {
            mstore(add(data, 32), word)
        }
        bytes memory call_ = abi.encodeCall(IEmissionsHandler.RECEIPT_TOKEN, ());
        if (reverts) vm.mockCallRevert(handler, call_, data);
        else vm.mockCall(handler, call_, data);
        Expected memory expected = newExpected();
        expectView(expected, leafVoter, abi.encodeCall(ILeafVoter.EMISSIONS_HANDLER, ()), answer, abi.encode(handler));

        // When: Resolving the emissions of the leaf voter.
        (bool success, bytes memory result) =
            address(harness).staticcall(abi.encodeCall(EmissionsHarness.resolve, (leafVoter)));

        // Then: It reverts for a handler that answers anything but one address.
        if (reverts || length_ != 32) expectRevert(expected, abi.encodePacked(Emissions.HandlerNotValid.selector));
        else if (uint256(word) > type(uint160).max) expectRevert(expected, "");
        assertExpected(expected, success, result);
        if (!success) return;

        // And: Else that address is the token of a leaf chain.
        assertEq(keccak256(result), keccak256(abi.encode(word, false, handler)));
    }

    function prove_resolve_AnEmptyAnswerOfTheHandlerIsNotValid() public {
        // Given: A handler that returns no data.
        vm.mockCall(handler, abi.encodeCall(IEmissionsHandler.RECEIPT_TOKEN, ()), "");
        Expected memory expected = newExpected();
        Revert memory answer;
        expectView(expected, leafVoter, abi.encodeCall(ILeafVoter.EMISSIONS_HANDLER, ()), answer, abi.encode(handler));

        // When: Resolving the emissions of the leaf voter.
        (bool success, bytes memory result) =
            address(harness).staticcall(abi.encodeCall(EmissionsHarness.resolve, (leafVoter)));

        // Then: It reverts.
        assertFalse(success);
        assertEq(result, abi.encodePacked(Emissions.HandlerNotValid.selector));
    }

    function prove_resolve_AnEmptyRevertOfTheHandlerIsTheRootChainWithTheTokenOfItsMinter(
        address token,
        Revert[7] memory answers
    ) public {
        // Given: A handler that reverts without data, and any answers up to the minter.
        vm.mockCallRevert(handler, abi.encodeCall(IEmissionsHandler.RECEIPT_TOKEN, ()), "");
        Expected memory expected = newExpected();
        expectView(
            expected, leafVoter, abi.encodeCall(ILeafVoter.EMISSIONS_HANDLER, ()), answers[0], abi.encode(handler)
        );
        expectView(
            expected, leafVoter, abi.encodeCall(ILeafVoter.ORCHESTRATOR, ()), answers[1], abi.encode(orchestrator)
        );
        expectView(
            expected,
            orchestrator,
            abi.encodeCall(ILeafMessageOrchestrator.adapter, ()),
            answers[2],
            abi.encode(adapter)
        );
        expectView(
            expected,
            adapter,
            abi.encodeCall(IRootLocalAdapter.ROOT_MESSAGE_ORCHESTRATOR, ()),
            answers[3],
            abi.encode(rootMessageOrchestrator)
        );
        expectView(
            expected,
            rootMessageOrchestrator,
            abi.encodeCall(IRootMessageOrchestrator.VOTER, ()),
            answers[4],
            abi.encode(voter)
        );
        expectView(expected, voter, abi.encodeCall(IVoter.MINTER, ()), answers[5], abi.encode(minter));
        expectView(expected, minter, abi.encodeCall(IMinter.TOKEN, ()), answers[6], abi.encode(token));

        // When: Resolving the emissions of the leaf voter.
        (bool success, bytes memory result) =
            address(harness).staticcall(abi.encodeCall(EmissionsHarness.resolve, (leafVoter)));

        // Then: It reverts only with one of these contracts.
        assertExpected(expected, success, result);
        if (!success) return;

        // And: Else it is the root chain, with the token of the minter.
        assertEq(keccak256(result), keccak256(abi.encode(token, true, handler)));
    }

    function prove_isMintable_IsTrueOnlyForAnActiveOrSunsetChain(uint256 status, Revert memory answer) public {
        // Given: Any answer of the leaf voter.
        Expected memory expected = newExpected();
        expectView(expected, leafVoter, abi.encodeCall(ILeafVoter.chainStatus, ()), answer, abi.encode(status));

        // When: Asking if the chain mints emissions.
        (bool success, bytes memory result) =
            address(harness).staticcall(abi.encodeCall(EmissionsHarness.isMintable, (leafVoter)));

        // Then: It reverts only with the leaf voter or for a status that does not exist.
        if (status > uint256(type(ILeafVoter.ChainStatus).max)) expectRevert(expected, "");
        assertExpected(expected, success, result);
        if (!success) return;

        // And: Else it does for a status of Active or Sunset.
        assertEq(
            abi.decode(result, (bool)),
            status == uint256(ILeafVoter.ChainStatus.Active) || status == uint256(ILeafVoter.ChainStatus.Sunset)
        );
    }
}
