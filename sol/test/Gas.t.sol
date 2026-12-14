// SPDX-License-Identifier: MIT OR Apache-2.0
pragma solidity ^0.8.25;

import {Test, console2} from "forge-std/Test.sol";
import {Harness} from "./Harness.sol";

/// Recovers the fixtures ref/gen.py signs (ref/hsa.py, the same model the circuits are checked against) and prints the
/// execution gas of each verification as `GAS <row> <gas>`.
contract GasTest is Test {
    Harness h;
    string js;

    function setUp() public {
        h = new Harness();
        js = vm.readFile("fixtures/wots.json");
    }

    function b(string memory k) internal view returns (bytes32) {
        return vm.parseJsonBytes32(js, k);
    }

    function bs(string memory k) internal view returns (bytes32[] memory) {
        return vm.parseJsonBytes32Array(js, k);
    }

    function us(string memory k) internal view returns (uint256[] memory out) {
        bytes32[] memory a = bs(k);
        out = new uint256[](a.length);
        for (uint256 i; i < a.length; ++i) out[i] = uint256(a[i]);
    }

    function test_wotsKeccak_matches_reference() public view {
        (bytes32 pk, uint256 used) = h.wotsKeccak(b(".k.seed"), uint256(b(".k.key")), b(".k.digest"), bs(".k.sig"));
        assertEq(pk, b(".k.pk"));
        console2.log("GAS wots_keccak", used);
    }

    function test_wotsPoseidon2_matches_reference() public view {
        (uint256 pk, uint256 used) =
            h.wotsPoseidon2(uint256(b(".p.seed")), uint256(b(".p.key")), uint256(b(".p.msg")), us(".p.sig"));
        assertEq(pk, uint256(b(".p.pk")));
        console2.log("GAS wots_poseidon2", used);
    }

    function test_xmssKeccak_matches_reference() public view {
        for (uint256 i; i < 2; ++i) {
            string memory k = i == 0 ? ".k10" : ".k20";
            (bytes32 root, uint256 used) = h.xmssKeccak(
                b(".k.seed"), uint256(b(string.concat(k, ".index"))), b(".k.digest"), bs(string.concat(k, ".sig")),
                bs(string.concat(k, ".path"))
            );
            assertEq(root, b(string.concat(k, ".root")));
            console2.log(string.concat("GAS xmss_keccak_h", i == 0 ? "10" : "20"), used);
        }
    }

    function test_xmssPoseidon2_matches_reference() public view {
        for (uint256 i; i < 2; ++i) {
            string memory k = i == 0 ? ".p10" : ".p20";
            (uint256 root, uint256 used) = h.xmssPoseidon2(
                uint256(b(".p.seed")), uint256(b(string.concat(k, ".index"))), uint256(b(".p.msg")),
                us(string.concat(k, ".sig")), us(string.concat(k, ".path"))
            );
            assertEq(root, uint256(b(string.concat(k, ".root"))));
            console2.log(string.concat("GAS xmss_poseidon2_h", i == 0 ? "10" : "20"), used);
        }
    }

    function test_wotsKeccak_rejects_flipped_digest() public view {
        bytes32 d = b(".k.digest") ^ bytes32(uint256(1));
        (bytes32 pk,) = h.wotsKeccak(b(".k.seed"), uint256(b(".k.key")), d, bs(".k.sig"));
        assertTrue(pk != b(".k.pk"));
    }

    function test_wotsPoseidon2_rejects_flipped_msg() public view {
        (uint256 pk,) =
            h.wotsPoseidon2(uint256(b(".p.seed")), uint256(b(".p.key")), uint256(b(".p.msg")) ^ 1, us(".p.sig"));
        assertTrue(pk != uint256(b(".p.pk")));
    }
}
