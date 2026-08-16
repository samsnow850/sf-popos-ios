#!/usr/bin/env python3
"""Step 3 of the image migration: upload to Firebase Storage and write Firestore metadata.

Reads `build/converted.json`, uploads any file whose bytes are not already in the bucket, then
writes one `popoImages/<popo-id>` document per POPOS describing where those files live.

The Admin SDK bypasses security rules, so this script never needs the rules to allow writes.

Nothing is deleted unless you pass `--prune`. Always start with `--dry-run`.

Usage:
    export GOOGLE_APPLICATION_CREDENTIALS=~/.config/sfpopos/service-account.json
    python3 scripts/popos_images/upload_images.py --dry-run
    python3 scripts/popos_images/upload_images.py
    python3 scripts/popos_images/upload_images.py --only 100-first --prune
"""

from __future__ import annotations

import argparse
import base64
import json
import os
import plistlib
from collections import defaultdict
from datetime import datetime, timezone
from pathlib import Path

import firebase_admin
from firebase_admin import credentials, firestore, storage

import identity

REPO_ROOT = Path(__file__).resolve().parents[2]
SCRIPT_DIR = Path(__file__).resolve().parent
COLLECTION = "popoImages"
# Short enough that a replaced photo reaches devices quickly, long enough to keep repeat
# views off the network. The app also revalidates through the checksum in Firestore.
CACHE_CONTROL = "public, max-age=3600"


def default_bucket() -> str | None:
    """Bucket the iOS app is configured to use, so the two cannot drift apart."""
    plist_path = REPO_ROOT / "GoogleService-Info.plist"
    if not plist_path.is_file():
        return None
    with plist_path.open("rb") as handle:
        return plistlib.load(handle).get("STORAGE_BUCKET")


def hex_md5(blob) -> str | None:
    """Storage reports MD5 as base64; the app and Firestore use hex."""
    if not blob.md5_hash:
        return None
    return base64.b64decode(blob.md5_hash).hex()


def build_document(
    popo_id: str,
    location_name: str,
    assets: list[dict],
    previous: dict | None,
) -> tuple[dict, bool]:
    """Firestore document body for one POPOS, plus whether its photos changed.

    `imageVersion` only moves when a checksum changes, so re-running the script does not make
    every device think an offline update is waiting.
    """
    by_variant = {asset["variant"]: asset for asset in assets}
    gallery = sorted(
        (asset for asset in assets if asset["variant"].startswith("gallery/")),
        key=lambda asset: int(asset["variant"].split("/")[1]),
    )

    checksums = {asset["storagePath"]: asset["md5"] for asset in assets}
    previous_checksums = {
        entry.get("storagePath"): entry.get("md5") for entry in (previous or {}).get("assets", [])
    }
    changed = checksums != previous_checksums
    previous_version = int((previous or {}).get("imageVersion", 0) or 0)
    image_version = previous_version + 1 if changed else max(previous_version, 1)

    return {
        "popoId": popo_id,
        "locationName": location_name,
        "imageVersion": image_version,
        "thumbnailStoragePath": by_variant.get(identity.THUMBNAIL, {}).get("storagePath"),
        "mainImageStoragePath": by_variant.get(identity.MAIN, {}).get("storagePath"),
        "galleryStoragePaths": [asset["storagePath"] for asset in gallery],
        "assets": [
            {
                "storagePath": asset["storagePath"],
                "variant": asset["variant"],
                "sizeBytes": asset["sizeBytes"],
                "width": asset["width"],
                "height": asset["height"],
                "md5": asset["md5"],
            }
            for asset in sorted(assets, key=lambda item: item["storagePath"])
        ],
    }, changed


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--build", type=Path, default=SCRIPT_DIR / "build")
    parser.add_argument(
        "--credentials",
        type=Path,
        default=None,
        help="Service account JSON. Defaults to $GOOGLE_APPLICATION_CREDENTIALS.",
    )
    parser.add_argument("--bucket", default=None, help="Defaults to the app's STORAGE_BUCKET.")
    parser.add_argument("--only", action="append", default=[], metavar="POPO_ID")
    parser.add_argument("--dry-run", action="store_true", help="Report what would change; write nothing.")
    parser.add_argument(
        "--prune",
        action="store_true",
        help="Also delete objects under popos/<popo-id>/ that are no longer part of the set.",
    )
    parser.add_argument("--report", type=Path, default=SCRIPT_DIR / "migration-report.json")
    args = parser.parse_args()

    index_path = args.build / "converted.json"
    if not index_path.is_file():
        print(f"error: {index_path} not found. Run convert_images.py first.")
        return 1

    bucket_name = args.bucket or default_bucket()
    if not bucket_name:
        print("error: no bucket. Pass --bucket, or keep GoogleService-Info.plist in the repo root.")
        return 1

    credentials_path = args.credentials or os.environ.get("GOOGLE_APPLICATION_CREDENTIALS")
    if not credentials_path:
        print("error: no credentials. Set GOOGLE_APPLICATION_CREDENTIALS or pass --credentials.")
        return 1

    assets = json.loads(index_path.read_text(encoding="utf-8"))["assets"]
    grouped: dict[str, list[dict]] = defaultdict(list)
    for asset in assets:
        grouped[asset["popoId"]].append(asset)
    if args.only:
        wanted = set(args.only)
        grouped = {key: value for key, value in grouped.items() if key in wanted}
    if not grouped:
        print("error: nothing to upload for the given filters.")
        return 1

    firebase_admin.initialize_app(
        credentials.Certificate(str(credentials_path)),
        {"storageBucket": bucket_name},
    )
    bucket = storage.bucket()
    db = firestore.client()

    report = {
        "startedAt": datetime.now(timezone.utc).isoformat(),
        "bucket": bucket_name,
        "dryRun": args.dry_run,
        "uploaded": [],
        "unchanged": [],
        "pruned": [],
        "documents": [],
        "errors": [],
    }

    for popo_id in sorted(grouped):
        group = grouped[popo_id]
        location_name = group[0]["locationName"]
        document_reference = db.collection(COLLECTION).document(popo_id)
        previous = document_reference.get().to_dict()

        for asset in sorted(group, key=lambda item: item["storagePath"]):
            local_file = args.build / asset["localFile"]
            if not local_file.is_file():
                report["errors"].append(f"missing local file {local_file}")
                continue

            # get_blob returns a populated blob, so the checksum comparison costs one request.
            existing = bucket.get_blob(asset["storagePath"])
            if existing is not None and hex_md5(existing) == asset["md5"]:
                report["unchanged"].append(asset["storagePath"])
                continue

            print(f"upload {asset['storagePath']} ({asset['sizeBytes'] / 1000:.0f} KB)")
            if not args.dry_run:
                blob = bucket.blob(asset["storagePath"])
                blob.cache_control = CACHE_CONTROL
                blob.upload_from_filename(str(local_file), content_type="image/webp")
            report["uploaded"].append(asset["storagePath"])

        if args.prune:
            keep = {asset["storagePath"] for asset in group}
            prefix = f"{identity.STORAGE_ROOT}/{popo_id}/"
            for blob in bucket.list_blobs(prefix=prefix):
                if blob.name in keep or blob.name.endswith("/"):
                    continue
                print(f"prune  {blob.name}")
                if not args.dry_run:
                    blob.delete()
                report["pruned"].append(blob.name)

        document, changed = build_document(popo_id, location_name, group, previous)
        print(
            f"doc    {COLLECTION}/{popo_id} version {document['imageVersion']}"
            f"{' (changed)' if changed else ''}"
        )
        if not args.dry_run:
            document_reference.set(
                {**document, "updatedAt": firestore.SERVER_TIMESTAMP},
                merge=False,
            )
        report["documents"].append(
            {
                "popoId": popo_id,
                "locationName": location_name,
                "imageVersion": document["imageVersion"],
                "fileCount": len(document["assets"]),
                "changed": changed,
            }
        )

    report["finishedAt"] = datetime.now(timezone.utc).isoformat()
    report["totalBytes"] = sum(asset["sizeBytes"] for group in grouped.values() for asset in group)
    args.report.write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")

    print()
    print(f"Report: {args.report}")
    print(f"  POPOS documents:  {len(report['documents'])}")
    print(f"  Files uploaded:   {len(report['uploaded'])}")
    print(f"  Files unchanged:  {len(report['unchanged'])}")
    print(f"  Files pruned:     {len(report['pruned'])}")
    print(f"  Offline pack size: {report['totalBytes'] / 1_000_000:.1f} MB")
    if report["errors"]:
        print(f"  ERRORS: {len(report['errors'])}")
        for message in report["errors"]:
            print(f"    - {message}")
        return 1
    if args.dry_run:
        print("  (dry run: nothing was written)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
