TITLE="Login screen: SDDM"
DESC="Log in from a screen with the desktop's wallpaper, bar and colours. Starts at the next boot."
GROUP="Theme" DEVICES="desktop"
PKGS=(sddm)
# Desktop only: the Deck's own SDDM setup starts Game Mode.
# The theme is copied, not linked: it handles the password, so only root may change it, and SDDM's
# user can't read the home folder. Rerun install.sh after editing sddm/minimal. The wallpaper and its
# colours are in LOGIN_DATA, which wallcolors writes as the user.
LOGIN_THEME=/usr/share/sddm/themes/minimal
LOGIN_CONF=/etc/sddm.conf.d/10-dotfiles.conf
LOGIN_DATA=/var/lib/dotfiles-login
LOGIN_UNIT=/etc/systemd/system/display-manager.service

module_install() {
    local f conf="# written by install.sh (login-screen module)
[General]
InputMethod=

[Theme]
Current=minimal
CursorTheme=Bibata-Modern-Ice
CursorSize=24"
    if [[ "$DEVICE" == deck ]]; then
        warn "The login screen is only for the desktop: left the Deck's own as it is"
        return 0
    fi
    if [[ ! -d "$LOGIN_DATA" || ! -O "$LOGIN_DATA" ]]; then
        sudo install -d -m755 -o "$USER" "$LOGIN_DATA"
    fi
    for f in "$DOTS"/sddm/minimal/*; do
        cmp -s "$f" "$LOGIN_THEME/$(basename "$f")" && continue
        sudo install -Dm644 "$f" "$LOGIN_THEME/$(basename "$f")"
        say "Installed $LOGIN_THEME/$(basename "$f")"
    done
    if [[ "$(readlink "$LOGIN_THEME/theme.conf.user")" != "$LOGIN_DATA/theme.conf" ]]; then
        sudo ln -sfn "$LOGIN_DATA/theme.conf" "$LOGIN_THEME/theme.conf.user"
    fi
    if [[ "$(cat "$LOGIN_CONF" 2>/dev/null)" != "$conf" ]]; then
        printf '%s\n' "$conf" | sudo install -Dm644 /dev/stdin "$LOGIN_CONF"
        say "Wrote $LOGIN_CONF"
    fi
    "$DOTS/scripts/wallcolors" --login || warn "No wallpaper colours yet: the login screen gets them when you pick a wallpaper"

    # Only enabled, never started here: that would end the running session
    if [[ ! -e "$LOGIN_UNIT" ]]; then       # none, or a link left behind by a removed one
        sudo systemctl enable --force sddm
        touch "$LOGIN_DATA/enabled"
        say "Enabled SDDM from the next boot. If it ever fails: Ctrl+Alt+F3, log in, sudo systemctl disable sddm"
    elif [[ "$(basename "$(readlink -f "$LOGIN_UNIT")")" != sddm.service ]]; then
        warn "Another login manager is on ($(basename "$(readlink -f "$LOGIN_UNIT")")). To switch: sudo systemctl enable --force sddm"
    fi
}

module_remove() {
    [[ -d "$LOGIN_DATA" ]] || return 0
    if [[ -e "$LOGIN_DATA/enabled" ]]; then
        sudo systemctl disable sddm
        say "Turned SDDM off from the next boot: log in on the console again"
    fi
    sudo rm -rf "$LOGIN_THEME" "$LOGIN_DATA"
    sudo rm -f "$LOGIN_CONF"
    say "Removed the login screen's theme"
}
