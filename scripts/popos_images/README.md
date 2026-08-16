# POPOS image migration

Moves the 318 bundled POPOS photos (181 MB in `SF POPOS/assets/popos/`) into Firebase Storage as
WebP, and writes the matching metadata into the Firestore `popoImages` collection.

The four steps are separate on purpose: everything before `upload_images.py` is local and
reversible, and nothing here ever modifies or deletes a bundled photo.

| Step | Script | Touches the network? | Writes to Firebase? |
| --- | --- | --- | --- |
| 1 | `generate_mapping.py` | No | No |
| 2 | `convert_images.py` | No | No |
| 3 | `upload_images.py` | Yes | Yes (Storage + Firestore) |
| 4 | `verify_migration.py` | Yes | No (read-only) |

## Setup

```bash
cd "SF POPOS"                      # repo root
python3 -m venv .venv-popos-images
source .venv-popos-images/bin/activate
pip install -r scripts/popos_images/requirements.txt
```

Steps 3 and 4 need a service account key. Create one in the Firebase Console under
**Project settings → Service accounts → Generate new private key**, save it *outside* the repo,
and point the environment variable at it:

```bash
export GOOGLE_APPLICATION_CREDENTIALS=~/.config/sfpopos/service-account.json
chmod 600 ~/.config/sfpopos/service-account.json
```

Never commit that file. The Admin SDK ignores security rules, so this key can write anything in
the project.

## Step 1 — mapping

```bash
python3 scripts/popos_images/generate_mapping.py
```

Writes `scripts/popos_images/mapping.json`. Expected output today:

```
POPOS in app:          74
POPOS with photos:     46
POPOS without photos:  28 (skipped, still show the placeholder card)
Photos found:          318 (189.1 MB of source)
Flagged for review:    1
  - Daggett Park: Folder name 'Dagget Park' does not match POPOS name 'Daggett Park'.
```

That one flag is expected: the folder is spelled `Dagget Park` while the files inside are
`Daggett Park-N.jpg`. The mapping is correct, so either set `"needsReview": false` on that entry
in `mapping.json`, or pass `--allow-review` in step 2.

Read the file before continuing. Photo 1 of each POPOS becomes both the `thumbnail` and the
`main` (hero) image; photos 2..N become `gallery/1..N-1`, preserving the current carousel order.

## Step 2 — convert

```bash
python3 scripts/popos_images/convert_images.py --allow-review
```

Writes `scripts/popos_images/build/` plus a `converted.json` index. Takes about 30 seconds and
produces roughly **43 MB** from the 181 MB of source photos:

- `thumbnail` — longest edge 640 px, quality 72 (~4 MB total across all POPOS)
- `main` and `gallery/N` — longest edge 2000 px, quality 80

Re-running skips files whose source has not changed. `--force` re-encodes everything, and
`--only <popo-id>` limits the run to one POPOS.

Spot-check a few outputs in Preview before uploading.

## Step 3 — upload

```bash
python3 scripts/popos_images/upload_images.py --dry-run     # always start here
python3 scripts/popos_images/upload_images.py
```

Uploads any file whose bytes differ from what is already in the bucket, then writes one
`popoImages/<popo-id>` document per POPOS. Writes `migration-report.json`.

`imageVersion` starts at 1 and only increases when a checksum changes, so re-running does not
make every device think an offline update is waiting.

Add `--prune` to delete objects under `popos/<popo-id>/` that are no longer part of the set —
for example after you remove a photo from a POPOS. Without it, nothing is ever deleted.

## Step 4 — verify

```bash
python3 scripts/popos_images/verify_migration.py
```

Read-only. Exits non-zero and lists every problem if any Firestore path is missing from Storage,
any recorded size or checksum disagrees with the object, any document would not be found by the
app's slug lookup, or any orphaned object is left in the bucket.

**Only remove the bundled photos from the Xcode project after this exits 0.**

## Updating one photo later

1. Replace the source photo in `SF POPOS/assets/popos/<Folder>/`.
2. `python3 scripts/popos_images/generate_mapping.py`
3. `python3 scripts/popos_images/convert_images.py --only <popo-id> --allow-review`
4. `python3 scripts/popos_images/upload_images.py --only <popo-id>`
5. `python3 scripts/popos_images/verify_migration.py`

Devices pick up the new checksum on their next metadata fetch. Anyone with an offline pack sees
"Update available" in Settings with the size of just the changed files.

## Naming

`identity.py` is a line-for-line port of
`POPOSShared/Sources/POPOSShared/CloudImages/POPOSImageIdentity.swift`. Storage paths look like:

```
popos/100-first/thumbnail.webp
popos/100-first/main.webp
popos/100-first/gallery/1.webp
```

If you change the slug rule in one language, change it in the other, or already-uploaded files
become unreachable. `POPOSImageIdentityTests` covers the Swift side.
