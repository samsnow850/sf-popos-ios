#!/usr/bin/env python3
"""Step 2 of the image migration: build the WebP files locally.

Reads `mapping.json`, resizes and re-encodes every bundled photo into the two sizes the app
asks for, and writes them to a build folder next to a `converted.json` index. Nothing is
uploaded and no original file is modified, so this step is safe to run as often as you like.

    thumbnail  -> longest edge 640 px   (lists, search results, cards, map previews)
    main       -> longest edge 2000 px  (details page hero)
    gallery/N  -> longest edge 2000 px  (remaining details-page photos)

Usage:
    python3 scripts/popos_images/convert_images.py
    python3 scripts/popos_images/convert_images.py --only 100-first --force
"""

from __future__ import annotations

import argparse
import hashlib
import json
from datetime import datetime, timezone
from pathlib import Path

from PIL import Image, ImageOps

import identity

REPO_ROOT = Path(__file__).resolve().parents[2]
SCRIPT_DIR = Path(__file__).resolve().parent

# (longest edge in pixels, WebP quality). Thumbnails are deliberately small: they are the only
# file a browsing user downloads, so a whole list of them should cost well under a megabyte.
VARIANT_SETTINGS = {
    identity.THUMBNAIL: (640, 72),
    identity.MAIN: (2000, 80),
    "gallery": (2000, 80),
}


def settings_for(variant: str) -> tuple[int, int]:
    if variant.startswith("gallery/"):
        return VARIANT_SETTINGS["gallery"]
    return VARIANT_SETTINGS[variant]


def md5_of(path: Path) -> str:
    digest = hashlib.md5()
    with path.open("rb") as handle:
        for block in iter(lambda: handle.read(1024 * 1024), b""):
            digest.update(block)
    return digest.hexdigest()


def convert(source: Path, destination: Path, max_edge: int, quality: int) -> tuple[int, int]:
    """Write one WebP file and return its pixel size."""
    with Image.open(source) as image:
        # Honour the EXIF orientation now; WebP output carries no EXIF rotation.
        image = ImageOps.exif_transpose(image)
        image = image.convert("RGB")
        image.thumbnail((max_edge, max_edge), Image.LANCZOS)
        destination.parent.mkdir(parents=True, exist_ok=True)
        # Write to a temporary name first so an interrupted run never leaves a half file
        # that a later run would treat as already converted.
        staging = destination.with_suffix(destination.suffix + ".partial")
        image.save(staging, format="WEBP", quality=quality, method=6)
        staging.replace(destination)
        return image.width, image.height


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--mapping", type=Path, default=SCRIPT_DIR / "mapping.json")
    parser.add_argument(
        "--out",
        type=Path,
        default=SCRIPT_DIR / "build",
        help="Folder for the converted WebP files (default: scripts/popos_images/build).",
    )
    parser.add_argument("--only", action="append", default=[], metavar="POPO_ID",
                        help="Convert just these popoIds. Repeatable.")
    parser.add_argument("--force", action="store_true",
                        help="Re-encode even when an up-to-date output already exists.")
    parser.add_argument("--allow-review", action="store_true",
                        help="Convert entries still flagged needsReview.")
    args = parser.parse_args()

    if not args.mapping.exists():
        print(f"error: {args.mapping} not found. Run generate_mapping.py first.")
        return 1

    mapping = json.loads(args.mapping.read_text(encoding="utf-8"))
    bundled_root = REPO_ROOT / mapping["bundledRoot"]

    entries = [entry for entry in mapping["locations"] if entry["photos"] and not entry["skip"]]
    if args.only:
        entries = [entry for entry in entries if entry["popoId"] in set(args.only)]

    blocked = [entry for entry in entries if entry["needsReview"]]
    if blocked and not args.allow_review:
        print("error: these entries are still flagged for review:")
        for entry in blocked:
            print(f"  - {entry['locationName']}: {' '.join(entry['reviewReasons'])}")
        print("Fix mapping.json (or pass --allow-review if the mapping is correct as-is).")
        return 1

    results = []
    converted_count = 0
    reused_count = 0

    for entry in entries:
        for photo in entry["photos"]:
            source = bundled_root / photo["sourceFile"]
            if not source.is_file():
                print(f"error: missing source file {source}")
                return 1
            source_md5 = md5_of(source)

            for variant in photo["variants"]:
                path = identity.storage_path(entry["popoId"], variant)
                destination = args.out / path
                max_edge, quality = settings_for(variant)
                signature = f"{source_md5}:{variant}:{max_edge}:{quality}"

                existing = next(
                    (item for item in load_previous(args.out) if item["storagePath"] == path),
                    None,
                )
                if (
                    not args.force
                    and destination.is_file()
                    and existing
                    and existing.get("signature") == signature
                ):
                    results.append(existing)
                    reused_count += 1
                    continue

                width, height = convert(source, destination, max_edge, quality)
                results.append(
                    {
                        "popoId": entry["popoId"],
                        "locationName": entry["locationName"],
                        "storagePath": path,
                        "variant": variant,
                        "localFile": str(destination.relative_to(args.out)),
                        "sizeBytes": destination.stat().st_size,
                        "width": width,
                        "height": height,
                        "md5": md5_of(destination),
                        "sourceFile": photo["sourceFile"],
                        "sourceMd5": source_md5,
                        "signature": signature,
                    }
                )
                converted_count += 1

    index = {
        "generatedAt": datetime.now(timezone.utc).isoformat(),
        "assets": sorted(results, key=lambda item: item["storagePath"]),
    }
    args.out.mkdir(parents=True, exist_ok=True)
    (args.out / "converted.json").write_text(json.dumps(index, indent=2) + "\n", encoding="utf-8")

    total_bytes = sum(item["sizeBytes"] for item in index["assets"])
    thumbnail_bytes = sum(
        item["sizeBytes"] for item in index["assets"] if item["variant"] == identity.THUMBNAIL
    )
    print(f"Wrote {args.out / 'converted.json'}")
    print(f"  Files encoded:      {converted_count}")
    print(f"  Files reused:       {reused_count}")
    print(f"  Total upload size:  {total_bytes / 1_000_000:.1f} MB")
    print(f"  Thumbnails only:    {thumbnail_bytes / 1_000_000:.1f} MB")
    print("  (Total upload size is what the offline pack will report to users.)")
    return 0


_previous_cache: dict[Path, list[dict]] = {}


def load_previous(out_dir: Path) -> list[dict]:
    """Previous run's index, used to skip files whose source has not changed."""
    if out_dir not in _previous_cache:
        index_path = out_dir / "converted.json"
        if index_path.is_file():
            try:
                _previous_cache[out_dir] = json.loads(index_path.read_text(encoding="utf-8"))["assets"]
            except (ValueError, KeyError):
                _previous_cache[out_dir] = []
        else:
            _previous_cache[out_dir] = []
    return _previous_cache[out_dir]


if __name__ == "__main__":
    raise SystemExit(main())
