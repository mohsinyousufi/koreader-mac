#!/bin/bash
# Remove the add-ons and put back the display settings you had before.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")" && pwd -P)"
. "$ROOT/tools/common.sh"

check_ready
back_up
edit_settings uninstall
rm -f "$BACKUP/state.lua" "$BACKUP/state.lua.old"
for f in $PATCHES $OLD_NIGHT_PATCH; do rm -f "$DATA/patches/$f" "$DATA/patches/$f.disabled"; done
IFS=:
for f in $FONTS; do
    if [ "$(readlink "$DATA/fonts/$f")" = "$FONT_SOURCE/$f" ]; then rm "$DATA/fonts/$f"; fi
done
echo "Uninstalled. Books, reading positions and backups were left alone."
