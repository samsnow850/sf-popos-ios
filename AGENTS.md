# AGENTS.md

## Cursor Cloud specific instructions

### What this repo is
"SF POPOS" is a native **Apple** app (iOS 17+ / watchOS, SwiftUI + WidgetKit) for discovering
San Francisco's Privately Owned Public Open Spaces, backed by hosted **Firebase** (Auth,
Firestore, Storage — configuration only, no server source in this repo). The only non-Swift
code is a small Python image-migration pipeline under `scripts/popos_images/`.

### Hard platform blocker (read first)
The iOS/watchOS app can only be built/run on **macOS with Xcode + Apple Simulators**. It cannot
be compiled, linted (`xcodebuild`/`swift build`), tested, or run on this Linux cloud VM — none of
`swift`, `xcodebuild`, or the iOS SDK exist here. The Swift test suites (`SF POPOSTests`,
`POPOSShared/Tests`, watch tests) likewise require macOS. Do not attempt Xcode builds on this VM;
report the macOS requirement instead.

### The only Linux-runnable component: `scripts/popos_images/`
This is a 4-step pipeline (see `scripts/popos_images/README.md` for full command docs) that
converts bundled POPOS photos to WebP and pushes them to Firebase. Runtime notes:

- Dependencies live in the repo-root venv `.venv-popos-images/` (gitignored). The update script
  creates it and installs `scripts/popos_images/requirements.txt` (Pillow, firebase-admin). Run
  scripts with `.venv-popos-images/bin/python scripts/popos_images/<script>.py` from the repo root.
- The scripts `import identity` (a sibling module), so they must be invoked as
  `scripts/popos_images/<script>.py` (the script's own dir goes on `sys.path`); do not copy a
  single script elsewhere and run it.
- **Bundled `SF POPOS/assets/popos/` photos were removed** (commit `fa38611`). So on a fresh
  clone `generate_mapping.py` (step 1) still runs to completion but reports "POPOS with photos: 0"
  and flags every location "Folder not found" — this is expected, not a setup failure. Steps 2–4
  have no real POPOS photos to act on until someone restores those source folders.
- Steps 3–4 (`upload_images.py`, `verify_migration.py`) require a Firebase **service-account key**
  via `GOOGLE_APPLICATION_CREDENTIALS` and write to / read from the **live** `sf-popos-mobile-app`
  project (no emulator is configured). Treat these as destructive/networked; only run with a key
  the user supplies, and prefer `--dry-run` first.

### Lint / test / build / run on this VM
- Lint (Python): `.venv-popos-images/bin/python -m py_compile scripts/popos_images/*.py`
  (no ruff/flake8/black config exists in the repo).
- "Run" (Linux scope): `generate_mapping.py` (step 1, fully local) and `convert_images.py`
  (step 2, local Pillow→WebP) are the runnable, non-networked pipeline steps.
- Swift build/lint/test and running the app: **macOS + Xcode only** — not possible here.
