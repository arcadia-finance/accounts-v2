/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { Factory_Fuzz_Test } from "./_Factory.fuzz.t.sol";

/**
 * @notice Fuzz tests for the function "setBaseURI" of contract "Factory".
 */
contract SetBaseURI_Factory_Fuzz_Test is Factory_Fuzz_Test {
    /* ///////////////////////////////////////////////////////////////
                              SETUP
    /////////////////////////////////////////////////////////////// */

    function setUp() public override {
        Factory_Fuzz_Test.setUp();
    }

    /*//////////////////////////////////////////////////////////////
                              TESTS
    //////////////////////////////////////////////////////////////*/
    function testFuzz_Revert_setBaseURI_NonOwner(string calldata uri, address unprivilegedAddress_) public {
        vm.assume(address(unprivilegedAddress_) != users.owner);

        vm.startPrank(unprivilegedAddress_);
        vm.expectRevert("UNAUTHORIZED");
        factory.setBaseURI(uri);
        vm.stopPrank();
    }

    function testFuzz_Success_setBaseURI(string calldata uri) public {
        vm.prank(users.owner);
        factory.setBaseURI(uri);

        string memory expectedUri = factory.baseURI();

        assertEq(expectedUri, uri);
    }

    function testFuzz_Success_UriOfId_EmptyBaseUri(string calldata uri, uint256 id) public {
        // Given: The base URI is changed to an empty string.
        vm.startPrank(users.owner);
        factory.setBaseURI(uri);
        factory.setBaseURI("");
        vm.stopPrank();

        // When: The URI of an id is queried.
        string memory actualUri = factory.tokenURI(id);

        // Then: The URI is empty.
        assertEq(actualUri, "");
    }

    function testFuzz_Success_UriOfId_ZeroId(string calldata uri) public {
        // Given: The base URI is not empty.
        vm.assume(bytes(uri).length > 0);
        vm.prank(users.owner);
        factory.setBaseURI(uri);

        // When: The URI of id zero is queried.
        string memory actualUri = factory.tokenURI(0);

        // Then: The URI ends with a zero.
        // forge-lint: disable-next-item(encode-packed-collision)
        assertEq(actualUri, string(abi.encodePacked(uri, "0")));
    }

    function testFuzz_Success_UriOfId(string calldata uri, uint256 id) public {
        vm.assume(bytes(uri).length > 0);
        vm.prank(users.owner);
        factory.setBaseURI(uri);

        string memory actualUri = factory.tokenURI(id);

        // forge-lint: disable-next-item(encode-packed-collision)
        assertEq(actualUri, string(abi.encodePacked(uri, vm.toString(id))));
    }
}
