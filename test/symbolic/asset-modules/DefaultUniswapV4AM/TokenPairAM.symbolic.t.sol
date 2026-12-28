/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { AssetValueAndRiskFactors } from "../../../../src/libraries/AssetValuationLib.sol";
import { DerivedAM } from "../../../../src/asset-modules/abstracts/AbstractDerivedAM.sol";
import { DerivedAM_Symbolic_Test } from "./DerivedAM.symbolic.t.sol";
import { FixedPointMathLib } from "../../../../lib/solmate/src/utils/FixedPointMathLib.sol";
import { IPositionAM } from "./interfaces/IPositionAM.sol";
import { IRegistry } from "../../../../src/asset-modules/interfaces/IRegistry.sol";

/**
 * @notice Common logic and symbolic tests of the asset modules for assets of two tokens.
 */
abstract contract TokenPairAM_Symbolic_Test is DerivedAM_Symbolic_Test {
    using FixedPointMathLib for uint256;

    /* //////////////////////////////////////////////////////////////
                             STRUCTS
    ////////////////////////////////////////////////////////////// */

    struct FactorsAnswer {
        uint16[2] collateralFactors;
        uint16[2] liquidationFactors;
        bytes32 reason;
        bool reverts;
    }

    /* //////////////////////////////////////////////////////////////
                                VARIABLES
    ////////////////////////////////////////////////////////////// */

    uint256 internal assetToUnderlyingAssetsSlot;

    /* //////////////////////////////////////////////////////////////
                         HELPER FUNCTIONS
    ////////////////////////////////////////////////////////////// */

    function underlyingAssetsSlot(bytes32 assetKey) internal view returns (bytes32 slot) {
        slot = keccak256(abi.encode(assetKey, assetToUnderlyingAssetsSlot));
    }

    function setUnderlyingAssets(address target, bytes32 assetKey, bool added, bytes32[2] memory keys) internal {
        // Stages the keys of two underlying assets, or none.
        bytes32 slot = underlyingAssetsSlot(assetKey);
        if (added) setKeys(target, slot, 2, keys[0], keys[1]);
        else setKeys(target, slot, 0, bytes32(0), bytes32(0));
    }

    function setKeys(address target, bytes32 slot, uint256 length, bytes32 key0, bytes32 key1) internal {
        // Stages the words of an array of two keys.
        vm.store(target, slot, bytes32(length));
        slot = keccak256(abi.encode(slot));
        vm.store(target, slot, key0);
        vm.store(target, addToSlot(slot, 1), key1);
    }

    function setFactors(address[2] memory tokens, FactorsAnswer memory answer, address creditor) internal {
        // Stages any answer of the registry for the factors of both tokens.
        bytes memory call_ = abi.encodeWithSignature(
            "getRiskFactors(address,address[],uint256[])", creditor, getTokens(tokens), new uint256[](2)
        );
        if (answer.reverts) {
            vm.mockCallRevert(registry, call_, abi.encode(answer.reason));
            return;
        }
        uint16[] memory collateralFactors = new uint16[](2);
        uint16[] memory liquidationFactors = new uint16[](2);
        for (uint256 i; i < 2; ++i) {
            collateralFactors[i] = answer.collateralFactors[i];
            liquidationFactors[i] = answer.liquidationFactors[i];
        }
        vm.mockCall(registry, call_, abi.encode(collateralFactors, liquidationFactors));
    }

    function setRiskFactor(uint16 riskFactor, address creditor) internal returns (uint256 storedRiskFactor) {
        // Stages any risk factor of the creditor and reads it back.
        vm.store(address(assetModule), riskParamsSlot(creditor), bytes32(uint256(riskFactor) << 224));
        (,, storedRiskFactor) = DerivedAM(address(assetModule)).riskParams(creditor);
    }

    function setRates(address[2] memory tokens, AssetValueAndRiskFactors[2] memory rates, address creditor) internal {
        // Stages any rates of the registry for one ether of both tokens.
        uint256[] memory amounts = new uint256[](2);
        (amounts[0], amounts[1]) = (1e18, 1e18);
        AssetValueAndRiskFactors[] memory answer = new AssetValueAndRiskFactors[](2);
        (answer[0], answer[1]) = (rates[0], rates[1]);
        vm.mockCall(
            registry,
            abi.encodeCall(IRegistry.getValuesInUsdRecursive, (creditor, getTokens(tokens), new uint256[](2), amounts)),
            abi.encode(answer)
        );
    }

    function getTokens(address[2] memory tokens) internal pure returns (address[] memory tokens_) {
        tokens_ = new address[](2);
        (tokens_[0], tokens_[1]) = (tokens[0], tokens[1]);
    }

    function getTokenKeys(address[2] memory tokens) internal pure returns (bytes32[2] memory keys) {
        keys[0] = toWord(tokens[0]);
        keys[1] = toWord(tokens[1]);
    }

    function min(uint256 x, uint256 y) internal pure returns (uint256 z) {
        z = x < y ? x : y;
    }

    function getExpectedValue(uint256[2] memory amounts, AssetValueAndRiskFactors[2] memory rates, uint256 riskFactor)
        external
        pure
        returns (uint256 value, uint256 collateralFactor, uint256 liquidationFactor)
    {
        value = amounts[0].mulDivDown(rates[0].assetValue, 1e18) + amounts[1].mulDivDown(rates[1].assetValue, 1e18);
        collateralFactor = riskFactor.mulDivDown(min(rates[0].collateralFactor, rates[1].collateralFactor), 10_000);
        liquidationFactor = riskFactor.mulDivDown(min(rates[0].liquidationFactor, rates[1].liquidationFactor), 10_000);
    }

    /* //////////////////////////////////////////////////////////////
                              TESTS
    ////////////////////////////////////////////////////////////// */

    function prove_assetToUnderlyingAssets_ReadsTheKeyOfTheIndex(
        bytes32 assetKey,
        bytes32[2] memory keys,
        uint256 index
    ) public {
        // Given: Any two underlying assets.
        setUnderlyingAssets(address(assetModule), assetKey, true, keys);

        // When: Reading the one of any index.
        (bool success, bytes memory result) =
            address(assetModule).staticcall(abi.encodeCall(IPositionAM.assetToUnderlyingAssets, (assetKey, index)));

        // Then: It is its key, and any index above one reverts.
        assertEq(success, index < 2);
        if (success) assertEq(abi.decode(result, (bytes32)), index == 0 ? keys[0] : keys[1]);
        else assertEq(result, bytes(""));
    }

    function prove_calculateValueAndRiskFactors_AreTheValueOfBothAmountsAndTheLowestFactors(
        uint256[2] memory amounts,
        AssetValueAndRiskFactors[2] memory rates,
        address creditor,
        uint16 riskFactor
    ) public {
        // Given: Any amounts and any rates of both tokens.
        uint256 storedRiskFactor = setRiskFactor(riskFactor, creditor);
        uint256[] memory amounts_ = new uint256[](2);
        AssetValueAndRiskFactors[] memory rates_ = new AssetValueAndRiskFactors[](2);
        for (uint256 i; i < 2; ++i) {
            (amounts_[i], rates_[i]) = (amounts[i], rates[i]);
        }

        // When: Calculating the value and the risk factors.
        // Then: They are the value of both amounts and the lowest factors times the risk factor, rounded down.
        assertAnswersAs(
            abi.encodeCall(IPositionAM.calculateValueAndRiskFactors, (creditor, amounts_, rates_)),
            abi.encodeCall(this.getExpectedValue, (amounts, rates, storedRiskFactor))
        );
    }
}
