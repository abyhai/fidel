import struct
import unittest
from tool.audit_native_artifacts import elf_alignments


def fixture(bits=64, alignment=16384, endian="<"):
    data = bytearray(256)
    data[:6] = b"\x7fELF" + bytes([2 if bits == 64 else 1, 1 if endian == "<" else 2])
    struct.pack_into(endian + ("Q" if bits == 64 else "I"), data, 32 if bits == 64 else 28, 64)
    struct.pack_into(endian + "HH", data, 54 if bits == 64 else 42, 56 if bits == 64 else 32, 1)
    struct.pack_into(endian + "I", data, 64, 1)
    struct.pack_into(endian + ("Q" if bits == 64 else "I"), data, 64 + (48 if bits == 64 else 28), alignment)
    return data


class ElfAuditTest(unittest.TestCase):
    def test_alignment_and_byte_order(self):
        for endian in ["<", ">"]:
            self.assertTrue(elf_alignments(fixture(endian=endian))["loadSegmentsAligned16KiB"])
            self.assertFalse(elf_alignments(fixture(alignment=4096, endian=endian))["loadSegmentsAligned16KiB"])

    def test_32bit_is_explicitly_outside_64bit_claim(self):
        self.assertIsNone(elf_alignments(fixture(bits=32, alignment=4096))["loadSegmentsAligned16KiB"])

    def test_malformed_or_truncated_headers_fail(self):
        for data in [b"not ELF", fixture()[:80], bytes(256)]:
            with self.assertRaises(ValueError):
                elf_alignments(data)


if __name__ == "__main__":
    unittest.main()
