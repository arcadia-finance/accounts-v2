/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { Scenario_Test } from "./_Scenario.t.sol";

/**
 * @notice Scenario tests for the function "deposit" of contract "AccountV5".
 */
abstract contract Deposit_Scenario_Test is Scenario_Test {
    /*//////////////////////////////////////////////////////////////
                              TESTS
    //////////////////////////////////////////////////////////////*/

    function testScenario_Success_deposit(uint256[SEED_LENGTH] memory seed) public {
        // Given: An allowed asset of the Account owner.
        mintAsset(seed);
        allowAsset(seed);
        approveAsset();

        // When: The owner deposits the asset.
        vm.prank(users.accountOwner);
        marginAccount.deposit(toArray(asset), toArray(assetId), toArray(assetAmount));

        // Then: The Account holds the asset.
        assertEq(balanceOf(address(marginAccount)), assetAmount);

        // And: The asset is in the Account's asset data.
        (address[] memory heldAddresses, uint256[] memory heldIds, uint256[] memory heldAmounts) =
            marginAccount.generateAssetData();
        assertEq(heldAddresses[0], asset);
        assertEq(heldIds[0], assetId);
        assertEq(heldAmounts[0], assetAmount);
    }
}
