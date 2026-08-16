#!/usr/bin/env python3
"""Step 4 of the image migration: prove every Firestore path points at a real object.

Read-only. Run this before you remove any bundled image from the Xcode project, and again after
any later upload. A non-zero exit status means the app would show a broken photo somewhere.

Checks, for every `popoImages/<popo-id>` document:
  - the document has a thumbnail and a main path
  - every declared path exists in Storage
  - the recorded sizeBytes and md5 match the object in Storage
  - every object under popos/<popo-id>/ is declared by the document (no orphans)
  - the document's popoId matches the slug derived from its locationName

Usage:
    export GOOGLE_APPLICATION_CREDENTIALS=~/.config/sfpopos/service-account.json
    python3 scripts/popos_images/verify_migration.py
"""

from __future__ import annotations

import argparse
import base64
import json
import os
import plistlib
from datetime import datetime, timezone
from pathlib import Path

import firebase_admin
from firebase_admin import credentials, firestore, storage

import identity

REPO_ROOT = Path(__file__).resolve().parents[2]
SCRIPT_DIR = Path(__file__).resolve().parent
COLLECTION = "popoImages"


def default_bucket() -> str | None:
    plist_path = REPO_ROOT / "GoogleService-Info.plist"
    if not plist_path.is_file():
        return None
    with plist_path.open("rb") as handle:
        return plistlib.load(handle).get("STORAGE_BUCKET")


def hex_md5(blob) -> str | None:
    if not blob.md5_hash:
        return None
    return base64.b64decode(blob.md5_hash).hex()


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--credentials", type=Path, default=None)
    parser.add_argument("--bucket", default=None)
    parser.add_argument("--report", type=Path, default=SCRIPT_DIR / "verification-report.json")
    args = parser.parse_args()

    bucket_name = args.bucket or default_bucket()
    credentials_path = args.credentials or os.environ.get("GOOGLE_APPLICATION_CREDENTIALS")
    if not bucket_name or not credentials_path:
        print("error: need a bucket and service account credentials.")
        return 1

    firebase_admin.initialize_app(
        credentials.Certificate(str(credentials_path)),
        {"storageBucket": bucket_name},
    )
    bucket = storage.bucket()
    db = firestore.client()

    problems: list[str] = []
    checked_paths = 0
    total_bytes = 0
    documents = 0

    for document in db.collection(COLLECTION).stream():
        documents += 1
        data = document.to_dict() or {}
        popo_id = data.get("popoId") or document.id
        location_name = data.get("locationName", "")

        if popo_id != document.id:
            problems.append(f"{document.id}: popoId field is {popo_id!r}")
        if location_name and identity.popo_id(location_name) != popo_id:
            problems.append(
                f"{popo_id}: locationName {location_name!r} produces slug "
                f"{identity.popo_id(location_name)!r}, so the app will not find this document"
            )
        if not data.get("thumbnailStoragePath"):
            problems.append(f"{popo_id}: no thumbnailStoragePath")
        if not data.get("mainImageStoragePath"):
            problems.append(f"{popo_id}: no mainImageStoragePath")

        declared = [
            path
            for path in [data.get("thumbnailStoragePath"), data.get("mainImageStoragePath")]
            + list(data.get("galleryStoragePaths") or [])
            if path
        ]
        recorded = {entry.get("storagePath"): entry for entry in data.get("assets") or []}

        for path in declared:
            checked_paths += 1
            if identity.components_from_storage_path(path) is None:
                problems.append(f"{popo_id}: {path} is not a valid POPOS image path")
                continue
            blob = bucket.get_blob(path)
            if blob is None:
                problems.append(f"{popo_id}: {path} is missing from Storage")
                continue
            total_bytes += blob.size or 0
            entry = recorded.get(path)
            if entry is None:
                problems.append(f"{popo_id}: {path} has no assets row (size estimates will be wrong)")
                continue
            if entry.get("sizeBytes") != blob.size:
                problems.append(
                    f"{popo_id}: {path} sizeBytes {entry.get('sizeBytes')} != Storage {blob.size}"
                )
            if entry.get("md5") and entry["md5"] != hex_md5(blob):
                problems.append(f"{popo_id}: {path} md5 does not match the object in Storage")

        prefix = f"{identity.STORAGE_ROOT}/{popo_id}/"
        for blob in bucket.list_blobs(prefix=prefix):
            if blob.name.endswith("/") or blob.name in set(declared):
                continue
            problems.append(f"{popo_id}: {blob.name} is in Storage but not declared (orphan)")

    report = {
        "checkedAt": datetime.now(timezone.utc).isoformat(),
        "bucket": bucket_name,
        "documents": documents,
        "pathsChecked": checked_paths,
        "totalBytes": total_bytes,
        "problems": problems,
    }
    args.report.write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")

    print(f"Report: {args.report}")
    print(f"  Documents:      {documents}")
    print(f"  Paths checked:  {checked_paths}")
    print(f"  Total bytes:    {total_bytes / 1_000_000:.1f} MB")
    if problems:
        print(f"  PROBLEMS: {len(problems)}")
        for problem in problems:
            print(f"    - {problem}")
        return 1
    print("  No problems found. Safe to remove the bundled images.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
