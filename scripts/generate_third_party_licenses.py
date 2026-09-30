#!/usr/bin/env python3
"""Generate SF POPOS/Resources/ThirdPartyLicenses.json from the resolved SwiftPM packages.

Reads Package.resolved for versions and the package checkouts in DerivedData for the
verbatim LICENSE text, so the in-app Software Licenses screen stays accurate.

Re-run after updating Swift packages:
    python3 scripts/generate_third_party_licenses.py [path/to/SourcePackages/checkouts]
"""

import glob
import json
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RESOLVED = os.path.join(
    ROOT, "SF POPOS.xcodeproj/project.xcworkspace/xcshareddata/swiftpm/Package.resolved"
)
OUTPUT = os.path.join(ROOT, "SF POPOS/Resources/ThirdPartyLicenses.json")

# identity -> (display name, direct dependency?)
NAMES = {
    "firebase-ios-sdk": "Firebase iOS SDK",
    "googlesignin-ios": "Google Sign-In for iOS",
    "appauth-ios": "AppAuth for iOS",
    "gtmappauth": "GTMAppAuth",
    "googleappmeasurement": "Google App Measurement",
    "google-ads-on-device-conversion-ios-sdk": "Google Ads On-Device Conversion SDK",
    "googledatatransport": "GoogleDataTransport",
    "googleutilities": "GoogleUtilities",
    "gtm-session-fetcher": "GTMSessionFetcher",
    "app-check": "App Check",
    "interop-ios-for-google-sdks": "Interop iOS for Google SDKs",
    "grpc-binary": "gRPC",
    "abseil-cpp-binary": "Abseil C++",
    "leveldb": "LevelDB",
    "nanopb": "nanopb",
    "promises": "Promises",
}


def find_checkouts():
    if len(sys.argv) > 1:
        return sys.argv[1]
    matches = glob.glob(
        os.path.expanduser(
            "~/Library/Developer/Xcode/DerivedData/SF_POPOS-*/SourcePackages/checkouts"
        )
    )
    if not matches:
        sys.exit("Could not find SourcePackages/checkouts; pass its path as an argument.")
    return max(matches, key=os.path.getmtime)


def license_name(text):
    if "Apache License" in text:
        return "Apache License 2.0"
    if "Redistribution and use in source and binary forms" in text:
        return "BSD 3-Clause License"
    if "provided 'as-is'" in text:
        return "zlib License"
    if "Permission is hereby granted" in text:
        return "MIT License"
    return "License"


def main():
    checkouts = find_checkouts()
    with open(RESOLVED) as f:
        pins = json.load(f)["pins"]

    entries = []
    for pin in pins:
        identity = pin["identity"]
        repo = re.sub(r"\.git$", "", pin["location"])
        folder = os.path.basename(repo)
        matches = [
            p
            for p in glob.glob(os.path.join(checkouts, folder, "*"))
            if re.match(r"(LICENSE|COPYING)", os.path.basename(p), re.I)
        ]
        if not matches:
            sys.exit(f"No license file found for {identity} in {checkouts}/{folder}")
        with open(matches[0], encoding="utf-8") as f:
            text = f.read().strip()
        entries.append(
            {
                "name": NAMES.get(identity, folder),
                "version": pin["state"].get("version", ""),
                "url": repo,
                "license": license_name(text),
                "text": text,
            }
        )

    entries.sort(key=lambda e: e["name"].lower())
    os.makedirs(os.path.dirname(OUTPUT), exist_ok=True)
    with open(OUTPUT, "w", encoding="utf-8") as f:
        json.dump(entries, f, indent=2, ensure_ascii=False)
        f.write("\n")
    print(f"Wrote {len(entries)} licenses to {os.path.relpath(OUTPUT, ROOT)}")


if __name__ == "__main__":
    main()
