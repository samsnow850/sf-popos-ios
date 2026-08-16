#!/usr/bin/env python3
"""Step 1 of the image migration: write a mapping file for review.

Reads the POPOS list out of `LocationDataManager.swift`, finds the bundled photos for each
one, and writes `mapping.json`. Nothing is converted, uploaded, or deleted here.

Anything the script is not confident about is flagged with `needsReview: true` and a reason,
so you can correct the mapping by hand before any bytes are uploaded.

Usage:
    python3 scripts/popos_images/generate_mapping.py
    python3 scripts/popos_images/generate_mapping.py --out /tmp/mapping.json
"""

from __future__ import annotations

import argparse
import json
import re
from datetime import datetime, timezone
from pathlib import Path

import identity

REPO_ROOT = Path(__file__).resolve().parents[2]
LOCATION_DATA = REPO_ROOT / "POPOSShared/Sources/POPOSShared/LocationDataManager.swift"
BUNDLED_ROOT = REPO_ROOT / "SF POPOS/assets"
PLACEHOLDER_IMAGE_NAME = "placeholder/coming_soon"
PHOTO_EXTENSIONS = (".jpg", ".jpeg", ".png", ".heic")

# POPOS without photos yet pass the `POPOSLocation.placeholderImageName` constant rather than
# a string literal, so both forms have to be recognised.
LOCATION_PATTERN = re.compile(
    r'POPOSLocation\(name:\s*"(?P<name>[^"]+)".*?imageName:\s*'
    r'(?:"(?P<image>[^"]*)"|POPOSLocation\.(?P<symbol>placeholderImageName))'
)
LOCATION_START_PATTERN = re.compile(r'POPOSLocation\(name:\s*"[^"]+"')


def parse_locations(swift_source: Path) -> tuple[list[dict], int]:
    """Pull `(name, imageName)` out of the Swift location table.

    Also returns how many POPOS entries the file declares, so a future change to the data
    format shows up as a count mismatch instead of silently dropping locations.
    """
    text = swift_source.read_text(encoding="utf-8")
    locations = []
    for match in LOCATION_PATTERN.finditer(text):
        image_name = PLACEHOLDER_IMAGE_NAME if match["symbol"] else match["image"]
        locations.append({"locationName": match["name"], "bundledImageName": image_name})
    return locations, len(LOCATION_START_PATTERN.findall(text))


def photo_sort_key(path: Path) -> tuple[int, str]:
    """Sort `Name-2.jpg` before `Name-10.jpg`, and unnumbered files last."""
    match = re.search(r"-(\d+)$", path.stem)
    return (int(match[1]), path.name) if match else (10_000, path.name)


def describe_photos(folder: Path, base_stem: str) -> tuple[list[Path], list[Path]]:
    """Return (photos matching `base_stem-N`, other image files in the folder)."""
    matching, others = [], []
    for candidate in sorted(folder.iterdir()):
        if not candidate.is_file() or candidate.suffix.lower() not in PHOTO_EXTENSIONS:
            continue
        if re.fullmatch(re.escape(base_stem) + r"-\d+", candidate.stem):
            matching.append(candidate)
        else:
            others.append(candidate)
    return sorted(matching, key=photo_sort_key), others


def variants_for(position: int) -> list[str]:
    """Photo 1 becomes both the thumbnail and the hero; the rest become gallery photos."""
    if position == 0:
        return [identity.THUMBNAIL, identity.MAIN]
    return [identity.gallery_variant(position)]


def build_entry(location: dict) -> dict:
    name = location["locationName"]
    image_name = location["bundledImageName"]
    entry = {
        "locationName": name,
        "popoId": identity.popo_id(name),
        "bundledImageName": image_name,
        "sourceFolder": None,
        "photos": [],
        "needsReview": False,
        "reviewReasons": [],
        "skip": False,
    }

    if not image_name or image_name == PLACEHOLDER_IMAGE_NAME:
        entry["skip"] = True
        entry["reviewReasons"].append("No bundled photos yet (placeholder image name).")
        return entry

    parts = image_name.split("/")
    if len(parts) < 3:
        entry["needsReview"] = True
        entry["reviewReasons"].append(f"Unexpected imageName format: {image_name!r}")
        return entry

    folder_relative = "/".join(parts[:-1])
    base_stem = re.sub(r"-\d+$", "", parts[-1])
    folder = BUNDLED_ROOT / folder_relative
    entry["sourceFolder"] = folder_relative

    if not folder.is_dir():
        entry["needsReview"] = True
        entry["reviewReasons"].append(f"Folder not found: {folder_relative}")
        return entry

    # The folder is named after the POPOS in every case but one ("Dagget Park" holds
    # "Daggett Park-N.jpg"), so a mismatch is worth a human look rather than a guess.
    if Path(folder_relative).name != name:
        entry["needsReview"] = True
        entry["reviewReasons"].append(
            f"Folder name {Path(folder_relative).name!r} does not match POPOS name {name!r}."
        )

    matching, others = describe_photos(folder, base_stem)
    if not matching:
        entry["needsReview"] = True
        entry["reviewReasons"].append(f"No files matching {base_stem}-N in {folder_relative}.")
    if others:
        entry["needsReview"] = True
        entry["reviewReasons"].append(
            "Files in the folder that do not match the naming pattern and will be ignored: "
            + ", ".join(candidate.name for candidate in others)
        )

    for position, photo in enumerate(matching):
        entry["photos"].append(
            {
                "sourceFile": str(photo.relative_to(BUNDLED_ROOT)),
                "sourceBytes": photo.stat().st_size,
                "variants": variants_for(position),
            }
        )
    return entry


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--out",
        type=Path,
        default=Path(__file__).resolve().parent / "mapping.json",
        help="Where to write the mapping file (default: scripts/popos_images/mapping.json).",
    )
    args = parser.parse_args()

    locations, declared_count = parse_locations(LOCATION_DATA)
    if not locations:
        print(f"error: no POPOS entries found in {LOCATION_DATA}")
        return 1
    if len(locations) != declared_count:
        print(
            f"error: parsed {len(locations)} of {declared_count} POPOS entries in "
            f"{LOCATION_DATA.name}. The data format changed; fix LOCATION_PATTERN before "
            "trusting this mapping."
        )
        return 1

    entries = [build_entry(location) for location in locations]

    seen: dict[str, str] = {}
    for entry in entries:
        identifier = entry["popoId"]
        if identifier in seen and seen[identifier] != entry["locationName"]:
            entry["needsReview"] = True
            entry["reviewReasons"].append(
                f"popoId {identifier!r} collides with {seen[identifier]!r}. "
                "Give one of them an explicit popoId before uploading."
            )
        seen.setdefault(identifier, entry["locationName"])

    mapping = {
        "generatedAt": datetime.now(timezone.utc).isoformat(),
        "bundledRoot": str(BUNDLED_ROOT.relative_to(REPO_ROOT)),
        "storageRoot": identity.STORAGE_ROOT,
        "locations": entries,
    }
    args.out.write_text(json.dumps(mapping, indent=2) + "\n", encoding="utf-8")

    with_photos = [entry for entry in entries if entry["photos"]]
    needs_review = [entry for entry in entries if entry["needsReview"]]
    photo_count = sum(len(entry["photos"]) for entry in entries)
    source_bytes = sum(
        photo["sourceBytes"] for entry in entries for photo in entry["photos"]
    )

    skipped = [entry for entry in entries if entry["skip"]]

    print(f"Wrote {args.out}")
    print(f"  POPOS in app:          {len(entries)}")
    print(f"  POPOS with photos:     {len(with_photos)}")
    print(f"  POPOS without photos:  {len(skipped)} (skipped, still show the placeholder card)")
    print(f"  Photos found:          {photo_count} ({source_bytes / 1_000_000:.1f} MB of source)")
    print(f"  Flagged for review:    {len(needs_review)}")
    for entry in needs_review:
        print(f"    - {entry['locationName']}: {' '.join(entry['reviewReasons'])}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
