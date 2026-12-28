/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { CommonBase } from "../../../lib/forge-std/src/Base.sol";
import { StdCheats } from "../../../lib/forge-std/src/StdCheats.sol";
import { StdUtils } from "../../../lib/forge-std/src/StdUtils.sol";

/**
 * @notice Common logic needed by all handler contracts.
 */
abstract contract BaseHandler is CommonBase, StdCheats, StdUtils {
    /* //////////////////////////////////////////////////////////////
                                CONSTANTS
    ////////////////////////////////////////////////////////////// */

    uint256 internal constant BLOCK_TIME = 2;
    uint256 internal constant ILLEGAL_ODDS = 4;
    bytes4 public constant EMPTY_REVERT = bytes4(keccak256("BaseHandler.emptyRevert"));
    address internal constant BLOCK_HOLD = address(uint160(uint256(keccak256("BaseHandler.blockHold"))));

    /* //////////////////////////////////////////////////////////////
                                VARIABLES
    ////////////////////////////////////////////////////////////// */

    uint256 public heldBlocks;
    // The calls that reverted where they had to succeed, or with another reason than the one that is due.
    uint256 public ghostUnexpectedReverts;
    // The calls that went through where a revert was due.
    uint256 public ghostUnexpectedSuccesses;

    mapping(bytes4 selector => uint256 count) public calls;
    mapping(bytes4 selector => uint256 count) public successes;
    mapping(bytes4 selector => uint256 count) public reverts;
    mapping(bytes4 selector => mapping(bytes4 reason => uint256 count)) public revertsByReason;

    /* //////////////////////////////////////////////////////////////
                                MODIFIERS
    ////////////////////////////////////////////////////////////// */

    modifier countCall(bytes4 selector) {
        calls[selector]++;
        _;
    }

    modifier advanceBlock() {
        if (vm.load(BLOCK_HOLD, 0) == 0) {
            vm.roll(vm.getBlockNumber() + 1);
            vm.warp(vm.getBlockTimestamp() + BLOCK_TIME);
        } else {
            vm.store(BLOCK_HOLD, 0, 0);
            heldBlocks++;
        }
        _;
        _afterAction();
    }

    /* //////////////////////////////////////////////////////////////
                                 ACTIONS
    ////////////////////////////////////////////////////////////// */

    function holdTheBlock() external {
        vm.store(BLOCK_HOLD, 0, bytes32(uint256(1)));
    }

    /* //////////////////////////////////////////////////////////////
                             HELPER FUNCTIONS
    ////////////////////////////////////////////////////////////// */

    function _afterAction() internal virtual { }

    function _call(bytes4 selector, address caller, address target, bytes memory data, bytes4 expected)
        internal
        returns (bool success, bytes memory result)
    {
        vm.prank(caller, caller);
        (success, result) = target.call(data);
        if (success) {
            successes[selector]++;
            if (expected != bytes4(0)) ghostUnexpectedSuccesses++;
        } else {
            _recordRevert(selector, result);
            if (_selectorOf(result) != expected) ghostUnexpectedReverts++;
        }
    }

    function _recordRevert(bytes4 selector, bytes memory reason) internal {
        reverts[selector]++;
        revertsByReason[selector][_selectorOf(reason)]++;
    }

    function _nextSeed(uint256 seed) internal pure returns (uint256 next) {
        next = uint256(keccak256(abi.encode(seed)));
    }

    function _isIllegal(uint256 seed) internal pure returns (bool isIllegal) {
        isIllegal = _nextSeed(seed) % ILLEGAL_ODDS == 0;
    }

    function _boundAbove(uint256 seed, uint256 amount, uint256 total) internal pure returns (uint256 value) {
        // Draws more than an amount, every other time at most the total that it is a part of.
        bool isWithinTotal = total > amount && _nextSeed(_nextSeed(seed)) % 2 == 0;
        value = bound(seed, amount + 1, isWithinTotal ? total : type(uint128).max);
    }

    function _errorOf(string memory message) internal pure returns (bytes4 selector) {
        selector = _selectorOf(abi.encodeWithSignature("Error(string)", message));
    }

    function _selectorOf(bytes memory reason) internal pure returns (bytes4 selector) {
        if (reason.length < 4) return EMPTY_REVERT;
        assembly {
            selector := mload(add(reason, 32))
        }
        if (selector == bytes4(keccak256("Error(string)")) || selector == bytes4(keccak256("Panic(uint256)"))) {
            selector = bytes4(keccak256(reason));
        }
    }
}
