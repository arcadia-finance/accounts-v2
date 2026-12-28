/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { PoolFees } from "../../../../lib/metadex/V3/src/pools/PoolFees.sol";
import { VolatilePool } from "../../../../lib/metadex/V3/src/pools/VolatilePool.sol";

contract PoolHarness is VolatilePool {
    /* //////////////////////////////////////////////////////////////
                                CONSTRUCTOR
    ////////////////////////////////////////////////////////////// */

    constructor(address token0_, address token1_) {
        (token0, token1) = (token0_, token1_);
        poolFees = address(new PoolFees(token0_, token1_));
    }

    /* //////////////////////////////////////////////////////////////
                                LOGIC
    ////////////////////////////////////////////////////////////// */

    function mint(address account, uint256 amount) external {
        _mint(account, amount);
    }

    function setFees(address account, uint256[3] memory fees0, uint256[3] memory fees1) external {
        (claimable0[account], index0, supplyIndex0[account]) = (fees0[0], fees0[1], fees0[2]);
        (claimable1[account], index1, supplyIndex1[account]) = (fees1[0], fees1[1], fees1[2]);
    }
}
