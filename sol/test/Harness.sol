// SPDX-License-Identifier: MIT OR Apache-2.0
pragma solidity ^0.8.25;

import {WotsKeccak} from "../src/WotsKeccak.sol";
import {WotsPoseidon2} from "../src/WotsPoseidon2.sol";
import {XmssKeccak} from "../src/XmssKeccak.sol";

/// Exposes each library call and the execution gas spent inside it (gasleft before and after, so calldata, call and
/// ABI decoding costs are left out).
contract Harness {
    function wotsKeccak(bytes32 seed, uint256 key, bytes32 digest, bytes32[] calldata sig)
        external view returns (bytes32 pk, uint256 used)
    {
        uint256 g = gasleft();
        pk = WotsKeccak.publicKey(seed, key, digest, sig);
        used = g - gasleft();
    }

    function wotsPoseidon2(uint256 seed, uint256 key, uint256 msg_, uint256[] calldata sig)
        external view returns (uint256 pk, uint256 used)
    {
        uint256 g = gasleft();
        pk = WotsPoseidon2.publicKey(seed, key, msg_, sig);
        used = g - gasleft();
    }

    function xmssKeccak(bytes32 seed, uint256 index, bytes32 digest, bytes32[] calldata sig, bytes32[] calldata path)
        external view returns (bytes32 root, uint256 used)
    {
        uint256 g = gasleft();
        root = XmssKeccak.root(WotsKeccak.publicKey(seed, index, digest, sig), index, path);
        used = g - gasleft();
    }

    function xmssPoseidon2(uint256 seed, uint256 index, uint256 msg_, uint256[] calldata sig, uint256[] calldata path)
        external view returns (uint256 root, uint256 used)
    {
        uint256 g = gasleft();
        root = WotsPoseidon2.root(WotsPoseidon2.publicKey(seed, index, msg_, sig), index, path);
        used = g - gasleft();
    }
}
