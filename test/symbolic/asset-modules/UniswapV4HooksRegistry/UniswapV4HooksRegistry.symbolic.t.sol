/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { AnswersMock } from "../../registries/AnswersMock.sol";
import { AssetModuleCallsMock } from "../../registries/AssetModuleCallsMock.sol";
import { AssetModule } from "../../../../src/asset-modules/abstracts/AbstractAM.sol";
import { AssetModule_Symbolic_Test } from "../ERC20PrimaryAM/AssetModule.symbolic.t.sol";
import { AssetValueAndRiskFactors } from "../../../../src/libraries/AssetValuationLib.sol";
import { CallsMock } from "../../registries/CallsMock.sol";
import { IAssetModule } from "../../../../src/interfaces/IAssetModule.sol";
import { ICreditor } from "../../../../src/interfaces/ICreditor.sol";
import { IDerivedAM } from "../../../../src/interfaces/IDerivedAM.sol";
import { IPositionManager } from "../../../../src/asset-modules/UniswapV4/interfaces/IPositionManager.sol";
import { IRegistry } from "../../../../src/asset-modules/interfaces/IRegistry.sol";
import { RegistryErrors } from "../../../../src/libraries/Errors.sol";
import { UniswapV4HooksRegistry } from "../../../../src/asset-modules/UniswapV4/UniswapV4HooksRegistry.sol";
import { Vm } from "../../../../lib/forge-std/src/Vm.sol";

/**
 * @notice Symbolic tests for the contract "UniswapV4HooksRegistry".
 */
contract UniswapV4HooksRegistry_Symbolic_Test is AssetModule_Symbolic_Test {
    /* //////////////////////////////////////////////////////////////
                                CONSTANTS
    ////////////////////////////////////////////////////////////// */

    address internal constant CREDITOR = address(0xC4ED);
    uint256 internal constant HOOKS_TO_ASSET_MODULE_SLOT = 4;
    uint256 internal constant IN_REGISTRY_SLOT = 2;
    uint256 internal constant IS_ASSET_MODULE_SLOT = 3;
    address internal constant POOL_MANAGER = address(0x9001);
    address internal constant POSITION_MANAGER = address(0x9002);

    /* //////////////////////////////////////////////////////////////
                                 STRUCTS
    ////////////////////////////////////////////////////////////// */

    struct Position {
        uint256 assetId;
        address currency0;
        address currency1;
        uint24 fee;
        int24 tickSpacing;
        address hooks;
        uint256 info;
        bytes32 reason;
        bool reverts;
        bool added;
    }

    struct Input {
        address caller;
        address creditor;
        address asset;
        uint256 amount;
        int256 delta;
    }

    /* //////////////////////////////////////////////////////////////
                             TEST CONTRACTS
    ////////////////////////////////////////////////////////////// */

    address internal defaultUniswapV4AM;
    address internal hooksAssetModule;
    address internal registry;
    UniswapV4HooksRegistry internal hooksRegistry;

    /* //////////////////////////////////////////////////////////////
                                  SETUP
    ////////////////////////////////////////////////////////////// */

    function setUp() public override {
        super.setUp();
        registry = address(new AssetModuleCallsMock(address(calls)));
        hooksAssetModule = address(new AssetModuleCallsMock(address(calls)));
        vm.mockCall(POSITION_MANAGER, abi.encodeCall(IPositionManager.poolManager, ()), abi.encode(POOL_MANAGER));
        hooksRegistry = new UniswapV4HooksRegistry(address(this), registry, POSITION_MANAGER);
        assetModule = AssetModule(address(hooksRegistry));
        defaultUniswapV4AM = hooksRegistry.DEFAULT_UNISWAP_V4_AM();
    }

    /* //////////////////////////////////////////////////////////////
                              HELPER FUNCTIONS
    ////////////////////////////////////////////////////////////// */

    function inRegistrySlot(address hooks) internal pure returns (bytes32 slot) {
        slot = keccak256(abi.encode(hooks, IN_REGISTRY_SLOT));
    }

    function isAssetModuleSlot(address assetModule_) internal pure returns (bytes32 slot) {
        slot = keccak256(abi.encode(assetModule_, IS_ASSET_MODULE_SLOT));
    }

    function hooksToAssetModuleSlot(address hooks) internal pure returns (bytes32 slot) {
        slot = keccak256(abi.encode(hooks, HOOKS_TO_ASSET_MODULE_SLOT));
    }

    function setPosition(Position memory position) internal {
        // Stages any answer of the position manager, and an asset module or none for the hooks.
        bytes memory call_ = abi.encodeCall(IPositionManager.getPoolAndPositionInfo, (position.assetId));
        if (position.reverts) {
            vm.mockCallRevert(POSITION_MANAGER, call_, abi.encode(position.reason));
        } else {
            vm.mockCall(
                POSITION_MANAGER,
                call_,
                abi.encode(
                    position.currency0,
                    position.currency1,
                    position.fee,
                    position.tickSpacing,
                    position.hooks,
                    position.info
                )
            );
        }
        vm.store(
            address(hooksRegistry),
            hooksToAssetModuleSlot(position.hooks),
            position.added ? toWord(hooksAssetModule) : bytes32(0)
        );
    }

    function getModule(Position memory position) internal view returns (address module) {
        if (position.tickSpacing == 0) return address(0);
        uint256 removeFlags = uint256(uint160(position.hooks)) >> 8 & 3;
        module = removeFlags == 0 ? defaultUniswapV4AM : position.added ? hooksAssetModule : address(0);
    }

    function assertForwardsToTheModule(
        Position memory position,
        address caller,
        CallsMock.Answer memory answer,
        bytes memory call_
    ) internal {
        setPosition(position);
        vm.etch(defaultUniswapV4AM, hooksAssetModule.code);
        calls.addAnswer(answer);
        vm.prank(caller);
        (bool success, bytes memory result) = address(hooksRegistry).call(call_);

        address module = getModule(position);
        assertEq(success, caller == registry && !position.reverts && module != address(0) && !answer.reverts);
        if (caller != registry) {
            assertEq(keccak256(result), keccak256(abi.encodeWithSelector(AssetModule.OnlyRegistry.selector)));
        } else if (position.reverts) {
            assertEq(keccak256(result), keccak256(abi.encode(position.reason)));
        } else if (module == address(0)) {
            assertEq(result, bytes(""));
        } else {
            bytes memory words = abi.encode(answer.word0, answer.word1);
            if (success) {
                bytes4 selector = bytes4(call_);
                if (selector == IAssetModule.processDirectWithdrawal.selector) words = "";
                else if (selector != IAssetModule.processIndirectDeposit.selector) words = abi.encode(answer.word0);
            }
            assertEq(keccak256(result), keccak256(words));
        }

        assertEq(calls.callsLength(), success ? 1 : 0);
        if (!success) return;
        (bytes32 dataHash, address callee) = calls.calls(0);
        assertEq(dataHash, keccak256(call_));
        assertEq(callee, module);
    }

    function assertForwardsToTheRegistry(
        address caller,
        uint256 isAssetModuleWord,
        CallsMock.Answer memory answer,
        bytes memory call_,
        uint256 words
    ) internal {
        vm.store(address(hooksRegistry), isAssetModuleSlot(caller), bytes32(isAssetModuleWord));
        calls.addAnswer(answer);
        vm.prank(caller);
        (bool success, bytes memory result) = address(hooksRegistry).call(call_);

        bool isAssetModule = isAssetModuleWord % 2 ** 8 != 0;
        assertEq(success, isAssetModule && !answer.reverts);
        if (!isAssetModule) {
            assertEq(keccak256(result), keccak256(abi.encodeWithSelector(RegistryErrors.OnlyAssetModule.selector)));
        } else {
            assertEq(
                keccak256(result),
                keccak256(!success || words == 2 ? abi.encode(answer.word0, answer.word1) : abi.encode(answer.word0))
            );
        }

        assertEq(calls.callsLength(), success ? 1 : 0);
        if (!success) return;
        (bytes32 dataHash, address callee) = calls.calls(0);
        assertEq(dataHash, keccak256(call_));
        assertEq(callee, registry);
    }

    /* //////////////////////////////////////////////////////////////
                                  TESTS
    ////////////////////////////////////////////////////////////// */

    function prove_constructor_DeploysTheDefaultModuleOfItsOwnerAndAddsIt(address owner, address registry_) public {
        // Given: Any owner and registry.
        // When: Deploying the hooks registry.
        UniswapV4HooksRegistry deployed;
        vm.recordLogs();
        try new UniswapV4HooksRegistry(owner, registry_, POSITION_MANAGER) returns (UniswapV4HooksRegistry deployed_) {
            deployed = deployed_;
        } catch { }

        // Then: It has them, with asset type 2.
        assertTrue(address(deployed) != address(0));
        assertEq(deployed.owner(), owner);
        assertEq(deployed.REGISTRY(), registry_);
        assertEq(deployed.ASSET_TYPE(), 2);

        // And: The default module has the same owner, and the hooks registry as its registry.
        AssetModule module = AssetModule(deployed.DEFAULT_UNISWAP_V4_AM());
        assertEq(module.owner(), owner);
        assertEq(module.REGISTRY(), address(deployed));
        assertEq(module.ASSET_TYPE(), 2);
        assertTrue(deployed.isAssetModule(address(module)));

        // And: The default module is emitted last.
        Vm.Log[] memory logs = vm.getRecordedLogs();
        assertEq(logs[logs.length - 1].topics[0], UniswapV4HooksRegistry.AssetModuleAdded.selector);
        assertEq(logs[logs.length - 1].data, abi.encode(module));
    }

    function prove_isAssetModule_hooksToAssetModule_ReadTheirWords(address key, uint256 flagWord, address module)
        public
    {
        // Given: Any words of an asset module and of a hooks contract.
        vm.store(address(hooksRegistry), isAssetModuleSlot(key), bytes32(flagWord));
        vm.store(address(hooksRegistry), hooksToAssetModuleSlot(key), toWord(module));

        // When: Reading them.
        // Then: They are the stored ones.
        assertEq(hooksRegistry.isAssetModule(key), flagWord % 2 ** 8 != 0);
        assertEq(hooksRegistry.hooksToAssetModule(key), module);
    }

    function prove_addAssetModule_RevertsAtItsFirstFailingCheckAndElseAddsTheModule(
        address caller,
        address owner,
        address module,
        bool added,
        bytes32 otherSlot,
        bytes32 otherWord
    ) public {
        // Given: Any owner, and a module that is added or not.
        vm.assume(otherSlot != isAssetModuleSlot(module) && otherSlot != OWNER_SLOT);
        vm.store(address(hooksRegistry), otherSlot, otherWord);
        vm.store(address(hooksRegistry), OWNER_SLOT, toWord(owner));
        vm.store(address(hooksRegistry), isAssetModuleSlot(module), toWord(added));

        // When: The caller adds the module.
        vm.recordLogs();
        vm.prank(caller);
        (bool success, bytes memory result) =
            address(hooksRegistry).call(abi.encodeCall(UniswapV4HooksRegistry.addAssetModule, (module)));

        // Then: It reverts at its first failing check.
        assertEq(success, caller == owner && !added);
        if (caller != owner) {
            assertEq(result, toError("UNAUTHORIZED"));
        } else if (added) {
            assertEq(result, abi.encodeWithSelector(RegistryErrors.AssetModNotUnique.selector));
        }

        // And: Else the module is added. Nothing else is written.
        assertEq(hooksRegistry.isAssetModule(module), added || success);
        assertEq(hooksRegistry.owner(), owner);
        assertEq(vm.load(address(hooksRegistry), otherSlot), otherWord);
        Vm.Log[] memory logs = vm.getRecordedLogs();
        assertEq(logs.length, success ? 1 : 0);
        if (!success) return;
        assertEq(logs[0].topics[0], UniswapV4HooksRegistry.AssetModuleAdded.selector);
        assertEq(keccak256(logs[0].data), keccak256(abi.encode(module)));
    }

    function prove_setProtocol_RevertsAtItsFirstFailingCheckAndElseAddsThePositionManager(
        address caller,
        address owner,
        CallsMock.Answer memory answer,
        bytes32 otherSlot,
        bytes32 otherWord
    ) public {
        // Given: Any owner, and any answer of the registry.
        vm.assume(otherSlot != inAssetModuleSlot(POSITION_MANAGER) && otherSlot != OWNER_SLOT);
        vm.store(address(hooksRegistry), otherSlot, otherWord);
        vm.store(address(hooksRegistry), OWNER_SLOT, toWord(owner));
        calls.addAnswer(answer);

        // When: The caller sets the protocol.
        vm.prank(caller);
        (bool success, bytes memory result) =
            address(hooksRegistry).call(abi.encodeCall(UniswapV4HooksRegistry.setProtocol, ()));

        // Then: It reverts unless the owner calls, and with the reason of the registry.
        assertEq(success, caller == owner && !answer.reverts);
        if (caller != owner) {
            assertEq(result, toError("UNAUTHORIZED"));
        } else if (answer.reverts) {
            assertEq(keccak256(result), keccak256(abi.encode(answer.word0, answer.word1)));
        }

        // And: Else the registry gets the position manager with asset type 2. Nothing else is written.
        assertEq(hooksRegistry.inAssetModule(POSITION_MANAGER), success);
        assertEq(vm.load(address(hooksRegistry), otherSlot), otherWord);
        assertEq(calls.callsLength(), success ? 1 : 0);
        if (!success) return;
        (bytes32 dataHash, address callee) = calls.calls(0);
        assertEq(dataHash, keccak256(abi.encodeCall(IRegistry.addAsset, (uint96(2), POSITION_MANAGER))));
        assertEq(callee, registry);
    }

    function prove_addHooks_RevertsAtItsFirstFailingCheckAndElseSetsTheCallerAsTheirModule(
        address caller,
        uint256 isAssetModuleWord,
        uint96 assetType,
        address hooks,
        bool added,
        address module,
        bytes32 otherSlot,
        bytes32 otherWord
    ) public {
        // Given: Any caller, and hooks that are added or not.
        vm.assume(otherSlot != inRegistrySlot(hooks) && otherSlot != hooksToAssetModuleSlot(hooks));
        vm.assume(otherSlot != isAssetModuleSlot(caller));
        vm.store(address(hooksRegistry), otherSlot, otherWord);
        vm.store(address(hooksRegistry), isAssetModuleSlot(caller), bytes32(isAssetModuleWord));
        vm.store(address(hooksRegistry), inRegistrySlot(hooks), toWord(added));
        vm.store(address(hooksRegistry), hooksToAssetModuleSlot(hooks), toWord(module));

        // When: The caller adds the hooks.
        vm.recordLogs();
        vm.prank(caller);
        (bool success, bytes memory result) =
            address(hooksRegistry).call(abi.encodeCall(UniswapV4HooksRegistry.addHooks, (assetType, hooks)));

        // Then: It reverts at its first failing check. Hooks without a remove flag are never added.
        bool isAssetModule = isAssetModuleWord % 2 ** 8 != 0;
        bool inRegistry = added || uint256(uint160(hooks)) >> 8 & 3 == 0;
        assertEq(success, isAssetModule && assetType == 2 && !inRegistry);
        if (!isAssetModule) {
            assertEq(keccak256(result), keccak256(abi.encodeWithSelector(RegistryErrors.OnlyAssetModule.selector)));
        } else if (assetType != 2) {
            assertEq(result, abi.encodeWithSelector(RegistryErrors.InvalidAssetType.selector));
        } else if (inRegistry) {
            assertEq(result, abi.encodeWithSelector(RegistryErrors.AssetAlreadyInRegistry.selector));
        }

        // And: Else the hooks are added with the caller as their module. Nothing else is written.
        assertEq(uint256(vm.load(address(hooksRegistry), inRegistrySlot(hooks))) % 2 ** 8, added || success ? 1 : 0);
        assertEq(hooksRegistry.hooksToAssetModule(hooks), success ? caller : module);
        assertEq(vm.load(address(hooksRegistry), otherSlot), otherWord);
        Vm.Log[] memory logs = vm.getRecordedLogs();
        assertEq(logs.length, success ? 1 : 0);
        if (!success) return;
        assertEq(logs[0].topics[0], UniswapV4HooksRegistry.HooksAdded.selector);
        assertEq(logs[0].topics[1], toWord(hooks));
        assertEq(logs[0].topics[2], toWord(caller));
    }

    function prove_inRegistry_IsTrueWithoutARemoveFlagAndElseTheFlagOfTheHooks(address hooks, uint256 inRegistryWord)
        public
    {
        // Given: Any word of the hooks.
        vm.store(address(hooksRegistry), inRegistrySlot(hooks), bytes32(inRegistryWord));

        // When: Asking if they are in the registry.
        bool inRegistry = hooksRegistry.inRegistry(hooks);

        // Then: They are without BEFORE_REMOVE_LIQUIDITY and AFTER_REMOVE_LIQUIDITY, and else when they are added.
        assertEq(inRegistry, uint256(uint160(hooks)) >> 8 & 3 == 0 || inRegistryWord % 2 ** 8 != 0);
    }

    function prove_getAssetModule_IsTheDefaultModuleWithoutARemoveFlagAndElseTheModuleOfTheHooks(Position memory position)
        public
    {
        // Given: Any answer of the position manager, and an asset module or none for the hooks.
        setPosition(position);

        // When: Getting the module of the position.
        (bool success, bytes memory result) =
            address(hooksRegistry).staticcall(abi.encodeCall(UniswapV4HooksRegistry.getAssetModule, (position.assetId)));

        // Then: It reverts only with the position manager.
        assertEq(success, !position.reverts);
        if (!success) {
            assertEq(keccak256(result), keccak256(abi.encode(position.reason)));
            return;
        }

        // And: Else it is chosen by the tick spacing and the two remove flags of the hooks.
        address module = abi.decode(result, (address));
        uint256 flags = uint256(uint160(position.hooks));
        if (position.tickSpacing == 0) assertEq(module, address(0));
        else if (flags & 2 ** 9 == 0 && flags & 2 ** 8 == 0) assertEq(module, defaultUniswapV4AM);
        else assertEq(module, position.added ? hooksAssetModule : address(0));
    }

    function prove_isAllowed_AsksTheRegistryForAModuleAndElseTheModuleOfThePosition(
        Position memory position,
        address caller,
        bool isAssetModule,
        address asset,
        bool registryAllows,
        bool moduleAllows
    ) public {
        // Given: Any caller, any position, and any answers of the registry and of the module.
        setPosition(position);
        vm.store(address(hooksRegistry), isAssetModuleSlot(caller), toWord(isAssetModule));
        bytes memory call_ = abi.encodeCall(IAssetModule.isAllowed, (asset, position.assetId));
        vm.mockCall(registry, call_, abi.encode(registryAllows));
        vm.mockCall(defaultUniswapV4AM, call_, abi.encode(moduleAllows));
        vm.mockCall(hooksAssetModule, call_, abi.encode(moduleAllows));

        // When: The caller asks if the asset is allowed.
        vm.prank(caller);
        (bool success, bytes memory result) = address(hooksRegistry).staticcall(call_);

        // Then: It reverts only with the position manager, which a module does not reach.
        assertEq(success, isAssetModule || !position.reverts);
        if (!success) {
            assertEq(keccak256(result), keccak256(abi.encode(position.reason)));
            return;
        }

        // And: Else it is the answer of the registry or of the module, and false without a module.
        assertEq(
            abi.decode(result, (bool)),
            isAssetModule ? registryAllows : getModule(position) != address(0) && moduleAllows
        );
    }

    function prove_getValue_getRiskFactors_ReturnTheAnswerOfTheModule(
        Position memory position,
        Input memory input,
        AnswersMock.Answer memory answer,
        bool isValue
    ) public {
        // Given: Any position, and any answer of its module.
        setPosition(position);
        AnswersMock answeringModule = new AnswersMock();
        vm.etch(defaultUniswapV4AM, address(answeringModule).code);
        vm.etch(hooksAssetModule, address(answeringModule).code);
        bytes memory call_ = isValue
            ? abi.encodeCall(IAssetModule.getValue, (input.creditor, input.asset, position.assetId, input.amount))
            : abi.encodeCall(IAssetModule.getRiskFactors, (input.creditor, input.asset, position.assetId));
        if (!isValue) (answer.word0, answer.word1) = (uint16(answer.word0), uint16(answer.word1));
        address module = getModule(position);
        if (module != address(0)) AnswersMock(module).setAnswer(call_, answer);

        // When: Getting the value or the risk factors.
        (bool success, bytes memory result) = address(hooksRegistry).staticcall(call_);

        // Then: It reverts with the position manager, without a module and with the module.
        assertEq(success, !position.reverts && module != address(0) && !answer.reverts);
        if (position.reverts) {
            assertEq(keccak256(result), keccak256(abi.encode(position.reason)));
        } else if (module == address(0)) {
            assertEq(result, bytes(""));
        }
        // And: Else it returns the answer of the module.
        else if (!success || isValue) {
            assertEq(keccak256(result), keccak256(abi.encode(answer.word0, answer.word1, answer.word2)));
        } else {
            assertEq(keccak256(result), keccak256(abi.encode(answer.word0, answer.word1)));
        }
    }

    function prove_processDirectDeposit_ForwardsTheCallOfTheRegistryToTheModule(
        Position memory position,
        Input memory input,
        CallsMock.Answer memory answer
    ) public {
        // Given: Any position, and any answer of its module.
        // When: The caller processes a direct deposit.
        // Then: Only the registry passes, and the module gets the same call and gives the result.
        assertForwardsToTheModule(
            position,
            input.caller,
            answer,
            abi.encodeCall(
                IAssetModule.processDirectDeposit, (input.creditor, input.asset, position.assetId, input.amount)
            )
        );
    }

    function prove_processIndirectDeposit_ForwardsTheCallOfTheRegistryToTheModule(
        Position memory position,
        Input memory input,
        CallsMock.Answer memory answer
    ) public {
        // Given: Any position, and any answer of its module.
        // When: The caller processes an indirect deposit.
        // Then: Only the registry passes, and the module gets the same call and gives the result.
        assertForwardsToTheModule(
            position,
            input.caller,
            answer,
            abi.encodeCall(
                IAssetModule.processIndirectDeposit,
                (input.creditor, input.asset, position.assetId, input.amount, input.delta)
            )
        );
    }

    function prove_processDirectWithdrawal_ForwardsTheCallOfTheRegistryToTheModule(
        Position memory position,
        Input memory input,
        CallsMock.Answer memory answer
    ) public {
        // Given: Any position, and any answer of its module.
        // When: The caller processes a direct withdrawal.
        // Then: Only the registry passes, and the module gets the same call and gives the result.
        assertForwardsToTheModule(
            position,
            input.caller,
            answer,
            abi.encodeCall(
                IAssetModule.processDirectWithdrawal, (input.creditor, input.asset, position.assetId, input.amount)
            )
        );
    }

    function prove_processIndirectWithdrawal_ForwardsTheCallOfTheRegistryToTheModule(
        Position memory position,
        Input memory input,
        CallsMock.Answer memory answer
    ) public {
        // Given: Any position, and any answer of its module.
        // When: The caller processes an indirect withdrawal.
        // Then: Only the registry passes, and the module gets the same call and gives the result.
        assertForwardsToTheModule(
            position,
            input.caller,
            answer,
            abi.encodeCall(
                IAssetModule.processIndirectWithdrawal,
                (input.creditor, input.asset, position.assetId, input.amount, input.delta)
            )
        );
    }

    function prove_getUsdValueExposureToUnderlyingAssetAfterDeposit_ForwardsTheCallOfAModuleToTheRegistry(
        Input memory input,
        uint256 assetId,
        uint256 isAssetModuleWord,
        CallsMock.Answer memory answer
    ) public {
        // Given: Any caller, and any answer of the registry.
        // When: The caller asks for the USD exposure after a deposit.
        // Then: Only an asset module passes, and the registry gets the same call and gives the result.
        assertForwardsToTheRegistry(
            input.caller,
            isAssetModuleWord,
            answer,
            abi.encodeCall(
                IRegistry.getUsdValueExposureToUnderlyingAssetAfterDeposit,
                (input.creditor, input.asset, assetId, input.amount, input.delta)
            ),
            2
        );
    }

    function prove_getUsdValueExposureToUnderlyingAssetAfterWithdrawal_ForwardsTheCallOfAModuleToTheRegistry(
        Input memory input,
        uint256 assetId,
        uint256 isAssetModuleWord,
        CallsMock.Answer memory answer
    ) public {
        // Given: Any caller, and any answer of the registry.
        // When: The caller asks for the USD exposure after a withdrawal.
        // Then: Only an asset module passes, and the registry gets the same call and gives the result.
        assertForwardsToTheRegistry(
            input.caller,
            isAssetModuleWord,
            answer,
            abi.encodeCall(
                IRegistry.getUsdValueExposureToUnderlyingAssetAfterWithdrawal,
                (input.creditor, input.asset, assetId, input.amount, input.delta)
            ),
            1
        );
    }

    function prove_setRiskParametersOfDerivedAM_OnlyTheRiskManagerSetsThemInTheModule(
        address caller,
        address riskManager,
        uint112 maxUsdExposureProtocol,
        uint16 riskFactor,
        CallsMock.Answer memory answer
    ) public {
        // Given: Any risk manager of the creditor, and any answer of the module.
        vm.mockCall(CREDITOR, abi.encodeCall(ICreditor.riskManager, ()), abi.encode(riskManager));
        calls.addAnswer(answer);

        // When: The caller sets the risk parameters.
        vm.prank(caller);
        (bool success, bytes memory result) = address(hooksRegistry)
            .call(
                abi.encodeCall(
                    UniswapV4HooksRegistry.setRiskParametersOfDerivedAM,
                    (CREDITOR, hooksAssetModule, maxUsdExposureProtocol, riskFactor)
                )
            );

        // Then: It reverts unless the risk manager calls, and with the reason of the module.
        assertEq(success, caller == riskManager && !answer.reverts);
        if (caller != riskManager) {
            assertEq(result, abi.encodeWithSelector(RegistryErrors.Unauthorized.selector));
        } else if (answer.reverts) {
            assertEq(keccak256(result), keccak256(abi.encode(answer.word0, answer.word1)));
        }

        // And: Else the module gets them.
        assertEq(calls.callsLength(), success ? 1 : 0);
        if (!success) return;
        (bytes32 dataHash, address callee) = calls.calls(0);
        assertEq(
            dataHash,
            keccak256(abi.encodeCall(IDerivedAM.setRiskParameters, (CREDITOR, maxUsdExposureProtocol, riskFactor)))
        );
        assertEq(callee, hooksAssetModule);
    }

    function prove_getValuesInUsdRecursive_ReturnsTheAnswerOfTheRegistry(
        address creditor,
        uint256 lengthWord,
        address[2] memory assets,
        uint256[2] memory assetIds,
        uint256[2] memory amounts,
        AssetValueAndRiskFactors[2] memory values
    ) public {
        // Given: Up to two assets, and any answer of the registry.
        vm.assume(lengthWord <= 2);
        uint256 length;
        while (length < lengthWord) ++length;
        address[] memory assets_ = new address[](length);
        uint256[] memory assetIds_ = new uint256[](length);
        uint256[] memory amounts_ = new uint256[](length);
        AssetValueAndRiskFactors[] memory values_ = new AssetValueAndRiskFactors[](length);
        for (uint256 i; i < length; ++i) {
            (assets_[i], assetIds_[i], amounts_[i], values_[i]) = (assets[i], assetIds[i], amounts[i], values[i]);
        }
        bytes memory data = abi.encodeCall(IRegistry.getValuesInUsdRecursive, (creditor, assets_, assetIds_, amounts_));
        vm.mockCall(registry, data, abi.encode(values_));

        // When: Calling the hooks registry.
        (bool success, bytes memory result) = address(hooksRegistry).staticcall(data);

        // Then: The registry gets the same call and gives the result.
        assertTrue(success);
        assertEq(keccak256(result), keccak256(abi.encode(values_)));
    }

    function prove_getRiskFactors_ReturnsTheAnswerOfTheRegistry(
        address creditor,
        uint256 lengthWord,
        address[2] memory assets,
        uint256[2] memory assetIds,
        uint16[2] memory collateralFactors,
        uint16[2] memory liquidationFactors
    ) public {
        // Given: Up to two assets, and any answer of the registry.
        vm.assume(lengthWord <= 2);
        uint256 length;
        while (length < lengthWord) ++length;
        address[] memory assets_ = new address[](length);
        uint256[] memory assetIds_ = new uint256[](length);
        uint16[] memory collateralFactors_ = new uint16[](length);
        uint16[] memory liquidationFactors_ = new uint16[](length);
        for (uint256 i; i < length; ++i) {
            (assets_[i], assetIds_[i]) = (assets[i], assetIds[i]);
            (collateralFactors_[i], liquidationFactors_[i]) = (collateralFactors[i], liquidationFactors[i]);
        }
        bytes memory data = abi.encodeCall(IRegistry.getRiskFactors, (creditor, assets_, assetIds_));
        vm.mockCall(registry, data, abi.encode(collateralFactors_, liquidationFactors_));

        // When: Calling the hooks registry.
        (bool success, bytes memory result) = address(hooksRegistry).staticcall(data);

        // Then: The registry gets the same call and gives the result.
        assertTrue(success);
        assertEq(keccak256(result), keccak256(abi.encode(collateralFactors_, liquidationFactors_)));
    }
}
