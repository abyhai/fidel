import io
import plistlib
import struct
import tarfile
import unittest
import tempfile
import zipfile
from pathlib import Path
from tool.audit_native_artifacts import android_inventory, elf_alignments, ios_inventory


def fixture(bits=64, alignment=16384, endian="<"):
    data = bytearray(256)
    data[:6] = b"\x7fELF" + bytes([2 if bits == 64 else 1, 1 if endian == "<" else 2])
    struct.pack_into(endian + ("Q" if bits == 64 else "I"), data, 32 if bits == 64 else 28, 64)
    struct.pack_into(endian + "HH", data, 54 if bits == 64 else 42, 56 if bits == 64 else 32, 1)
    struct.pack_into(endian + "I", data, 64, 1)
    struct.pack_into(endian + ("Q" if bits == 64 else "I"), data, 64 + (48 if bits == 64 else 28), alignment)
    return data


class ElfAuditTest(unittest.TestCase):
    def test_bundle_inspects_all_modules_and_reports_signature_entries(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / 'sample.aab'
            with zipfile.ZipFile(path, 'w') as archive:
                archive.writestr('BundleConfig.pb', b'fixture')
                archive.writestr('base/manifest/AndroidManifest.xml', b'fixture')
                archive.writestr('base/lib/arm64-v8a/libapp.so', fixture())
                archive.writestr('feature/lib/x86_64/libother.so', fixture(alignment=4096))
                archive.writestr('META-INF/FIXTURE.RSA', b'not a real signature')
            report = android_inventory(path, bundle=True)
            self.assertEqual(len(report['libraries']), 2)
            self.assertFalse(report['allObserved64BitLoadSegmentsAligned16KiB'])
            self.assertEqual(report['jarSignatureEntries'], ['META-INF/FIXTURE.RSA'])
            with self.assertRaisesRegex(ValueError, 'Missing Android archive metadata'):
                android_inventory(path)

    def test_empty_native_inventory_cannot_report_success(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / 'empty.apk'
            with zipfile.ZipFile(path, 'w') as archive:
                archive.writestr('AndroidManifest.xml', b'fixture')
            with self.assertRaisesRegex(ValueError, 'No native libraries'):
                android_inventory(path)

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


class IosAuditTest(unittest.TestCase):
    def test_device_metadata_includes_minimum_and_privacy_inventory(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / 'device.tar.gz'
            with tarfile.open(path, 'w:gz') as archive:
                for name, data in [
                    ('Runner.app/Info.plist', {'CFBundleIdentifier': 'com.fidelkids.app',
                                              'MinimumOSVersion': '13.0', 'UIDeviceFamily': [1, 2]}),
                    ('Runner.app/Frameworks/Example.framework/PrivacyInfo.xcprivacy',
                     {'NSPrivacyTracking': False, 'NSPrivacyAccessedAPITypes': []}),
                ]:
                    content = plistlib.dumps(data)
                    member = tarfile.TarInfo(name)
                    member.size = len(content)
                    archive.addfile(member, io.BytesIO(content))
            report = ios_inventory(path, device=True)
            self.assertEqual(report['bundle']['MinimumOSVersion'], '13.0')
            self.assertEqual(report['bundle']['UIDeviceFamily'], [1, 2])
            self.assertEqual(len(report['privacyManifests']), 1)
            self.assertFalse(report['privacyManifests'][0]['tracking'])
            self.assertIn('Unsigned device-app', report['limit'])


if __name__ == "__main__":
    unittest.main()
