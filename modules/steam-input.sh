TITLE="Steam Input on the desktop"
DESC="Makes the Steam Controller's and the Deck's trackpads and buttons work in Hyprland (extest), and draws Steam's radial menus. For those, Steam opens its debugging port to programs on this computer."
GROUP="Hardware" DEVICES="desktop deck"
PKGS=(python-websockets)
# extest turns Steam Input's XTest mouse/keyboard events into uinput (autostart.lua preloads it)
AUR=(extest)
# Steam opens its debugging port (127.0.0.1:8080, for steamradial) at its next start if this exists.
# Decky Loader makes the same file, but empty: only one with our mark in it is ours to remove.
STEAM_DEBUG="$HOME/.steam/steam/.cef-enable-remote-debugging"
DEBUG_MARK="made by dotfiles (steam-input)"
STEAM_DESKTOP="$HOME/.local/share/applications/steam.desktop"
module_install() {
    bin steamradial
    if [[ -d "${STEAM_DEBUG%/*}" && ! -e "$STEAM_DEBUG" ]]; then
        printf '%s\n' "$DEBUG_MARK" > "$STEAM_DEBUG"
        say "Radial menus: quit Steam completely and start it again"
    fi
    # Steam start menu entry that preloads extest too. Generated from the system entry, so
    # rerunning picks up Steam's own changes.
    [[ -f /usr/share/applications/steam.desktop ]] || return 0
    local entry
    entry="$(sed 's|^Exec=/usr/bin/steam|Exec=env LD_PRELOAD=/usr/lib/libextest.so /usr/bin/steam|' /usr/share/applications/steam.desktop)"
    if [[ "$(cat "$STEAM_DESKTOP" 2>/dev/null)" != "$entry" ]]; then
        if [[ -e "$STEAM_DESKTOP" ]] && ! grep -q libextest "$STEAM_DESKTOP"; then
            mv "$STEAM_DESKTOP" "$STEAM_DESKTOP.bak-$STAMP"
        fi
        mkdir -p "$(dirname "$STEAM_DESKTOP")"
        printf '%s\n' "$entry" > "$STEAM_DESKTOP"
        say "Wrote Steam start menu entry with extest"
    fi
}
module_remove() {
    unbin steamradial
    if grep -qsF "$DEBUG_MARK" "$STEAM_DEBUG"; then rm "$STEAM_DEBUG"; say "Steam's debugging port stays closed from its next start"; fi
    if grep -qs libextest "$STEAM_DESKTOP"; then rm "$STEAM_DESKTOP"; say "Removed the extest Steam entry"; fi
}
