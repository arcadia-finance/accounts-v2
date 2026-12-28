/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { Scenario_Test } from "./_Scenario.t.sol";

/**
 * @notice Scenario tests for the function "withdraw" of contract "AccountV5".
 */
abstract contract Withdraw_Scenario_Test is Scenario_Test {
    /*//////////////////////////////////////////////////////////////
                              TESTS
    //////////////////////////////////////////////////////////////*/

    function testScenario_Success_withdraw_ZeroAmount(uint256[SEED_LENGTH] memory seed) public {
        // Given: An Account with the asset.
        depositAsset(seed);

        // When: The owner withdraws a zero amount of the asset.
        withdrawAsset(0);

        // Then: The Account still holds the asset.
        assertEq(balanceOf(address(marginAccount)), assetAmount);
    }

    function testScenario_Success_withdraw_Full(uint256[SEED_LENGTH] memory seed) public {
        // Given: An Account with the asset.
        depositAsset(seed);

        // When: The owner withdraws the asset.
        withdrawAsset(assetAmount);

        // Then: The owner holds the asset.
        assertEq(balanceOf(users.accountOwner), assetAmount);

        // And: The Account holds no assets.
        (address[] memory heldAddresses,,) = marginAccount.generateAssetData();
        assertEq(heldAddresses.length, 0);
    }
}
