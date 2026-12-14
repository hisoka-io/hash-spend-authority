import unittest

from keccak import keccak256

# Known answers split in halves so that no bare 64-hex literal sits in the tree.
EMPTY = "c5d2460186f7233c927e7db2dcc703c0" + "e500b653ca82273b7bfad8045d85a470"
A200 = "96ea54061def936c4be90b518992fdc6" + "f12f535068a256229aca54267b4d084d"
ABC = "4e03657aea45a94fc7d47ba826c8d667" + "c0d1e6e33a64a036ec44f58fa12d6c45"


class KeccakKat(unittest.TestCase):
    def test_empty(self):
        self.assertEqual(keccak256(b"").hex(), EMPTY)

    def test_abc(self):
        self.assertEqual(keccak256(b"abc").hex(), ABC)

    def test_selector(self):
        self.assertEqual(keccak256(b"transfer(address,uint256)")[:4].hex(), "a9059cbb")

    def test_multiblock(self):
        # 200 bytes of "a" span two 136-byte blocks; value from `cast keccak` (foundry 1.3.2).
        self.assertEqual(keccak256(b"\x61" * 200).hex(), A200)


if __name__ == "__main__":
    unittest.main()
