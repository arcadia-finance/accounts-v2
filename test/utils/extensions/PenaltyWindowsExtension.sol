/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { PenaltyWindows } from "../../../src/asset-modules/Metadex03/libraries/PenaltyWindows.sol";

contract PenaltyWindowsExtension {
    function isOpen(address gauge, address account) external view returns (bool open) {
        open = PenaltyWindows.isOpen(gauge, account);
    }
}
