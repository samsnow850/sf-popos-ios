#!/bin/zsh
# The Apple Watch app uses the same Localizable.strings as the iPhone app (plus its own watch.* keys).
# Run after editing any iPhone Localizable.strings so the Watch copy stays in step.
set -e
cd "$(dirname "$0")/.."
for dir in "SF POPOS"/*.lproj; do
  lang=$(basename "$dir")
  mkdir -p "SF POPOS Watch Watch App/$lang"
  cp "$dir/Localizable.strings" "SF POPOS Watch Watch App/$lang/Localizable.strings"
  mkdir -p "SF POPOS Watch Widgets/$lang"
  cp "$dir/Localizable.strings" "SF POPOS Watch Widgets/$lang/Localizable.strings"
done
echo "Synced Watch strings."
