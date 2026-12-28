/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { ERC721TokenReceiver } from "../../../lib/solmate/src/tokens/ERC721.sol";

contract ReenteringERC721TokenReceiver {
    /* //////////////////////////////////////////////////////////////
                                STORAGE
    ////////////////////////////////////////////////////////////// */

    bytes internal data;

    /* //////////////////////////////////////////////////////////////
                                LOGIC
    ////////////////////////////////////////////////////////////// */

    function setData(bytes calldata data_) external {
        data = data_;
    }

    // forge-lint: disable-next-item(mixed-case-function)
    function onERC721Received(address, address, uint256, bytes calldata) external returns (bytes4) {
        (bool success, bytes memory result) = msg.sender.call(data);
        if (!success) {
            assembly {
                revert(add(result, 32), mload(result))
            }
        }
        return ERC721TokenReceiver.onERC721Received.selector;
    }
}
