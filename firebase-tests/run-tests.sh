#!/usr/bin/env bash
# Boots the Firestore emulator, runs the rules tests against it, and shuts it down again.
#
# The emulator is started separately rather than via `firebase emulators:exec` because the
# packaged Firebase CLI puts its own bundled Node on PATH, and that build cannot run an ESM
# entry point or the `node --test` runner.
set -euo pipefail

cd "$(dirname "$0")"

PORT="${FIRESTORE_EMULATOR_PORT:-8080}"
export FIRESTORE_EMULATOR_HOST="127.0.0.1:${PORT}"

if lsof -nP -iTCP:"${PORT}" -sTCP:LISTEN >/dev/null 2>&1; then
  echo "Port ${PORT} is already in use; stop the other emulator first." >&2
  exit 1
fi

if command -v firebase >/dev/null 2>&1 && firebase --version >/dev/null 2>&1; then
  FIREBASE_BIN=(firebase)
else
  FIREBASE_BIN=(npx --yes firebase-tools)
fi

"${FIREBASE_BIN[@]}" emulators:start \
  --config ../firebase.json \
  --only firestore \
  --project sf-popos-rules-test \
  >emulator.log 2>&1 &
EMULATOR_PID=$!

cleanup() {
  kill "$EMULATOR_PID" 2>/dev/null || true
  wait "$EMULATOR_PID" 2>/dev/null || true
}
trap cleanup EXIT

for _ in $(seq 1 60); do
  if curl -sf "http://127.0.0.1:${PORT}/" >/dev/null 2>&1; then
    break
  fi
  sleep 1
done

if ! curl -sf "http://127.0.0.1:${PORT}/" >/dev/null 2>&1; then
  echo "Firestore emulator did not come up on port ${PORT}; see emulator.log" >&2
  exit 1
fi

node --test rules.test.js
