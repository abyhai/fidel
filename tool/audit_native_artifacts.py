"""Read-only development-artifact inventory; does not certify release/privacy.

Reads APK ELF headers and an iOS simulator tar without extracting or executing
untrusted files. No learner data, signing credentials or app runtime is opened.
"""
import argparse
import hashlib
import json
import plistlib
import struct
import tarfile
import zipfile
from pathlib import Path


def sha256(path):
    result = hashlib.sha256()
    with path.open("rb") as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b""):
            result.update(block)
    return result.hexdigest()


def elf_alignments(data):
    if len(data) < 64 or data[:4] != b"\x7fELF" or data[4] not in (1, 2) or data[5] not in (1, 2):
        raise ValueError("Invalid ELF header")
    bits = 64 if data[4] == 2 else 32
    endian = "<" if data[5] == 1 else ">"
    offset = struct.unpack_from(endian + ("Q" if bits == 64 else "I"), data, 32 if bits == 64 else 28)[0]
    size, count = struct.unpack_from(endian + "HH", data, 54 if bits == 64 else 42)
    if size < (56 if bits == 64 else 32) or not 0 < count <= 1024 or offset + size * count > len(data):
        raise ValueError("Truncated or invalid ELF program headers")
    alignments = []
    for index in range(count):
        start = offset + index * size
        if struct.unpack_from(endian + "I", data, start)[0] == 1:  # PT_LOAD
            alignments.append(struct.unpack_from(endian + ("Q" if bits == 64 else "I"), data, start + (48 if bits == 64 else 28))[0])
    if not alignments:
        raise ValueError("ELF has no loadable segments")
    return {"bits": bits, "loadAlignments": alignments,
            "loadSegmentsAligned16KiB": all(a >= 16384 and a % 16384 == 0 for a in alignments) if bits == 64 else None}


def android_inventory(path):
    libraries = []
    with zipfile.ZipFile(path) as archive:
        names = archive.namelist()
        if len(names) != len(set(names)):
            raise ValueError("Duplicate APK entries")
        for name in names:
            if name.startswith("lib/") and name.endswith(".so"):
                with archive.open(name) as stream:
                    header = stream.read(1024 * 1024)
                libraries.append({"path": name, **elf_alignments(header)})
    checked = [lib for lib in libraries if lib["bits"] == 64]
    return {"artifact": path.name, "sha256": sha256(path), "libraries": libraries,
            "allObserved64BitLoadSegmentsAligned16KiB": all(lib["loadSegmentsAligned16KiB"] for lib in checked) if checked else None,
            "manifestPermissions": "not decoded by this tool; inspect merged manifest/aapt separately",
            "limit": "Development APK ELF segment alignment only; no release AAB/ZIP alignment or physical-device validation"}


def ios_inventory(path):
    bundle = None
    privacy = []
    with tarfile.open(path, "r:gz") as archive:
        for member in archive:
            # Never extract paths or follow links. Only bounded plist bytes.
            if not member.isfile() or not (member.name.endswith("Runner.app/Info.plist") or member.name.endswith("PrivacyInfo.xcprivacy")):
                continue
            if member.size > 1024 * 1024:
                raise ValueError("Oversized metadata plist")
            stream = archive.extractfile(member)
            if stream is None:
                raise ValueError("Missing metadata bytes")
            data = plistlib.loads(stream.read(1024 * 1024 + 1))
            if member.name.endswith("Runner.app/Info.plist"):
                if bundle is not None:
                    raise ValueError("Duplicate Runner metadata")
                bundle = {key: data.get(key) for key in ["CFBundleIdentifier", "CFBundleShortVersionString", "CFBundleVersion", "DTXcode", "DTSDKName", "UIDeviceFamily", "NSAppTransportSecurity"]}
                bundle["usageDescriptions"] = {key: value for key, value in data.items() if key.startswith("NS") and key.endswith("UsageDescription")}
            else:
                privacy.append({"path": member.name,
                                "tracking": data.get("NSPrivacyTracking"),
                                "trackingDomains": data.get("NSPrivacyTrackingDomains", []),
                                "collectedDataTypes": data.get("NSPrivacyCollectedDataTypes", []),
                                "accessedApiTypes": data.get("NSPrivacyAccessedAPITypes", [])})
    if bundle is None:
        raise ValueError("Runner Info.plist was not found")
    return {"artifact": path.name, "sha256": sha256(path), "bundle": bundle,
            "privacyManifests": privacy,
            "limit": "Simulator metadata only; no signed device archive, runtime traffic or professional privacy approval"}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--android", type=Path)
    parser.add_argument("--ios", type=Path)
    args = parser.parse_args()
    if not args.android and not args.ios:
        parser.error("Provide --android=APK and/or --ios=SIMULATOR_TAR")
    print(json.dumps({"schemaVersion": "1", "android": android_inventory(args.android) if args.android else None,
                      "ios": ios_inventory(args.ios) if args.ios else None, "releaseApproved": False}, indent=2))


if __name__ == "__main__":
    main()
