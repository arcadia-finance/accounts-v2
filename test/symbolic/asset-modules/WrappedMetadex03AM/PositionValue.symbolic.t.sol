/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { AssetModule } from "../../../../src/asset-modules/abstracts/AbstractAM.sol";
import { AssetModuleCallsMock } from "../../registries/AssetModuleCallsMock.sol";
import { AssetValueAndRiskFactors } from "../../../../src/libraries/AssetValuationLib.sol";
import { CallsMock } from "../../registries/CallsMock.sol";
import { DerivedAM } from "../../../../src/asset-modules/abstracts/AbstractDerivedAM.sol";
import { DerivedAMHarness } from "../DerivedAMHarness.sol";
import { FixedPointMathLib } from "../../../../lib/solmate/src/utils/FixedPointMathLib.sol";
import { IRegistry } from "../../../../src/asset-modules/interfaces/IRegistry.sol";
import { Owned } from "../../../../lib/solmate/src/auth/Owned.sol";
import { ProcessAsDerivedAM_Symbolic_Test } from "../DefaultUniswapV4AM/ProcessAsDerivedAM.symbolic.t.sol";

/**
 * @notice Common logic and symbolic tests of the asset modules that price their own positions of three underlying assets.
 */
// forge-lint: disable-next-item(unsafe-typecast)
abstract contract PositionValue_Symbolic_Test is ProcessAsDerivedAM_Symbolic_Test {
    using FixedPointMathLib for uint256;

    /* //////////////////////////////////////////////////////////////
                                 STRUCTS
    ////////////////////////////////////////////////////////////// */

    struct Rates {
        AssetValueAndRiskFactors[3] assets;
        bool reverts;
        bytes32 reason;
        uint16 riskFactor;
    }

    /* //////////////////////////////////////////////////////////////
                                  SETUP
    ////////////////////////////////////////////////////////////// */

    function setUp() public virtual override {
        calls = CallsMock(deployCode("CallsMock.sol:CallsMock"));
        registry = address(new AssetModuleCallsMock(address(calls)));
        underlyingAssets = address(new AssetModuleCallsMock(address(calls)));
        derivedAM = new DerivedAMHarness(address(this), registry, 2, underlyingAssets, true);
    }

    /* //////////////////////////////////////////////////////////////
                              HELPER FUNCTIONS
    ////////////////////////////////////////////////////////////// */

    function setUnderlyingAssets(uint256 positionId, address[3] memory assets) internal virtual;

    function setRates(address creditor, address[3] memory assets, Rates memory rates) internal {
        // Stages any answer of the registry for one ether of each underlying asset, and any risk factor.
        vm.store(address(assetModule), riskParamsSlot(creditor), bytes32(uint256(rates.riskFactor) << 224));
        address[] memory assets_ = new address[](3);
        uint256[] memory amounts = new uint256[](3);
        for (uint256 i; i < 3; ++i) {
            assets_[i] = assets[i];
            amounts[i] = 1e18;
        }
        bytes memory call_ =
            abi.encodeCall(IRegistry.getValuesInUsdRecursive, (creditor, assets_, new uint256[](3), amounts));
        if (rates.reverts) vm.mockCallRevert(registry, call_, abi.encode(rates.reason));
        else vm.mockCall(registry, call_, abi.encode(toArray(rates.assets)));
    }

    function toArray(AssetValueAndRiskFactors[3] memory assets)
        internal
        pure
        returns (AssetValueAndRiskFactors[] memory assets_)
    {
        assets_ = new AssetValueAndRiskFactors[](3);
        for (uint256 i; i < 3; ++i) {
            assets_[i] = assets[i];
        }
    }

    function toArray(uint256[3] memory amounts) internal pure returns (uint256[] memory amounts_) {
        amounts_ = new uint256[](3);
        for (uint256 i; i < 3; ++i) {
            amounts_[i] = amounts[i];
        }
    }

    function lower(uint256 riskFactor, uint256 factor) internal pure returns (uint256 lowered) {
        lowered = riskFactor.mulDivDown(factor, 10_000);
    }

    /* //////////////////////////////////////////////////////////////
                                  TESTS
    ////////////////////////////////////////////////////////////// */

    function prove_initialize_AddsTheAssetModuleAsItsOwnAssetForTheOwner(
        address caller,
        address owner,
        CallsMock.Answer memory answer
    ) public {
        // Given: Any owner, and a registry that returns or reverts.
        vm.store(address(assetModule), OWNER_SLOT, toWord(owner));
        bool added = assetModule.inAssetModule(address(assetModule));
        calls.addAnswer(answer);

        // When: Any caller initializes the asset module.
        vm.prank(caller);
        (bool success, bytes memory result) = address(assetModule).call(abi.encodeWithSignature("initialize()"));

        // Then: It reverts unless the owner calls, and with the registry.
        assertEq(success, caller == owner && !answer.reverts);
        if (caller != owner) assertEq(result, toError("UNAUTHORIZED"));
        else if (answer.reverts) assertEq(keccak256(result), keccak256(abi.encode(answer.word0, answer.word1)));

        // And: Else the registry gets the asset module as an ERC721.
        assertFalse(added);
        assertEq(assetModule.inAssetModule(address(assetModule)), success);
        assertEq(calls.callsLength(), success ? 1 : 0);
        if (!success) return;
        (bytes32 dataHash, address callee) = calls.calls(0);
        assertEq(callee, registry);
        assertEq(dataHash, keccak256(abi.encodeCall(IRegistry.addAsset, (2, address(assetModule)))));
    }

    function prove_processDirectWithdrawal_OfTheWholeExposureLeavesNoExposure(
        ExposureState memory state,
        address[3] memory assets,
        uint256[3] memory lastAmounts,
        uint256 amount
    ) public {
        // Given: Any exposures of the creditor to a position and its underlying assets.
        address target = address(assetModule);
        bytes32 assetKey = getAssetKey(target, uint96(state.assetId));
        vm.assume(amount >= state.exposuresWord % 2 ** 112 && amount < 2 ** 255);
        setUnderlyingAssets(uint96(state.assetId), assets);
        vm.store(target, exposuresSlot(state.creditor, assetKey), bytes32(state.exposuresWord));
        vm.store(target, riskParamsSlot(state.creditor), bytes32(state.riskParamsWord));
        for (uint256 i; i < 3; ++i) {
            vm.assume(lastAmounts[i] < 2 ** 255);
            vm.store(target, underlyingSlot(state.creditor, assetKey, i), bytes32(lastAmounts[i]));
            calls.addAnswer(CallsMock.Answer({ word0: 0, word1: 0, reverts: false }));
        }

        // When: The registry processes a direct withdrawal of at least the exposure.
        vm.prank(registry);
        DerivedAM(target).processDirectWithdrawal(state.creditor, target, uint96(state.assetId), amount);

        // Then: No exposure to the position and to its underlying assets is left.
        assertEq(uint256(vm.load(target, exposuresSlot(state.creditor, assetKey))) % 2 ** 224, 0);
        for (uint256 i; i < 3; ++i) {
            assertEq(uint256(vm.load(target, underlyingSlot(state.creditor, assetKey, i))), 0);
        }

        // And: The registry gets the full decrease of each underlying asset.
        assertEq(calls.callsLength(), 3);
        for (uint256 i; i < 3; ++i) {
            (bytes32 dataHash, address callee) = calls.calls(i);
            assertEq(callee, registry);
            assertEq(
                dataHash,
                keccak256(
                    abi.encodeCall(
                        IRegistry.getUsdValueExposureToUnderlyingAssetAfterWithdrawal,
                        (state.creditor, assets[i], 0, 0, -int256(lastAmounts[i]))
                    )
                )
            );
        }
    }

    function prove_getValue_OfAmountZeroIsZero(
        address creditor,
        uint96 positionId,
        address[3] memory assets,
        Rates memory rates
    ) public {
        // Given: Any position, and any rates of the registry.
        rates.reverts = false;
        setUnderlyingAssets(positionId, assets);
        setRates(creditor, assets, rates);

        // When: Getting the value of an amount of zero.
        (uint256 value, uint256 collateralFactor, uint256 liquidationFactor) =
            DerivedAM(address(assetModule)).getValue(creditor, address(assetModule), positionId, 0);

        // Then: It is zero, and so are the risk factors.
        assertEq(value, 0);
        assertEq(collateralFactor, 0);
        assertEq(liquidationFactor, 0);
    }

    function prove_ASSET_TYPE_REGISTRY_owner_ReadTheirValues(address owner) public {
        // Given: Any owner.
        vm.store(address(assetModule), OWNER_SLOT, toWord(owner));

        // When: Reading the owner, the registry and the asset type.
        // Then: They are the stored owner, the registry of the constructor and ERC721.
        assertEq(Owned(address(assetModule)).owner(), owner);
        assertEq(assetModule.REGISTRY(), registry);
        assertEq(AssetModule(address(assetModule)).ASSET_TYPE(), 2);
    }
}
