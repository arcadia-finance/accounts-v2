/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: MIT
 */
pragma solidity ^0.8.0;

import { ActionData } from "../../../src/interfaces/IActionBase.sol";

library Holdings {
    function create(uint256 length) internal pure returns (ActionData memory data) {
        data = ActionData({
            assets: new address[](length),
            assetIds: new uint256[](length),
            assetAmounts: new uint256[](length),
            assetTypes: new uint256[](length)
        });
    }

    function set(ActionData memory data, uint256 index, address asset, uint256 id, uint256 amount) internal pure {
        data.assets[index] = asset;
        data.assetIds[index] = id;
        data.assetAmounts[index] = amount;
    }

    function amountOf(ActionData memory held, address asset, uint256 id) internal pure returns (uint256 amount) {
        for (uint256 i; i < held.assets.length; ++i) {
            if (held.assets[i] == asset && held.assetIds[i] == id) amount += held.assetAmounts[i];
        }
    }

    function take(ActionData memory held, address asset, uint256 id, uint256 amount)
        internal
        pure
        returns (bool success)
    {
        for (uint256 i; i < held.assets.length; ++i) {
            if (held.assets[i] != asset || held.assetIds[i] != id || held.assetAmounts[i] < amount) continue;
            held.assetAmounts[i] -= amount;
            return true;
        }
    }

    function join(ActionData memory held, ActionData memory data) internal pure returns (ActionData memory joined) {
        ActionData memory merged = create(held.assets.length + data.assets.length);
        uint256 length;
        for (uint256 i; i < merged.assets.length; ++i) {
            bool isHeld = i < held.assets.length;
            uint256 index = isHeld ? i : i - held.assets.length;
            ActionData memory source = isHeld ? held : data;
            if (source.assetAmounts[index] == 0) continue;

            uint256 j;
            while (
                j < length && (merged.assets[j] != source.assets[index] || merged.assetIds[j] != source.assetIds[index])
            ) ++j;
            if (j == length) ++length;
            set(
                merged,
                j,
                source.assets[index],
                source.assetIds[index],
                merged.assetAmounts[j] + source.assetAmounts[index]
            );
        }

        joined = create(length);
        for (uint256 i; i < length; ++i) {
            set(joined, i, merged.assets[i], merged.assetIds[i], merged.assetAmounts[i]);
        }
    }

    function compact(ActionData memory held) internal pure returns (ActionData memory compacted) {
        compacted = join(held, create(0));
    }
}
