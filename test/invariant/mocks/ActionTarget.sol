/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.30;

import { ActionTargetMock } from "../../utils/mocks/action-targets/ActionTargetMock.sol";

contract ActionTarget is ActionTargetMock {
    // forge-lint: disable-next-item(mixed-case-function)
    function onERC1155Received(address, address, uint256, uint256, bytes calldata) external pure returns (bytes4) {
        return this.onERC1155Received.selector;
    }
}
