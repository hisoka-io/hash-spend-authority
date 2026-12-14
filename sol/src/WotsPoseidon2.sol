// SPDX-License-Identifier: MIT OR Apache-2.0
pragma solidity ^0.8.25;

import {LibPoseidon2Yul} from "./LibPoseidon2Yul.sol";

/**
 * @title WotsPoseidon2
 * @notice WOTS+ (w = 16, len 67) public-key recovery with Poseidon2 over the BN254 scalar field as the tweakable hash:
 *         the chain, digit and checksum layout of WotsKeccak with one field element per word.
 *         F(seed, adrs, x) = sponge(TAG_CHAIN, [seed, adrs, x]); T_len = sponge(TAG_PK, [seed, PK_ADRS + key * 2^40,
 *         tops]). `sponge` is a Poseidon2 (t = 4, rate 3) sponge with IV = len * 2^64 + tag, as circuits/hsa uses.
 */
library WotsPoseidon2 {
    uint256 internal constant LEN = 67;
    uint256 internal constant PK_ADRS = 0x0100000000;
    uint256 internal constant TAG_CHAIN = 0x6873612d63686e21;
    uint256 internal constant TAG_PK = 0x6873612d776f7473;
    uint256 internal constant TAG_NODE = 0x6873612d6e6f6465;
    uint256 internal constant TWO_POW_64 = 1 << 64;

    function sponge3(uint256 tag, uint256 a, uint256 b, uint256 c) internal pure returns (uint256 h) {
        (h, , , ) = LibPoseidon2Yul.permutation(a, b, c, 3 * TWO_POW_64 + tag);
    }

    function chainTop(uint256 seed, uint256 key, uint256 i, uint256 d, uint256 x) private pure returns (uint256) {
        for (uint256 j = d; j < 15; ++j) x = sponge3(TAG_CHAIN, seed, (key << 16) | (i << 8) | j, x);
        return x;
    }

    /// @notice The public key `sig` over field element `msg` recovers.
    function publicKey(uint256 seed, uint256 key, uint256 msg, uint256[] calldata sig) internal pure returns (uint256) {
        require(sig.length == LEN, "wots: 67 words");
        // T_len sponge state; inputs [seed, PK_ADRS + key * 2^40, tops[0..66]] absorbed at rate 3.
        uint256[4] memory s = [seed, PK_ADRS + (key << 40), 0, 69 * TWO_POW_64 + TAG_PK];
        uint256 csum;
        for (uint256 i; i < LEN; ++i) {
            uint256 d;
            if (i < 64) {
                d = (msg >> (252 - 4 * i)) & 0xf;
                csum += 15 - d;
            } else {
                d = ((csum << 4) >> (12 - 4 * (i - 64))) & 0xf;
            }
            uint256 slot = (i + 2) % 3;
            s[slot] = addmod(s[slot], chainTop(seed, key, i, d, sig[i]), LibPoseidon2Yul.PRIME);
            if (slot == 2) (s[0], s[1], s[2], s[3]) = LibPoseidon2Yul.permutation(s[0], s[1], s[2], s[3]);
        }
        return s[0];
    }

    /// @notice XMSS root over Poseidon2 nodes sponge(TAG_NODE, [left, right, level]).
    function root(uint256 leaf, uint256 index, uint256[] calldata path) internal pure returns (uint256 cur) {
        cur = leaf;
        for (uint256 i; i < path.length; ++i) {
            cur = (index >> i) & 1 == 1 ? sponge3(TAG_NODE, path[i], cur, i) : sponge3(TAG_NODE, cur, path[i], i);
        }
    }
}
