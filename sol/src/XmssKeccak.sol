// SPDX-License-Identifier: MIT OR Apache-2.0
pragma solidity ^0.8.25;

/// @title XmssKeccak
/// @notice XMSS root over keccak256(left || right) nodes, the fold Howl's wotsKeyRoot uses for its one-time keys.
library XmssKeccak {
    function root(bytes32 leaf, uint256 index, bytes32[] calldata path) internal pure returns (bytes32 cur) {
        cur = leaf;
        for (uint256 i; i < path.length; ++i) {
            cur = (index >> i) & 1 == 1
                ? keccak256(abi.encodePacked(path[i], cur))
                : keccak256(abi.encodePacked(cur, path[i]));
        }
    }
}
