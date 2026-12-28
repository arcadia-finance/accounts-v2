/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { AccountV5_Fuzz_Test } from "./_AccountV5.fuzz.t.sol";
import { AssetValuationLib } from "../../../../src/libraries/AssetValuationLib.sol";

/**
 * @notice Fuzz tests for the function "isAccountLiquidatable" of contract "AccountV5".
 */
// forge-lint: disable-next-item(unsafe-typecast)
contract IsAccountLiquidatable_AccountV5_Fuzz_Test is AccountV5_Fuzz_Test {
    /* ///////////////////////////////////////////////////////////////
                              SETUP
    /////////////////////////////////////////////////////////////// */

    function setUp() public override {
        AccountV5_Fuzz_Test.setUp();

        // Given: Stable1 has a liquidation value of 1:1 its amount and no collateral value.
        vm.prank(users.riskManager);
        registry.setRiskParametersOfPrimaryAsset(
            address(creditorStable1),
            address(mockERC20.stable1),
            0,
            type(uint112).max,
            0,
            uint16(AssetValuationLib.ONE_4)
        );
    }

    /*//////////////////////////////////////////////////////////////
                              TESTS
    //////////////////////////////////////////////////////////////*/
    function testFuzz_Success_isAccountLiquidatable_NoOpenPosition(uint112 liquidationValue, uint96 minimumMargin)
        public
    {
        // Given: An Account without open position.
        liquidationValue = uint112(bound(liquidationValue, 0, type(uint112).max - 1));
        depositErc20InAccount(mockERC20.stable1, liquidationValue, users.accountOwner, address(accountExtension));
        accountExtension.setMinimumMargin(minimumMargin);

        // When: "isAccountLiquidatable" is called.
        // Then: The Account is not liquidatable.
        assertFalse(accountExtension.isAccountLiquidatable());
    }

    function testFuzz_Success_isAccountLiquidatable_InsufficientMargin(
        uint112 liquidationValue,
        uint96 minimumMargin,
        uint256 openPosition
    ) public {
        // Given: An Account with collateral.
        liquidationValue = uint112(bound(liquidationValue, 0, type(uint112).max - 1));
        depositErc20InAccount(mockERC20.stable1, liquidationValue, users.accountOwner, address(accountExtension));
        accountExtension.setMinimumMargin(minimumMargin);

        // And: The open position plus the minimum margin is bigger than the liquidation value.
        openPosition = bound(
            openPosition,
            liquidationValue > minimumMargin ? liquidationValue - minimumMargin + 1 : 1,
            type(uint256).max - minimumMargin
        );
        creditorStable1.setOpenPosition(address(accountExtension), openPosition);

        // When: "isAccountLiquidatable" is called.
        // Then: The Account is liquidatable.
        assertTrue(accountExtension.isAccountLiquidatable());
    }

    function testFuzz_Success_isAccountLiquidatable_SufficientMargin(
        uint112 liquidationValue,
        uint96 minimumMargin,
        uint256 openPosition
    ) public {
        // Given: An Account with collateral.
        liquidationValue = uint112(bound(liquidationValue, uint256(minimumMargin) + 1, type(uint112).max - 1));
        depositErc20InAccount(mockERC20.stable1, liquidationValue, users.accountOwner, address(accountExtension));
        accountExtension.setMinimumMargin(minimumMargin);

        // And: The open position plus the minimum margin is at most the liquidation value.
        openPosition = bound(openPosition, 1, liquidationValue - minimumMargin);
        creditorStable1.setOpenPosition(address(accountExtension), openPosition);

        // When: "isAccountLiquidatable" is called.
        // Then: The Account is not liquidatable.
        assertFalse(accountExtension.isAccountLiquidatable());
    }
}
