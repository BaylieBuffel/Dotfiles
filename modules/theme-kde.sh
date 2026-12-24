TITLE="Qt theme: KDE Breeze"
DESC="For a machine that also has Plasma: Qt apps follow kdeglobals. Pulls in KDE Plasma packages."
GROUP="Theme" DEVICES="deck"
CONFLICTS="theme-qt6ct"
PKGS=(breeze plasma-integration kconfig polkit-kde-agent)
# An existing colour scheme in kdeglobals is kept; without one, Breeze Dark is applied.
module_install() {
    local scheme
    scheme="$(kreadconfig6 --file kdeglobals --group General --key ColorScheme)"
    if [[ -z "$scheme" ]] || ! [[ -f "$HOME/.local/share/color-schemes/$scheme.colors" || -f "/usr/share/color-schemes/$scheme.colors" ]]; then
        if ! plasma-apply-colorscheme BreezeDark >/dev/null 2>&1; then
            [[ -e "$CFG/kdeglobals" ]] && mv "$CFG/kdeglobals" "$CFG/kdeglobals.bak-$STAMP"
            cp /usr/share/color-schemes/BreezeDark.colors "$CFG/kdeglobals"
        fi
        say "Applied Breeze Dark colours for Qt apps"
    fi
}
