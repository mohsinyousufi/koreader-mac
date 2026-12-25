# Shared by install.sh and uninstall.sh.
APP="${KOREADER_APP:-/Applications/KOReader.app}"
DATA="${KO_HOME:-$HOME/Library/Application Support/koreader}"
BACKUP="$DATA/koreader-mac-backup"
PATCHES="2-apple-book-fonts.lua 2-local-book-style.lua 2-night-colors.lua 2-page-slide.lua"
OLD_NIGHT_PATCH="2-night-links.lua" # earlier name of 2-night-colors.lua
FONTS="Iowan Old Style.ttc:Charter.ttc"
FONT_SOURCE="/System/Library/Fonts/Supplemental"

die() { echo "$*" >&2; exit 1; }

check_ready() {
    [ -x "$APP/Contents/koreader/luajit" ] || die "KOReader was not found at $APP. Set KOREADER_APP to where it is."
    # KOReader rewrites its settings when it quits, which would undo our changes.
    if pgrep -ix koreader >/dev/null; then die "KOReader is running. Quit it first, then run this again."; fi
    mkdir -p "$DATA"
    DATA="$(cd "$DATA" && pwd -P)"
    BACKUP="$DATA/koreader-mac-backup"
}

# Copy the settings and any of our add-ons into a new dated folder.
back_up() {
    local dir f
    dir="$BACKUP/$(date +%Y%m%d-%H%M%S)-$$"
    mkdir -p "$dir"
    if [ -f "$DATA/settings.reader.lua" ]; then cp -p "$DATA/settings.reader.lua" "$dir/"; fi
    for f in $PATCHES $OLD_NIGHT_PATCH; do
        if [ -f "$DATA/patches/$f" ]; then cp -p "$DATA/patches/$f" "$dir/"; fi
    done
    echo "Backup: $dir"
}

edit_settings() { # install|uninstall [books folder]
    local action="$1" log; shift
    log="$(cd "$APP/Contents/koreader" && ./luajit "$ROOT/tools/settings.lua" "$action" \
        "$DATA/settings.reader.lua" "$ROOT/settings.lua" "$BACKUP/state.lua" "$@" 2>&1)" || die "$log"
}
