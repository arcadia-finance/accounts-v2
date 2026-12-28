/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { Emissions } from "../../../../src/asset-modules/Metadex03/libraries/Emissions.sol";

contract EmissionsHarness {
    function resolve(address leafVoter) external view returns (address token, bool isRoot, address handler) {
        (token, isRoot, handler) = Emissions.resolve(leafVoter);
    }

    function isMintable(address leafVoter) external view returns (bool mintable) {
        mintable = Emissions.isMintable(leafVoter);
    }
}
