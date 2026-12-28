/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity =0.7.6;
pragma experimental ABIEncoderV2;

// forge-lint: disable-start(unused-import)
import { CLFactory } from "../lib/slipstream/contracts/core/CLFactory.sol";
import { CLPoolExtension } from "./utils/fixtures/slipstream/extensions/CLPoolExtension.sol";
import { CLGauge } from "../lib/slipstream/contracts/gauge/CLGauge.sol";
import { CLGaugeFactory } from "../lib/slipstream/contracts/gauge/CLGaugeFactory.sol";
import { CLQuoterV2Extension } from "./utils/extensions/CLQuoterV2Extension.sol";
import { CLFactory as Metadex03CLFactory } from "../lib/metadex-slipstream/contracts/core/CLFactory.sol";
import { CLGauge as Metadex03CLGauge } from "../lib/metadex-slipstream/contracts/gauge/CLGauge.sol";
import {
    CLGaugeFactory as Metadex03CLGaugeFactory
} from "../lib/metadex-slipstream/contracts/gauge/CLGaugeFactory.sol";
import { Metadex03CLFactoryExtension } from "./utils/fixtures/metadex03/extensions/Metadex03CLFactoryExtension.sol";
import {
    Metadex03CLGaugeFactoryExtension
} from "./utils/fixtures/metadex03/extensions/Metadex03CLGaugeFactoryExtension.sol";
import { Metadex03CLPoolExtension } from "./utils/fixtures/metadex03/extensions/Metadex03CLPoolExtension.sol";
import { Metadex03CLQuoterV2Extension } from "./utils/extensions/Metadex03CLQuoterV2Extension.sol";
import {
    Metadex03CLSwapRouterExtension
} from "./utils/fixtures/metadex03/extensions/Metadex03CLSwapRouterExtension.sol";
import {
    Metadex03NonfungiblePositionManagerExtension
} from "./utils/fixtures/metadex03/extensions/Metadex03NonfungiblePositionManagerExtension.sol";
import { MockSwapHook } from "./utils/mocks/Metadex03/MockSwapHook.sol";
import {
    NonfungiblePositionManager as Metadex03NonfungiblePositionManager
} from "../lib/metadex-slipstream/contracts/periphery/NonfungiblePositionManager.sol";
import { SwapRouter as Metadex03SwapRouter } from "../lib/metadex-slipstream/contracts/periphery/SwapRouter.sol";
import { NonfungiblePositionManager } from "../lib/slipstream/contracts/periphery/NonfungiblePositionManager.sol";
import {
    NonfungiblePositionManagerExtension
} from "./utils/fixtures/uniswap-v3/extensions/NonfungiblePositionManagerExtension.sol";
import { QuoterV2Extension } from "./utils/extensions/QuoterV2Extension.sol";
import { SlipstreamCLFactoryExtension } from "./utils/fixtures/slipstream/extensions/SlipstreamCLFactoryExtension.sol";
import { SlipstreamCLGaugeExtension } from "./utils/fixtures/slipstream/extensions/SlipstreamCLGaugeExtension.sol";
import {
    SlipstreamCLGaugeFactoryExtension
} from "./utils/fixtures/slipstream/extensions/SlipstreamCLGaugeFactoryExtension.sol";
import {
    SlipstreamCLSwapRouterExtension
} from "./utils/fixtures/slipstream/extensions/SlipstreamCLSwapRouterExtension.sol";
import {
    SlipstreamNonfungiblePositionManagerExtension
} from "./utils/fixtures/slipstream/extensions/SlipstreamNonfungiblePositionManagerExtension.sol";
import { Test } from "../lib/forge-std-v1.13/src/Test.sol";
import { UniswapV3FactoryExtension } from "./utils/fixtures/uniswap-v3/extensions/UniswapV3FactoryExtension.sol";
import { UniswapV3PoolExtension } from "./utils/fixtures/uniswap-v3/extensions/UniswapV3PoolExtension.sol";
// forge-lint: disable-end(unused-import)

contract CompilePragma7Dot6 is Test {
    function test() public { }
}
