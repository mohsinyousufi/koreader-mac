#!/bin/bash
# Install the add-ons and display settings. Safe to run again, for example after an update.
# Usage: ./install.sh [--books FOLDER]
set -euo pipefail
ROOT="$(cd "$(dirname "$0")" && pwd -P)"
. "$ROOT/tools/common.sh"

books=()
if [ "${1:-}" = "--books" ] && [ $# -eq 2 ]; then
    [ -d "$2" ] || die "There is no folder at $2"
    books=("$(cd "$2" && pwd)")
elif [ $# -gt 0 ]; then
    die "Usage: ./install.sh [--books FOLDER]"
fi

check_ready
back_up
edit_settings install ${books[@]+"${books[@]}"}

mkdir -p "$DATA/patches" "$DATA/fonts"
if [ -f "$DATA/patches/$OLD_NIGHT_PATCH.disabled" ]; then mv "$DATA/patches/$OLD_NIGHT_PATCH.disabled" "$DATA/patches/2-night-colors.lua.disabled"; fi
rm -f "$DATA/patches/$OLD_NIGHT_PATCH"
for f in $PATCHES; do
    target="$DATA/patches/$f"
    # Turned off in KOReader's Patch management menu: update it, but leave it off.
    if [ -f "$target.disabled" ] && [ ! -f "$target" ]; then target="$target.disabled"; fi
    cp "$ROOT/patches/$f" "$target"
done

# Link to the fonts macOS already has; nothing is copied.
IFS=:
for f in $FONTS; do
    if [ ! -f "$FONT_SOURCE/$f" ]; then
        echo "Note: this Mac has no \"$f\", so KOReader will use another font."
    elif [ ! -e "$DATA/fonts/$f" ]; then
        ln -sfn "$FONT_SOURCE/$f" "$DATA/fonts/$f"
    fi
done
echo "Installed. Open KOReader to use it."
