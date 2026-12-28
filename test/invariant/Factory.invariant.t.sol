/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { AccountPlaceholder } from "../../src/accounts/AccountPlaceholder.sol";
import { AccountV5 } from "../../src/accounts/AccountV5.sol";
import { FactoryErrors } from "../../src/libraries/Errors.sol";
import { Invariant_Test } from "./Invariant.t.sol";
import { Regime } from "./handlers/Ledger.sol";
import { RegistryL2 } from "../../src/registries/RegistryL2.sol";

/**
 * @notice Invariant tests for contract "Factory".
 */
contract Factory_Invariant_Test is Invariant_Test {
    /* //////////////////////////////////////////////////////////////
                                CONSTANTS
    ////////////////////////////////////////////////////////////// */

    bytes32 internal constant IMPLEMENTATION_SLOT = 0x360894a13ba1a3210667c828492db98dca3e2076cc3735a920a3ca505d382bbc;

    /* //////////////////////////////////////////////////////////////
                                 PROBES
    ////////////////////////////////////////////////////////////// */

    function testFuzz_Success_probe_UpgradeThereAndBack(uint256 seed) public {
        // Given: An account without a creditor.
        address account_ = ledger.accountIn(Regime.NoCreditor, seed);

        // When: Its owner upgrades it to the other version, and back.
        while (ledger.versionOf(account_) != 4) {
            seed = nextSeed(seed);
            accountOwnerHandler.upgradeAccount(indexOf(account_), seed);
        }
        assertInvariants();
        while (ledger.versionOf(account_) != 5) {
            seed = nextSeed(seed);
            accountOwnerHandler.upgradeAccount(indexOf(account_), seed);
        }

        // Then: It has the version it had before.
        assertGe(accountOwnerHandler.successes(accountOwnerHandler.upgradeAccount.selector), 2);
        assertInvariants();
    }

    function testFuzz_Success_probe_BlockedVersion(uint256 seed) public {
        // Given: A new version that the owner blocks.
        while (protocolOwnerHandler.successes(protocolOwnerHandler.setNewAccountInfo.selector) == 0) {
            seed = nextSeed(seed);
            protocolOwnerHandler.setNewAccountInfo(seed);
        }
        uint256 version = factory.latestAccountVersion();
        protocolOwnerHandler.blockAccountVersion(version);

        // When: Owners create accounts with any version.
        while (
            accountOwnerHandler.revertsByReason(
                    accountOwnerHandler.createAccount.selector, FactoryErrors.AccountVersionBlocked.selector
                ) == 0
        ) {
            seed = nextSeed(seed);
            accountOwnerHandler.createAccount(seed, uint32(seed), seed, seed);
        }

        // Then: The blocked version is refused.
        assertTrue(factory.accountVersionBlocked(version));
        assertInvariants();

        // When: The owner blocks a version accounts are upgraded to, and owners upgrade.
        while (!factory.accountVersionBlocked(4)) {
            seed = nextSeed(seed);
            protocolOwnerHandler.blockAccountVersion(seed);
        }
        while (
            accountOwnerHandler.revertsByReason(
                    accountOwnerHandler.upgradeAccount.selector, FactoryErrors.AccountVersionBlocked.selector
                ) == 0
        ) {
            seed = nextSeed(seed);
            accountOwnerHandler.upgradeAccount(seed, seed);
        }

        // Then: That version is refused too.
        assertInvariants();
    }

    function testFuzz_Success_probe_AccountBoughtIn(uint256 seed, address initiator) public {
        // Given: An account in auction.
        address account_ = givenAuction(seed, initiator);
        address owner = ledger.ownerOf(account_);

        // When: Recipients of its creditor receive it, until the owner is another one.
        while (ledger.ownerOf(account_) == owner) {
            seed = nextSeed(seed);
            liquidatorHandler.auctionBoughtIn(indexOf(account_), seed);
        }

        // Then: The recipient has the account and its NFT.
        assertNotEq(factory.ownerOfAccount(account_), owner);
        assertInvariants();
    }

    /* //////////////////////////////////////////////////////////////
                               INVARIANTS
    ////////////////////////////////////////////////////////////// */

    function invariant_oneNftPerAccount() public view {
        uint256 length = factory.allAccountsLength();
        assertEq(length, ledger.accountsLength());
        for (uint256 i; i < length; ++i) {
            assertEq(factory.allAccounts(i), ledger.accounts(i));
            assertEq(factory.accountIndex(factory.allAccounts(i)), i + 1);
            assertEq(factory.ownerOf(i + 1), ledger.ownerOf(factory.allAccounts(i)));
        }

        uint256 balances;
        for (uint256 i; i < ledger.ownersLength(); ++i) {
            balances += factory.balanceOf(ledger.owners(i));
        }
        assertEq(balances, length);
    }

    function invariant_versions() public view {
        uint256 latestVersion = factory.latestAccountVersion();
        assertEq(latestVersion, protocolOwnerHandler.ghostLatestVersion());
        for (uint256 version = 1; version <= latestVersion; ++version) {
            (address registry_, address implementation,) = factory.versionInformation(version);
            assertEq(implementation, protocolOwnerHandler.ghostImplementationOf(version));
            assertEq(registry_, protocolOwnerHandler.ghostRegistryOf(version));
            assertEq(AccountPlaceholder(implementation).ACCOUNT_VERSION(), version);
            assertEq(AccountPlaceholder(implementation).FACTORY(), address(factory));
            assertEq(RegistryL2(registry_).FACTORY(), address(factory));
        }
    }

    function invariant_versionOfAnAccount() public view {
        for (uint256 i; i < ledger.accountsLength(); ++i) {
            address account_ = ledger.accounts(i);
            uint256 version = AccountV5(account_).ACCOUNT_VERSION();
            assertEq(version, ledger.versionOf(account_));
            assertLe(version, factory.latestAccountVersion());
            (, address implementation,) = factory.versionInformation(version);
            assertEq(address(uint160(uint256(vm.load(account_, IMPLEMENTATION_SLOT)))), implementation);
        }
    }

    function invariant_blockedForGood() public view {
        for (uint256 version; version <= factory.latestAccountVersion(); ++version) {
            assertEq(factory.accountVersionBlocked(version), protocolOwnerHandler.ghostIsBlocked(version));
        }
        assertEq(accountOwnerHandler.ghostAccountsOfBlockedVersions(), 0);
    }

    /* //////////////////////////////////////////////////////////////
                             HELPER FUNCTIONS
    ////////////////////////////////////////////////////////////// */

    function assertInvariants() internal view {
        invariant_oneNftPerAccount();
        invariant_versions();
        invariant_versionOfAnAccount();
        invariant_blockedForGood();
        invariant_revertsOnlyForExpectedReasons();
    }
}
