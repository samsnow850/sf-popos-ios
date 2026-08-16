"""Naming rules shared with the app.

This is a direct port of `POPOSShared/Sources/POPOSShared/CloudImages/POPOSImageIdentity.swift`.
If you change one side, change the other, or already-uploaded files will be orphaned.
"""

from __future__ import annotations

STORAGE_ROOT = "popos"
IMAGE_FILE_EXTENSION = "webp"
UNKNOWN_POPO_ID = "unknown"

THUMBNAIL = "thumbnail"
MAIN = "main"


def popo_id(location_name: str) -> str:
    """Convert a POPOS display name into the stable, path-safe identifier.

    "100 First"        -> "100-first"
    "Foundry Square I" -> "foundry-square-i"
    """
    characters: list[str] = []
    previous_was_separator = False

    for character in location_name.lower():
        if ("a" <= character <= "z") or ("0" <= character <= "9"):
            characters.append(character)
            previous_was_separator = False
        elif not previous_was_separator:
            characters.append("-")
            previous_was_separator = True

    slug = "".join(characters).strip("-")
    return slug or UNKNOWN_POPO_ID


def gallery_variant(index: int) -> str:
    """Gallery variants are numbered from 1."""
    if index < 1:
        raise ValueError(f"gallery index must be >= 1, got {index}")
    return f"gallery/{index}"


def storage_path(popo_identifier: str, variant: str) -> str:
    """Full Storage object path, e.g. `popos/100-first/gallery/2.webp`."""
    return f"{STORAGE_ROOT}/{popo_identifier}/{variant}.{IMAGE_FILE_EXTENSION}"


def components_from_storage_path(path: str) -> tuple[str, str] | None:
    """Reverse `storage_path`. Returns `(popo_id, variant)` or None."""
    parts = path.split("/")
    if len(parts) < 3 or parts[0] != STORAGE_ROOT or not parts[1]:
        return None

    identifier = parts[1]
    remainder = "/".join(parts[2:])
    if "." not in remainder:
        return None

    variant, _, extension = remainder.rpartition(".")
    if extension.lower() != IMAGE_FILE_EXTENSION:
        return None
    if variant in (THUMBNAIL, MAIN):
        return identifier, variant
    if variant.startswith("gallery/"):
        suffix = variant[len("gallery/"):]
        if suffix.isdigit() and int(suffix) >= 1:
            return identifier, variant
    return None
